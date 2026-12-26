// XORA's own screens for looking after the computer: Software Update,
// Backups and Phone. One small Qt program that quits with its window; the
// work is done by the helpers in /usr/libexec/xora, which answer in JSON.
//
//   xora-hub update|backups|phone

#include <QDate>
#include <QDateTime>
#include <QDesktopServices>
#include <QDir>
#include <QGuiApplication>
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
public:
    explicit Hub(const QString &page) : m_page(page) {}

    // Run a helper; its answer comes back through answered(tag, map).
    // Only these helpers can be started from the screen.
    // Passwords go in "secret", written to the helper's input: command lines
    // can be read by other programs.
    Q_INVOKABLE void run(const QString &tag, const QString &helper, const QStringList &args,
                         const QString &secret = QString())
    {
        static const QStringList allowed{QStringLiteral("update"), QStringLiteral("backup"),
                                         QStringLiteral("phone"), QStringLiteral("phone-sync"),
                                         QStringLiteral("iphone-cable")};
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
};

int main(int argc, char **argv)
{
    QGuiApplication app(argc, argv);
    const QString page = app.arguments().value(1, QStringLiteral("update"));
    app.setApplicationName(QStringLiteral("xora-hub"));
    app.setApplicationDisplayName(QStringLiteral("XORA"));
    app.setDesktopFileName(page == QLatin1String("backups") ? QStringLiteral("xora-backups")
                           : page == QLatin1String("phone") ? QStringLiteral("xora-phone-backup")
                                                            : QStringLiteral("xora-software-update"));
    Hub hub(page);
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("hub"), &hub);
    engine.load(QUrl(QStringLiteral("qrc:/main.qml")));
    if (engine.rootObjects().isEmpty()) return 1;
    return app.exec();
}

#include "main.moc"
