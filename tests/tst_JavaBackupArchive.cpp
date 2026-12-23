#include "HostSystemBackend.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QtTest>
#include <private/qzipwriter_p.h>

class JavaBackupArchiveTests : public QObject
{
    Q_OBJECT

private:
    QTemporaryDir m_dir;

    QString makeZip(const QString &name, const QMap<QString, QByteArray> &files)
    {
        const QString path = m_dir.filePath(name);
        QZipWriter zip(path);
        for (auto it = files.cbegin(); it != files.cend(); ++it)
            zip.addFile(it.key(), it.value());
        zip.close();
        return path;
    }

private slots:
    void initTestCase()
    {
        // Keeps the real application data out of reach.
        QStandardPaths::setTestModeEnabled(true);
        QCoreApplication::setOrganizationName(QStringLiteral("BendCNC"));
        QCoreApplication::setApplicationName(QStringLiteral("JavaBackupArchiveTests"));
        QVERIFY(m_dir.isValid());
    }

    void readsOnlyTheKnownFiles()
    {
        HostSystemBackend host(true);
        const QByteArray programs = QString::fromUtf8("[{\"name\":\"Se\u00f1al 30\u00b0\"}]").toUtf8();
        const QString path = makeZip(QStringLiteral("B2611121347 a b.zip"), {
            {QStringLiteral("programs.json"), programs},
            {QStringLiteral("programs.json.old.bak"), "x"},
            {QStringLiteral("../evil.json"), "x"}});
        for (const QString &source : {path, QUrl::fromLocalFile(path).toString()}) {
            const QVariantMap result = host.readJavaBackup(source);
            QVERIFY2(result.value("ok").toBool(), qPrintable(result.value("error").toString()));
            const QVariantMap files = result.value("files").toMap();
            QCOMPARE(files.keys(), QStringList{QStringLiteral("programs.json")});
            QCOMPARE(files.value("programs.json").toString().toUtf8(), programs);
        }
    }

    void refusesOtherFiles()
    {
        HostSystemBackend host(true);
        QVERIFY(!host.readJavaBackup(m_dir.filePath("missing.zip")).value("ok").toBool());
        QVERIFY(!host.readJavaBackup(makeZip("other.zip", {{"a.txt", "a"}})).value("ok").toBool());
        QFile text(m_dir.filePath("text.zip"));
        QVERIFY(text.open(QIODevice::WriteOnly));
        text.write("not a zip");
        text.close();
        QVERIFY(!host.readJavaBackup(text.fileName()).value("ok").toBool());
    }

    void savesABackupEachTime()
    {
        const QDir data(QStandardPaths::writableLocation(QStandardPaths::AppDataLocation));
        QVERIFY(data.path().contains("qttest"));
        QDir(data).removeRecursively();
        HostSystemBackend host(true);
        QVERIFY(host.createPreImportBackup()); // nothing stored yet
        QVERIFY(data.mkpath("current"));
        QFile file(data.filePath("current/programs.json"));
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write("[]");
        file.close();
        QVERIFY2(host.createPreImportBackup(), qPrintable(host.property("lastError").toString()));
        QTest::qWait(5);
        QVERIFY(host.createPreImportBackup());
        const QStringList saved = QDir(data.filePath("backups")).entryList(QDir::Dirs | QDir::NoDotAndDotDot);
        QCOMPARE(saved.size(), 2);
        QVERIFY(QFile::exists(data.filePath("backups/" + saved.first() + "/programs.json")));
        QDir(data).removeRecursively();
    }

    // Optional: BENDCNC_JAVA_BACKUP=<zip> checks a real archive.
    void readsRealArchive()
    {
        const QString path = qEnvironmentVariable("BENDCNC_JAVA_BACKUP");
        if (path.isEmpty())
            QSKIP("BENDCNC_JAVA_BACKUP is not set");
        HostSystemBackend host(true);
        const QVariantMap result = host.readJavaBackup(path);
        QVERIFY2(result.value("ok").toBool(), qPrintable(result.value("error").toString()));
        QCOMPARE(result.value("files").toMap().size(), 5);
        qInfo() << "listed archives:" << host.listJavaBackups().size();
    }
};

QTEST_GUILESS_MAIN(JavaBackupArchiveTests)
#include "tst_JavaBackupArchive.moc"
