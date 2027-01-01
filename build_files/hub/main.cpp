// XORA's own screens for looking after the computer: Software Update,
// Backups, Phone, Nearby, Windows Apps and Get Apps. One small Qt program that quits with its window; the
// work is done by the helpers in /usr/libexec/xora, which answer in JSON.
//
//   xora-hub update|backups|phone|nearby [FILE...]|windows|apps|migration|check

#include <QClipboard>
#include <QDate>
#include <QDateTime>
#include <QDesktopServices>
#include <QDir>
#include <QApplication>
#include <QHash>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QProcess>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QUrl>
#include <QVariantMap>

class Hub : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString page MEMBER m_page CONSTANT)
    Q_PROPERTY(QStringList files MEMBER m_files CONSTANT)
public:
    Hub(const QString &page, const QStringList &files) : m_page(page), m_files(files) {}

    // Run a helper; its answer comes back through answered(tag, map).
    // Only these helpers can be started from the screen.
    // Passwords go in "secret", written to the helper's input: command lines
    // can be read by other programs.
    Q_INVOKABLE void run(const QString &tag, const QString &helper, const QStringList &args,
                         const QString &secret = QString())
    {
        static const QStringList allowed{QStringLiteral("update"), QStringLiteral("backup"), QStringLiteral("drive"),
                                         QStringLiteral("phone"), QStringLiteral("phone-sync"),
                                         QStringLiteral("iphone-cable"), QStringLiteral("nearby"),
                                         QStringLiteral("windows-apps"), QStringLiteral("get-apps"),
                                         QStringLiteral("migrate"), QStringLiteral("speed")};
        if (!allowed.contains(helper)) return;
        auto *p = new QProcess(this);
        connect(p, &QProcess::finished, this, [this, p, tag] {
            const QJsonDocument d = QJsonDocument::fromJson(p->readAllStandardOutput().trimmed());
            p->deleteLater();
            Q_EMIT answered(tag, d.object().toVariantMap());
        });
        connect(p, &QProcess::errorOccurred, this, [this, p, tag](QProcess::ProcessError e) {
            if (e != QProcess::FailedToStart) return;
            p->deleteLater();
            Q_EMIT answered(tag, {{QStringLiteral("ok"), false},
                                  {QStringLiteral("message"), QStringLiteral("This part of XORA is missing.")}});
        });
        p->start(QStringLiteral("/usr/libexec/xora/") + helper, args);
        if (!secret.isEmpty()) p->write(secret.toUtf8());
        p->closeWriteChannel();
    }
    // Long jobs run on their own, so closing the window doesn't stop them.
    Q_INVOKABLE void runDetached(const QString &unit, const QString &helper, const QStringList &args)
    {
        QStringList a{QStringLiteral("--user"), QStringLiteral("--collect"), QStringLiteral("--quiet"),
                      QStringLiteral("--unit=") + unit, QStringLiteral("/usr/libexec/xora/") + helper};
        QProcess::startDetached(QStringLiteral("systemd-run"), a + args);
    }
    Q_INVOKABLE void openFolder(const QString &path) const { QDesktopServices::openUrl(QUrl::fromLocalFile(path)); }
    Q_INVOKABLE void openStore() const { QProcess::startDetached(QStringLiteral("plasma-discover"), {}); }
    Q_INVOKABLE void openUrl(const QString &url) const
    {
        const QUrl u(url);
        if (u.scheme() == QLatin1String("https") || u.scheme() == QLatin1String("http")) QDesktopServices::openUrl(u);
    }
    Q_INVOKABLE QString localPath(const QUrl &url) const { return url.toLocalFile(); }
    Q_INVOKABLE void copy(const QString &text) const { QGuiApplication::clipboard()->setText(text); }
    Q_INVOKABLE QString home() const { return QDir::homePath(); }
    Q_INVOKABLE QString size(double bytes) const
    {
        return QLocale().formattedDataSize(qint64(bytes), bytes >= 1e9 ? 1 : 0, QLocale::DataSizeSIFormat);
    }
    Q_INVOKABLE QString when(double secs) const
    {
        const QDateTime t = QDateTime::fromSecsSinceEpoch(qint64(secs));
        const qint64 days = t.date().daysTo(QDate::currentDate());
        const QString clock = QLocale().toString(t.time(), QLocale::ShortFormat);
        if (days == 0) return QStringLiteral("today at ") + clock;
        if (days == 1) return QStringLiteral("yesterday at ") + clock;
        return QLocale().toString(t.date(), QStringLiteral("MMMM d, yyyy")) + QStringLiteral(" at ") + clock;
    }

Q_SIGNALS:
    void answered(const QString &tag, const QVariantMap &data);

private:
    QString m_page;
    QStringList m_files;
};

int main(int argc, char **argv)
{
    QApplication app(argc, argv);      // widgets only for KDE's own file chooser
    const QString page = app.arguments().value(1, QStringLiteral("update"));
    app.setApplicationName(QStringLiteral("xora-hub"));
    app.setApplicationDisplayName(QStringLiteral("XORA"));
    static const QHash<QString, QString> launcher{
        {QStringLiteral("backups"), QStringLiteral("xora-backups")},
        {QStringLiteral("drive"), QStringLiteral("xora-drive")},
        {QStringLiteral("phone"), QStringLiteral("xora-phone-backup")},
        {QStringLiteral("nearby"), QStringLiteral("xora-nearby")},
        {QStringLiteral("windows"), QStringLiteral("xora-windows-apps")},
        {QStringLiteral("apps"), QStringLiteral("xora-get-apps")},
        {QStringLiteral("migration"), QStringLiteral("xora-migration")},
        {QStringLiteral("check"), QStringLiteral("xora-check")}};
    app.setDesktopFileName(launcher.value(page, QStringLiteral("xora-software-update")));
    Hub hub(page, app.arguments().mid(2));
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("hub"), &hub);
    engine.load(QUrl(QStringLiteral("qrc:/main.qml")));
    if (engine.rootObjects().isEmpty()) return 1;
    return app.exec();
}

#include "main.moc"
