// XORA Quick Look: a quick preview of the files selected in Files.
// Space (or Esc) closes it, Left/Right moves between the selected files,
// Enter opens the file in its app. Only Qt is used, so it starts fast and
// quits as soon as the window closes; nothing stays running.
//
//   xora-quicklook FILE [FILE...]

#include <algorithm>
#include <QCryptographicHash>
#include <QDesktopServices>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QIcon>
#include <QLocale>
#include <QMimeDatabase>
#include <QProcess>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickImageProvider>
#include <QStandardPaths>
#include <QUrl>

// Theme icons for files Quick Look can't show inside (image://icon/<name>).
class IconProvider : public QQuickImageProvider
{
public:
    IconProvider() : QQuickImageProvider(QQuickImageProvider::Pixmap) {}
    QPixmap requestPixmap(const QString &id, QSize *size, const QSize &requested) override
    {
        const int s = requested.width() > 0 ? requested.width() : 256;
        QIcon icon = QIcon::fromTheme(id, QIcon::fromTheme(QStringLiteral("unknown")));
        QPixmap p = icon.pixmap(s, s);
        if (size) *size = p.size();
        return p;
    }
};

class Look : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QStringList files MEMBER m_files CONSTANT)
    Q_PROPERTY(int start MEMBER m_start CONSTANT)
public:
    // One file chosen: the arrow keys walk through its whole folder, in the
    // order Files shows by default (folders first, then by name), like the Mac.
    // Several chosen: the arrow keys walk through just those.
    explicit Look(const QStringList &files) : m_files(files)
    {
        if (files.size() != 1) return;
        const QFileInfo fi(files.first());
        const QDir dir = fi.absoluteDir();
        const QStringList names = dir.entryList(QDir::AllEntries | QDir::NoDotAndDotDot,
            QDir::Name | QDir::DirsFirst | QDir::IgnoreCase | QDir::LocaleAware);
        if (names.size() < 2 || names.size() > 5000) return;
        m_files.clear();
        for (const QString &n : names) m_files << dir.absoluteFilePath(n);
        m_start = std::max(0, int(m_files.indexOf(fi.absoluteFilePath())));
    }

    // image, video, audio, pdf, text, folder or other
    Q_INVOKABLE QString kind(const QString &path) const
    {
        const QFileInfo fi(path);
        if (fi.isDir()) return QStringLiteral("folder");
        const QMimeType m = m_db.mimeTypeForFile(path);
        const QString n = m.name();
        if (n == QLatin1String("image/svg+xml") || (n.startsWith(QLatin1String("image/")) &&
            !n.contains(QLatin1String("x-xcf")) && !n.contains(QLatin1String("vnd.adobe"))))
            return QStringLiteral("image");
        if (n.startsWith(QLatin1String("video/"))) return QStringLiteral("video");
        if (n.startsWith(QLatin1String("audio/"))) return QStringLiteral("audio");
        if (n == QLatin1String("application/pdf")) return QStringLiteral("pdf");
        if (m.inherits(QStringLiteral("text/plain")) && fi.size() < 4 * 1024 * 1024)
            return QStringLiteral("text");
        return QStringLiteral("other");
    }
    Q_INVOKABLE QString iconName(const QString &path) const
    {
        if (QFileInfo(path).isDir()) return QStringLiteral("folder");
        return m_db.mimeTypeForFile(path).iconName();
    }
    Q_INVOKABLE QString typeName(const QString &path) const
    {
        if (QFileInfo(path).isDir()) return QStringLiteral("Folder");
        return m_db.mimeTypeForFile(path).comment();
    }
    Q_INVOKABLE QString fileName(const QString &path) const { return QFileInfo(path).fileName(); }
    Q_INVOKABLE QUrl url(const QString &path) const { return QUrl::fromLocalFile(path); }
    Q_INVOKABLE QString details(const QString &path) const
    {
        const QFileInfo fi(path);
        QLocale l;
        QString what;
        if (fi.isDir()) {
            const int n = QDir(path).entryList(QDir::AllEntries | QDir::NoDotAndDotDot).size();
            what = n == 1 ? QStringLiteral("1 item") : QStringLiteral("%1 items").arg(n);
        } else {
            what = l.formattedDataSize(fi.size(), 1, QLocale::DataSizeTraditionalFormat);
        }
        return what + QStringLiteral(" · Modified ") +
               l.toString(fi.lastModified(), QStringLiteral("MMM d, yyyy 'at' h:mm AP"));
    }
    Q_INVOKABLE QString readText(const QString &path) const
    {
        QFile f(path);
        if (!f.open(QIODevice::ReadOnly)) return QString();
        QString t = QString::fromUtf8(f.read(256 * 1024));
        if (!f.atEnd()) t += QStringLiteral("\n…");
        return t;
    }
    // Renders the first pages of a PDF once (poppler's pdftoppm), cached by
    // file and date, and returns the page images in order.
    Q_INVOKABLE QStringList pdfPages(const QString &path) const
    {
        const QFileInfo fi(path);
        const QString key = QString::fromLatin1(QCryptographicHash::hash(
            (fi.absoluteFilePath() + QString::number(fi.lastModified().toSecsSinceEpoch())).toUtf8(),
            QCryptographicHash::Sha1).toHex());
        const QString dir = QStandardPaths::writableLocation(QStandardPaths::CacheLocation) +
                            QStringLiteral("/pdf/") + key;
        QDir d(dir);
        if (!d.exists() || d.entryList({QStringLiteral("*.png")}).isEmpty()) {
            d.mkpath(QStringLiteral("."));
            QProcess::execute(QStringLiteral("pdftoppm"),
                              {QStringLiteral("-png"), QStringLiteral("-r"), QStringLiteral("110"),
                               QStringLiteral("-l"), QStringLiteral("30"), path, dir + QStringLiteral("/p")});
        }
        QStringList out;
        for (const QString &f : d.entryList({QStringLiteral("*.png")}, QDir::Files, QDir::Name))
            out << QUrl::fromLocalFile(dir + QLatin1Char('/') + f).toString();
        return out;
    }
    Q_INVOKABLE void open(const QString &path) const { QDesktopServices::openUrl(QUrl::fromLocalFile(path)); }

private:
    QStringList m_files;
    int m_start = 0;
    QMimeDatabase m_db;
};

int main(int argc, char **argv)
{
    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("xora-quicklook"));
    app.setApplicationDisplayName(QStringLiteral("Quick Look"));
    app.setDesktopFileName(QStringLiteral("xora-quicklook"));

    QStringList files;
    for (const QString &a : app.arguments().mid(1)) {
        const QUrl u = QUrl::fromUserInput(a, QDir::currentPath(), QUrl::AssumeLocalFile);
        if (u.isLocalFile() && QFileInfo::exists(u.toLocalFile()))
            files << QFileInfo(u.toLocalFile()).absoluteFilePath();
    }
    if (files.isEmpty()) return 1;

    Look look(files);
    QQmlApplicationEngine engine;
    engine.addImageProvider(QStringLiteral("icon"), new IconProvider);
    engine.rootContext()->setContextProperty(QStringLiteral("look"), &look);
    engine.load(QUrl(QStringLiteral("qrc:/main.qml")));
    if (engine.rootObjects().isEmpty()) return 1;
    return app.exec();
}

#include "main.moc"
