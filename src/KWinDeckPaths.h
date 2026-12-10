#pragma once

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QProcess>
#include <QStandardPaths>
#include <QString>
#include <QStringList>
#include <unistd.h>

namespace KWinDeckPaths {

inline QString configDir()
{
    const QString base = QStandardPaths::writableLocation(QStandardPaths::ConfigLocation);
    const QString target = base + QStringLiteral("/kwindeck");
    const QString legacy = base + QStringLiteral("/rt-overlay");

    if (!QDir(target).exists() && QDir(legacy).exists()) {
        QDir().mkpath(target);
        const QStringList files = {
            QStringLiteral("config.json"),
            QStringLiteral("games.json"),
            QStringLiteral("display-profiles.json")
        };
        for (const QString &f : files) {
            const QString src = legacy + QLatin1Char('/') + f;
            const QString dst = target + QLatin1Char('/') + f;
            if (QFile::exists(src) && !QFile::exists(dst)) {
                QFile::copy(src, dst);
            }
        }
    } else {
        QDir().mkpath(target);
    }

    QFile::setPermissions(target, QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner);
    return target;
}

inline QString runtimeDir()
{
    QString base = QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation);
    if (base.isEmpty()) {
        base = QDir::tempPath() + QStringLiteral("/kwindeck-runtime-%1").arg(static_cast<qulonglong>(::getuid()));
    }
    const QString dir = base + QStringLiteral("/kwindeck");
    QDir().mkpath(dir);
    QFile::setPermissions(dir, QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner);
    return dir;
}

inline QString ipcSocketPath()
{
    return runtimeDir() + QStringLiteral("/ipc.sock");
}

inline QString dataDir()
{
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    QDir().mkpath(dir);
    return dir;
}

inline QString findDataSubdir(const QString &subdir, const QString &sourceRelDir = {})
{
    const QString located = QStandardPaths::locate(
        QStandardPaths::GenericDataLocation,
        QStringLiteral("kwindeck/") + subdir,
        QStandardPaths::LocateDirectory);
    if (!located.isEmpty() && QDir(located).exists()) {
        return located;
    }

#ifdef KWINDECK_DATADIR
    const QString installed = QStringLiteral(KWINDECK_DATADIR) + QLatin1Char('/') + subdir;
    if (QDir(installed).exists()) {
        return installed;
    }
#endif

#ifdef KWINDECK_SOURCE_DIR
    const QString rel = sourceRelDir.isEmpty() ? subdir : sourceRelDir;
    const QString fromSrc = QStringLiteral(KWINDECK_SOURCE_DIR) + QLatin1Char('/') + rel;
    if (QDir(fromSrc).exists()) {
        return fromSrc;
    }
#endif

    return {};
}

inline QString findSteamRoot(const QString &overridePath = {})
{
    const QString trimmed = overridePath.trimmed();
    if (!trimmed.isEmpty() && QDir(trimmed).exists()) {
        return trimmed;
    }

    const QString home = QDir::homePath();
    const QStringList candidates = {
        home + QStringLiteral("/.local/share/Steam"),
        home + QStringLiteral("/.steam/steam"),
        home + QStringLiteral("/.steam/root"),
        home + QStringLiteral("/.var/app/com.valvesoftware.Steam/.local/share/Steam")
    };
    for (const QString &c : candidates) {
        if (QDir(c).exists()) {
            return c;
        }
    }
    return {};
}

inline bool launchSteamUri(const QString &uri, const QString &steamRootOverride = {})
{
    const QString root = findSteamRoot(steamRootOverride);
    const bool preferFlatpak = root.contains(QStringLiteral("com.valvesoftware.Steam"));
    const QString nativeSteam = QStandardPaths::findExecutable(QStringLiteral("steam"));
    const QString flatpakBin = QStandardPaths::findExecutable(QStringLiteral("flatpak"));

    auto startScoped = [](const QStringList &cmd) {
        QStringList args = {
            QStringLiteral("--user"), QStringLiteral("--scope"),
            QStringLiteral("--collect"), QStringLiteral("--quiet")
        };
        args.append(cmd);
        return QProcess::startDetached(QStringLiteral("systemd-run"), args);
    };

    if (preferFlatpak && !flatpakBin.isEmpty()) {
        return startScoped({flatpakBin, QStringLiteral("run"), QStringLiteral("com.valvesoftware.Steam"), uri});
    }
    if (!nativeSteam.isEmpty()) {
        return startScoped({nativeSteam, uri});
    }
    if (!flatpakBin.isEmpty() && QDir(QDir::homePath() + QStringLiteral("/.var/app/com.valvesoftware.Steam")).exists()) {
        return startScoped({flatpakBin, QStringLiteral("run"), QStringLiteral("com.valvesoftware.Steam"), uri});
    }
    return false;
}

}
