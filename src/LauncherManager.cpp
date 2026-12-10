#include "LauncherManager.h"
#include "KWinDeckPaths.h"

#include <QDBusConnection>
#include <QDBusInterface>
#include <QDateTime>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QImage>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QPointer>
#include <QProcess>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QTimer>
#include <QUrl>
#include <QUuid>
#include <QVariantMap>
#include <algorithm>
#include <memory>

namespace {
bool isSteamToolApp(const QString &name)
{
    const QString lower = name.toLower();
    return lower.contains(QStringLiteral("proton"))
           || lower.contains(QStringLiteral("steam linux runtime"))
           || lower.contains(QStringLiteral("steamworks common redistributables"));
}
}

LauncherManager::LauncherManager(QObject *parent)
    : QObject(parent)
{
    auto bus = QDBusConnection::sessionBus();
    bus.registerService(QStringLiteral("dev.al4x.KWinDeck"));
    bus.registerObject(QStringLiteral("/Windows"), this, QDBusConnection::ExportScriptableSlots);

    m_focusConfirmTimer.setSingleShot(true);
    connect(&m_focusConfirmTimer, &QTimer::timeout, this, [this]() {
        if (!m_pendingFocusJs.isEmpty()) {
            runKWinScript(QStringLiteral("focus-window-confirm"), m_pendingFocusJs);
            m_pendingFocusJs.clear();
        }
    });

    m_launchPollTimer.setInterval(450);
    connect(&m_launchPollTimer, &QTimer::timeout, this, [this]() {
        if (!m_isLaunching || m_launchCompleting) {
            m_launchPollTimer.stop();
            return;
        }
        const qint64 elapsed = QDateTime::currentMSecsSinceEpoch() - m_launchStartedAtMs;
        if (elapsed >= 35000) {
            const QString name = m_launchingTile.value(QStringLiteral("name")).toString();
            cancelLaunch();
            emit requestHideOverlay();
            emit statusMessage(tr("%1 is still loading in the background").arg(name.isEmpty() ? tr("App") : name));
            return;
        }
        const QString source = m_launchingTile.value(QStringLiteral("source")).toString();
        if (elapsed >= 8000) {
            const QString nextStatus = (source == QStringLiteral("steam"))
                                           ? tr("Loading game and shaders...")
                                           : tr("Waiting for window to open...");
            if (m_launchStatus != nextStatus) {
                m_launchStatus = nextStatus;
                emit launchingChanged();
            }
        }
        refreshRunningWindows();
    });

    m_launchSettleTimer.setSingleShot(true);
    connect(&m_launchSettleTimer, &QTimer::timeout, this, [this]() {
        if (!m_isLaunching) {
            return;
        }
        m_launchCompleting = true;
        emit launchingChanged();
        m_launchHideTimer.start(280);
    });

    m_launchHideTimer.setSingleShot(true);
    connect(&m_launchHideTimer, &QTimer::timeout, this, [this]() {
        if (!m_isLaunching) {
            return;
        }
        cancelLaunch();
        emit requestHideOverlay();
    });

    loadExternalGames();
    scanSteamGames();
    m_lastSteamScanMs = QDateTime::currentMSecsSinceEpoch();
    rebuildUnifiedTiles();

    if (m_isLaunching && !m_launchCompleting) {
        checkLaunchedWindowAppeared();
    }
}

void LauncherManager::setSteamPath(const QString &steamPath)
{
    const QString clean = steamPath.trimmed();
    if (m_steamPathOverride == clean) {
        return;
    }
    m_steamPathOverride = clean;
    scanSteamGames();
    m_lastSteamScanMs = QDateTime::currentMSecsSinceEpoch();
    rebuildUnifiedTiles();
}

void LauncherManager::refreshAll()
{
    loadExternalGames();
    scanSteamGames();
    m_lastSteamScanMs = QDateTime::currentMSecsSinceEpoch();
    refreshRunningWindows();
}

QString LauncherManager::findSteamArt(const QString &appId, const QStringList &filenames) const
{
    const QString steamRoot = KWinDeckPaths::findSteamRoot(m_steamPathOverride);
    if (steamRoot.isEmpty()) {
        return {};
    }
    const QString base = steamRoot + QStringLiteral("/appcache/librarycache");
    const QString appDir = base + QLatin1Char('/') + appId;

    if (QDir(appDir).exists()) {
        for (const QString &fname : filenames) {
            QDirIterator it(appDir, {fname}, QDir::Files, QDirIterator::Subdirectories);
            if (it.hasNext()) {
                return QUrl::fromLocalFile(it.next()).toString();
            }
        }
    }

    for (const QString &fname : filenames) {
        const QString flat = base + QLatin1Char('/') + appId + QLatin1Char('_') + fname;
        if (QFile::exists(flat)) {
            return QUrl::fromLocalFile(flat).toString();
        }
    }
    return {};
}

void LauncherManager::scanSteamGames()
{
    m_steamGames.clear();

    QStringList libraryPaths;
    const QString defaultSteam = KWinDeckPaths::findSteamRoot(m_steamPathOverride);
    if (!defaultSteam.isEmpty()) {
        libraryPaths.append(defaultSteam);
    }

    if (!defaultSteam.isEmpty()) {
        QFile vdf(defaultSteam + QStringLiteral("/steamapps/libraryfolders.vdf"));
        if (vdf.open(QIODevice::ReadOnly)) {
            const QString text = QString::fromUtf8(vdf.readAll());
            QRegularExpression pathRe(QStringLiteral("\"path\"\\s+\"([^\"]+)\""));
            auto it = pathRe.globalMatch(text);
            while (it.hasNext()) {
                const QString p = it.next().captured(1);
                if (!libraryPaths.contains(p) && QDir(p).exists()) {
                    libraryPaths.append(p);
                }
            }
        }
    }

    QRegularExpression appIdRe(QStringLiteral("\"appid\"\\s+\"(\\d+)\""));
    QRegularExpression nameRe(QStringLiteral("\"name\"\\s+\"([^\"]+)\""));

    for (const QString &libPath : libraryPaths) {
        QDir appsDir(libPath + QStringLiteral("/steamapps"));
        const QStringList manifests = appsDir.entryList({QStringLiteral("appmanifest_*.acf")}, QDir::Files);
        for (const QString &acfName : manifests) {
            QFile f(appsDir.absoluteFilePath(acfName));
            if (!f.open(QIODevice::ReadOnly)) {
                continue;
            }
            const QString content = QString::fromUtf8(f.readAll());
            const auto idMatch = appIdRe.match(content);
            const auto nameMatch = nameRe.match(content);
            if (!idMatch.hasMatch() || !nameMatch.hasMatch()) {
                continue;
            }
            const QString appId = idMatch.captured(1);
            const QString name = nameMatch.captured(1);
            if (isSteamToolApp(name)) {
                continue;
            }

            TileData t;
            t.id = QStringLiteral("steam:") + appId;
            t.name = name;
            t.source = QStringLiteral("steam");
            t.appId = appId;
            t.command = QStringLiteral("steam steam://rungameid/") + appId;
            t.headerArt = findSteamArt(appId, {QStringLiteral("library_header.jpg"), QStringLiteral("header.jpg"), QStringLiteral("library_capsule.jpg")});
            t.heroArt = findSteamArt(appId, {QStringLiteral("library_hero.jpg"), QStringLiteral("library_header.jpg"), QStringLiteral("header.jpg")});
            t.accentColor = accentForName(name);
            t.iconGlyph = QStringLiteral("gamepad");
            m_steamGames.append(t);
        }
    }
}

QString LauncherManager::gamesConfigPath() const
{
    return KWinDeckPaths::configDir() + QStringLiteral("/games.json");
}

void LauncherManager::loadExternalGames()
{
    m_externalGames.clear();
    QFile file(gamesConfigPath());
    if (!file.open(QIODevice::ReadOnly)) {
        return;
    }
    const auto arr = QJsonDocument::fromJson(file.readAll()).array();
    for (const auto &v : arr) {
        const auto obj = v.toObject();
        TileData t;
        t.id = obj.value(QStringLiteral("id")).toString();
        t.name = obj.value(QStringLiteral("name")).toString();
        t.source = QStringLiteral("external");
        t.command = obj.value(QStringLiteral("command")).toString();
        t.headerArt = obj.value(QStringLiteral("artPath")).toString();
        const QString customHero = obj.value(QStringLiteral("heroArt")).toString();
        t.heroArt = customHero.isEmpty() ? t.headerArt : customHero;
        t.accentColor = accentForName(t.name);
        t.iconGlyph = QStringLiteral("gamepad");
        if (!t.name.isEmpty() && !t.command.isEmpty()) {
            m_externalGames.append(t);
        }
    }
}

void LauncherManager::saveExternalGames()
{
    QJsonArray arr;
    for (const auto &t : m_externalGames) {
        QJsonObject obj;
        obj.insert(QStringLiteral("id"), t.id);
        obj.insert(QStringLiteral("name"), t.name);
        obj.insert(QStringLiteral("command"), t.command);
        obj.insert(QStringLiteral("artPath"), t.headerArt);
        if (!t.heroArt.isEmpty() && t.heroArt != t.headerArt) {
            obj.insert(QStringLiteral("heroArt"), t.heroArt);
        }
        arr.append(obj);
    }
    QFile file(gamesConfigPath());
    if (file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        file.write(QJsonDocument(arr).toJson(QJsonDocument::Indented));
    }
}

void LauncherManager::addExternalGame(const QString &name, const QString &command, const QString &artPath)
{
    const QString cleanName = name.trimmed();
    const QString cleanCmd = command.trimmed();
    if (cleanName.isEmpty() || cleanCmd.isEmpty()) {
        return;
    }
    TileData t;
    t.id = QStringLiteral("ext:") + QUuid::createUuid().toString(QUuid::WithoutBraces);
    t.name = cleanName;
    t.source = QStringLiteral("external");
    t.command = cleanCmd;
    if (!artPath.trimmed().isEmpty()) {
        t.headerArt = artPath.startsWith(QStringLiteral("file://")) || artPath.startsWith(QStringLiteral("http"))
                          ? artPath.trimmed()
                          : QUrl::fromLocalFile(artPath.trimmed()).toString();
        t.heroArt = t.headerArt;
    }
    t.accentColor = accentForName(cleanName);
    t.iconGlyph = QStringLiteral("gamepad");
    m_externalGames.append(t);
    saveExternalGames();
    rebuildUnifiedTiles();
    emit statusMessage(tr("Added to Dashboard: %1").arg(cleanName));
}

void LauncherManager::removeExternalGame(const QString &id)
{
    for (int i = 0; i < m_externalGames.size(); ++i) {
        if (m_externalGames[i].id == id) {
            m_externalGames.removeAt(i);
            saveExternalGames();
            rebuildUnifiedTiles();
            return;
        }
    }
}

void LauncherManager::fetchSteamGridDbArt(const QString &gameName, const QString &apiKey)
{
    const QString query = gameName.trimmed();
    const QString key = apiKey.trimmed();
    if (query.isEmpty()) {
        emit statusMessage(tr("Enter the game name before searching SteamGridDB."));
        return;
    }
    if (key.isEmpty()) {
        emit statusMessage(tr("Configure your SteamGridDB API Key in the System tab first."));
        return;
    }

    emit statusMessage(tr("Searching SteamGridDB art for '%1'...").arg(query));

    const QUrl searchUrl(QStringLiteral("https://www.steamgriddb.com/api/v2/search/autocomplete/%1")
                             .arg(QString::fromUtf8(QUrl::toPercentEncoding(query))));
    QNetworkRequest searchReq(searchUrl);
    searchReq.setRawHeader("Authorization", "Bearer " + key.toUtf8());

    auto *searchReply = m_nam.get(searchReq);
    connect(searchReply, &QNetworkReply::finished, this, [this, searchReply, key, query]() {
        searchReply->deleteLater();
        if (searchReply->error() != QNetworkReply::NoError) {
            emit statusMessage(tr("SteamGridDB error searching for '%1'.").arg(query));
            return;
        }
        const auto data = QJsonDocument::fromJson(searchReply->readAll()).object().value(QStringLiteral("data")).toArray();
        if (data.isEmpty()) {
            emit statusMessage(tr("No game found on SteamGridDB for '%1'.").arg(query));
            return;
        }
        const int gameId = data.first().toObject().value(QStringLiteral("id")).toInt();
        const QUrl gridUrl(QStringLiteral("https://www.steamgriddb.com/api/v2/grids/game/%1?dimensions=920x430,460x215").arg(gameId));
        QNetworkRequest gridReq(gridUrl);
        gridReq.setRawHeader("Authorization", "Bearer " + key.toUtf8());

        auto *gridReply = m_nam.get(gridReq);
        connect(gridReply, &QNetworkReply::finished, this, [this, gridReply, gameId, query]() {
            gridReply->deleteLater();
            if (gridReply->error() != QNetworkReply::NoError) {
                emit statusMessage(tr("Error fetching wide grid from SteamGridDB."));
                return;
            }
            const auto grids = QJsonDocument::fromJson(gridReply->readAll()).object().value(QStringLiteral("data")).toArray();
            if (grids.isEmpty()) {
                emit statusMessage(tr("No horizontal art available for '%1'.").arg(query));
                return;
            }
            const QString imgUrl = grids.first().toObject().value(QStringLiteral("url")).toString();
            if (imgUrl.isEmpty()) {
                return;
            }
            auto *imgReply = m_nam.get(QNetworkRequest(QUrl(imgUrl)));
            connect(imgReply, &QNetworkReply::finished, this, [this, imgReply, gameId, query]() {
                imgReply->deleteLater();
                if (imgReply->error() != QNetworkReply::NoError) {
                    emit statusMessage(tr("Error downloading art from SteamGridDB."));
                    return;
                }
                const QString artDir = QStandardPaths::writableLocation(QStandardPaths::CacheLocation)
                                       + QStringLiteral("/art");
                QDir().mkpath(artDir);
                const QString localPath = artDir + QStringLiteral("/sgdb_%1.jpg").arg(gameId);
                QImage img;
                if (img.loadFromData(imgReply->readAll()) && img.save(localPath, "JPEG", 88)) {
                    emit steamGridDbArtReady(localPath);
                    emit statusMessage(tr("SteamGridDB art found for '%1'!").arg(query));
                }
            });
        });
    });
}

void LauncherManager::runKWinScript(const QString &scriptName, const QString &jsCode)
{
    const QString scriptPath = KWinDeckPaths::runtimeDir() + QStringLiteral("/kwin-%1.js").arg(scriptName);
    QFile file(scriptPath);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        return;
    }
    file.write(jsCode.toUtf8());
    file.close();

    QDBusInterface scripting(QStringLiteral("org.kde.KWin"), QStringLiteral("/Scripting"),
                             QStringLiteral("org.kde.kwin.Scripting"), QDBusConnection::sessionBus());
    scripting.call(QStringLiteral("unloadScript"), scriptName);
    scripting.call(QStringLiteral("loadScript"), scriptPath, scriptName);
    scripting.call(QStringLiteral("start"));
}

void LauncherManager::clearLastCapturedScreen()
{
    if (!m_lastCapturedScreenUrl.isEmpty()) {
        const QString local = QUrl(m_lastCapturedScreenUrl).toLocalFile();
        if (!local.isEmpty()) {
            QFile::remove(local);
        }
        m_lastCapturedScreenUrl.clear();
        emit lastCaptureChanged();
    }
}

void LauncherManager::captureActiveWindowThen(std::function<void()> onDone)
{
    if (!m_pendingRawPath.isEmpty()) {
        QFile::remove(m_pendingRawPath);
    }
    clearLastCapturedScreen();
    m_pendingWindowId.clear();
    m_pendingRawPath.clear();
    m_pendingCaptureCallback = std::move(onDone);
    const quint64 gen = ++m_captureGen;

    const QString js = QStringLiteral(R"(
        function isRealApp(w) {
            if (!w || !w.normalWindow || w.skipTaskbar || w.desktopWindow || w.dock || w.minimized) return false;
            const cls = (w.resourceClass || "").toString();
            return cls !== "kwindeck" && cls !== "plasmashell" && cls !== "krunner";
        }
        let target = isRealApp(workspace.activeWindow) ? workspace.activeWindow : null;
        if (!target) {
            const wins = workspace.windowList();
            for (let i = wins.length - 1; i >= 0; i--) {
                if (isRealApp(wins[i])) {
                    target = wins[i];
                    break;
                }
            }
        }
        let payload = { valid: false, windowId: "", resourceClass: "", minimized: true };
        if (target) {
            payload = {
                valid: true,
                windowId: target.internalId ? target.internalId.toString() : "",
                resourceClass: (target.resourceClass || "").toString(),
                minimized: false
            };
        }
        callDBus("dev.al4x.KWinDeck", "/Windows", "dev.al4x.KWinDeck.Windows", "reportActiveWindow", JSON.stringify(payload));
    )");

    QTimer::singleShot(250, this, [this, gen]() {
        if (gen == m_captureGen && m_pendingCaptureCallback) {
            auto cb = std::move(m_pendingCaptureCallback);
            cb();
        }
    });

    runKWinScript(QStringLiteral("check-active"), js);
}

void LauncherManager::reportActiveWindow(const QString &infoJson)
{
    if (!m_pendingCaptureCallback) {
        return;
    }

    const quint64 gen = m_captureGen;
    const auto obj = QJsonDocument::fromJson(infoJson.toUtf8()).object();
    const bool valid = obj.value(QStringLiteral("valid")).toBool(false);
    const QString winId = obj.value(QStringLiteral("windowId")).toString();

    if (!valid || winId.isEmpty()) {
        auto cb = std::move(m_pendingCaptureCallback);
        cb();
        return;
    }

    auto onDone = std::make_shared<std::function<void()>>(std::move(m_pendingCaptureCallback));
    auto doneFlag = std::make_shared<bool>(false);
    const QString thumbDir = KWinDeckPaths::runtimeDir() + QStringLiteral("/thumbs");
    QDir().mkpath(thumbDir);
    ++m_thumbRevision;
    const QString rawPath = QStringLiteral("%1/raw_%2.jpg").arg(thumbDir).arg(m_thumbRevision);

    QPointer<QProcess> proc = new QProcess(this);
    QPointer<QTimer> guardTimer = new QTimer(this);
    guardTimer->setSingleShot(true);

    auto finishOnce = [this, proc, guardTimer, rawPath, winId, gen, onDone, doneFlag]() {
        if (*doneFlag) {
            return;
        }
        *doneFlag = true;
        if (guardTimer) {
            guardTimer->stop();
            guardTimer->deleteLater();
        }
        if (proc) {
            proc->disconnect(this);
            if (proc->state() != QProcess::NotRunning) {
                proc->kill();
            }
            proc->deleteLater();
        }
        if (gen == m_captureGen && QFile::exists(rawPath) && QFile(rawPath).size() > 1500) {
            m_pendingWindowId = winId;
            m_pendingRawPath = rawPath;
            m_lastCapturedScreenUrl = QUrl::fromLocalFile(rawPath).toString();
            emit lastCaptureChanged();
        } else {
            QFile::remove(rawPath);
        }
        if (gen == m_captureGen && onDone && *onDone) {
            (*onDone)();
        }
    };

    connect(proc, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished), this, finishOnce);
    connect(proc, &QProcess::errorOccurred, this, finishOnce);
    connect(guardTimer, &QTimer::timeout, this, finishOnce);

    guardTimer->start(900);
    proc->start(QStringLiteral("spectacle"),
                {QStringLiteral("-b"), QStringLiteral("-n"), QStringLiteral("-m"), QStringLiteral("-o"), rawPath});
}

void LauncherManager::minimizeAllAndRefresh()
{
    m_focusConfirmTimer.stop();
    loadExternalGames();
    const qint64 nowMs = QDateTime::currentMSecsSinceEpoch();
    if (m_steamGames.isEmpty() || (nowMs - m_lastSteamScanMs) > 60000) {
        scanSteamGames();
        m_lastSteamScanMs = nowMs;
    }
    m_waitingWindowReport = true;

    const QString js = QStringLiteral(R"(
        const wins = workspace.windowList();
        const activeWin = workspace.activeWindow;
        const activeId = (activeWin && activeWin.internalId) ? activeWin.internalId.toString() : "";
        const out = [];
        for (let i = 0; i < wins.length; i++) {
            const w = wins[i];
            if (!w || !w.normalWindow || w.skipTaskbar || w.desktopWindow || w.dock) continue;
            const cls = (w.resourceClass || "").toString();
            if (cls === "kwindeck" || cls === "plasmashell" || cls === "krunner") continue;
            const wid = w.internalId ? w.internalId.toString() : "";
            w.minimized = true;
            out.push({
                windowId: wid,
                caption: (w.caption || "").toString(),
                resourceClass: cls,
                pid: w.pid || 0,
                minimized: true,
                wasActive: wid === activeId
            });
        }
        out.sort((a, b) => (b.wasActive ? 1 : 0) - (a.wasActive ? 1 : 0));
        callDBus("dev.al4x.KWinDeck", "/Windows", "dev.al4x.KWinDeck.Windows", "reportWindows", JSON.stringify(out));
    )");
    runKWinScript(QStringLiteral("minimize-and-list"), js);

    QTimer::singleShot(350, this, [this]() {
        if (m_waitingWindowReport) {
            m_waitingWindowReport = false;
            rebuildUnifiedTiles();
        }
    });
}

void LauncherManager::refreshRunningWindows()
{
    const QString js = QStringLiteral(R"(
        const wins = workspace.windowList();
        const out = [];
        for (let i = 0; i < wins.length; i++) {
            const w = wins[i];
            if (!w || !w.normalWindow || w.skipTaskbar || w.desktopWindow || w.dock) continue;
            const cls = (w.resourceClass || "").toString();
            if (cls === "kwindeck" || cls === "plasmashell" || cls === "krunner") continue;
            out.push({
                windowId: w.internalId ? w.internalId.toString() : "",
                caption: (w.caption || "").toString(),
                resourceClass: cls,
                pid: w.pid || 0,
                minimized: !!w.minimized
            });
        }
        callDBus("dev.al4x.KWinDeck", "/Windows", "dev.al4x.KWinDeck.Windows", "reportWindows", JSON.stringify(out));
    )");
    runKWinScript(QStringLiteral("list-windows"), js);
}

void LauncherManager::reportWindows(const QString &windowsJson)
{
    m_waitingWindowReport = false;
    m_runningWindows.clear();
    QSet<QString> aliveIds;
    const auto arr = QJsonDocument::fromJson(windowsJson.toUtf8()).array();
    for (const auto &v : arr) {
        const auto obj = v.toObject();
        TileData t;
        t.windowId = obj.value(QStringLiteral("windowId")).toString();
        aliveIds.insert(t.windowId);
        t.resourceClass = obj.value(QStringLiteral("resourceClass")).toString();
        t.pid = obj.value(QStringLiteral("pid")).toInt();
        t.minimized = obj.value(QStringLiteral("minimized")).toBool();
        t.wasActive = obj.value(QStringLiteral("wasActive")).toBool(false);
        if (!t.wasActive && !m_pendingWindowId.isEmpty() && t.windowId == m_pendingWindowId) {
            t.wasActive = true;
        }
        t.running = true;
        t.source = QStringLiteral("running");
        t.id = QStringLiteral("win:") + t.windowId;

        QString caption = obj.value(QStringLiteral("caption")).toString().trimmed();
        if (caption.isEmpty()) {
            caption = t.resourceClass;
        }
        if (caption.size() > 36) {
            caption = caption.left(33) + QStringLiteral("...");
        }
        t.name = caption;
        t.accentColor = accentForName(t.resourceClass.isEmpty() ? t.name : t.resourceClass);
        t.iconGlyph = glyphForClass(t.resourceClass, t.name);

        if (t.pid > 0) {
            QFile envFile(QStringLiteral("/proc/%1/environ").arg(t.pid));
            if (envFile.open(QIODevice::ReadOnly)) {
                const QByteArray raw = envFile.readAll();
                const auto vars = raw.split('\0');
                for (const auto &kv : vars) {
                    if (kv.startsWith("SteamAppId=")) {
                        t.appId = QString::fromUtf8(kv.mid(11)).trimmed();
                        break;
                    }
                    if (kv.startsWith("SteamGameId=")) {
                        t.appId = QString::fromUtf8(kv.mid(12)).trimmed();
                        break;
                    }
                    if (kv.startsWith("STEAM_COMPAT_APP_ID=")) {
                        t.appId = QString::fromUtf8(kv.mid(20)).trimmed();
                        break;
                    }
                }
            }
        }

        if (!m_pendingWindowId.isEmpty() && t.windowId == m_pendingWindowId && !m_pendingRawPath.isEmpty()) {
            const QString rawPath = m_pendingRawPath;
            m_pendingWindowId.clear();
            m_pendingRawPath.clear();
            QImage img(rawPath);
            if (!img.isNull()) {
                QImage thumb = img.width() > 480 ? img.scaledToWidth(480, Qt::SmoothTransformation) : img;
                QString safeId = t.windowId;
                safeId.replace(QRegularExpression(QStringLiteral("[^a-zA-Z0-9_-]")), QStringLiteral("_"));
                ++m_thumbRevision;
                const QString outPath = KWinDeckPaths::runtimeDir() + QStringLiteral("/thumbs/t_%1_%2.jpg").arg(safeId).arg(m_thumbRevision);
                if (thumb.save(outPath, "JPEG", 76)) {
                    const QString oldUrl = m_windowThumbs.value(t.windowId);
                    if (!oldUrl.isEmpty()) {
                        QFile::remove(QUrl(oldUrl).toLocalFile());
                    }
                    m_windowThumbs.insert(t.windowId, QUrl::fromLocalFile(outPath).toString());
                }
            }
        }

        m_runningWindows.append(t);
    }

    for (auto it = m_windowThumbs.begin(); it != m_windowThumbs.end();) {
        if (!aliveIds.contains(it.key())) {
            const QString localPath = QUrl(it.value()).toLocalFile();
            if (!localPath.isEmpty()) {
                QFile::remove(localPath);
            }
            it = m_windowThumbs.erase(it);
        } else {
            ++it;
        }
    }

    rebuildUnifiedTiles();

    if (m_isLaunching && !m_launchCompleting) {
        checkLaunchedWindowAppeared();
    }
}

void LauncherManager::touchMru(const QString &tileId)
{
    if (tileId.isEmpty()) {
        return;
    }
    m_mruIds.removeAll(tileId);
    m_mruIds.prepend(tileId);
    if (m_mruIds.size() > 64) {
        m_mruIds.resize(64);
    }
}

void LauncherManager::rebuildUnifiedTiles()
{
    QList<TileData> unified;
    QSet<QString> matchedWindowIds;

    auto attachRunning = [&](TileData &tile) {
        for (const auto &rw : m_runningWindows) {
            if (matchedWindowIds.contains(rw.windowId)) {
                continue;
            }
            const bool matchAppId = !tile.appId.isEmpty() && tile.appId == rw.appId;
            const bool matchName = rw.name.contains(tile.name, Qt::CaseInsensitive)
                                   || (!rw.resourceClass.isEmpty()
                                       && tile.name.contains(rw.resourceClass, Qt::CaseInsensitive));
            if (matchAppId || matchName) {
                tile.running = true;
                tile.minimized = rw.minimized;
                tile.wasActive = rw.wasActive;
                tile.windowId = rw.windowId;
                tile.resourceClass = rw.resourceClass;
                tile.pid = rw.pid;
                matchedWindowIds.insert(rw.windowId);
                return;
            }
        }
    };

    QList<TileData> library = m_steamGames;
    library.append(m_externalGames);
    for (auto &tile : library) {
        attachRunning(tile);
    }

    QList<TileData> runningTiles;
    QList<TileData> idleTiles;

    for (const auto &tile : library) {
        if (tile.running) {
            if (tile.wasActive) {
                touchMru(tile.id);
            }
            runningTiles.append(tile);
        } else {
            idleTiles.append(tile);
        }
    }

    for (auto rw : m_runningWindows) {
        if (matchedWindowIds.contains(rw.windowId)) {
            continue;
        }
        if (!rw.appId.isEmpty()) {
            rw.headerArt = findSteamArt(rw.appId, {QStringLiteral("library_header.jpg"), QStringLiteral("header.jpg"), QStringLiteral("library_capsule.jpg")});
            rw.heroArt = findSteamArt(rw.appId, {QStringLiteral("library_hero.jpg"), QStringLiteral("library_header.jpg")});
        }
        if (rw.headerArt.isEmpty() && m_windowThumbs.contains(rw.windowId)) {
            rw.headerArt = m_windowThumbs.value(rw.windowId);
        }
        if (rw.wasActive) {
            touchMru(rw.id);
        }
        runningTiles.append(rw);
    }

    auto mruRank = [&](const TileData &t) -> int {
        const int idx = m_mruIds.indexOf(t.id);
        return idx >= 0 ? idx : 100000;
    };

    std::stable_sort(runningTiles.begin(), runningTiles.end(), [&](const TileData &a, const TileData &b) {
        if (a.wasActive != b.wasActive) {
            return a.wasActive;
        }
        return mruRank(a) < mruRank(b);
    });

    std::stable_sort(idleTiles.begin(), idleTiles.end(), [&](const TileData &a, const TileData &b) {
        return mruRank(a) < mruRank(b);
    });

    unified.append(runningTiles);
    unified.append(idleTiles);

    m_tiles.clear();
    m_libraryGames.clear();
    QString detectedAppId;
    QString detectedGameName;

    for (const auto &t : unified) {
        const QString liveThumb = (t.running && !t.windowId.isEmpty()) ? m_windowThumbs.value(t.windowId) : QString();
        QVariantMap map;
        map.insert(QStringLiteral("id"), t.id);
        map.insert(QStringLiteral("name"), t.name);
        map.insert(QStringLiteral("source"), t.source);
        map.insert(QStringLiteral("command"), t.command);
        map.insert(QStringLiteral("appId"), t.appId);
        map.insert(QStringLiteral("headerArt"), !liveThumb.isEmpty() ? liveThumb : t.headerArt);
        map.insert(QStringLiteral("heroArt"), t.heroArt);
        map.insert(QStringLiteral("accentColor"), t.accentColor);
        map.insert(QStringLiteral("iconGlyph"), t.iconGlyph);
        map.insert(QStringLiteral("running"), t.running);
        map.insert(QStringLiteral("minimized"), t.minimized);
        map.insert(QStringLiteral("windowId"), t.windowId);
        map.insert(QStringLiteral("resourceClass"), t.resourceClass);
        map.insert(QStringLiteral("pid"), t.pid);
        m_tiles.append(map);

        if (t.source == QStringLiteral("steam") || t.source == QStringLiteral("external")) {
            QVariantMap libMap = map;
            libMap.insert(QStringLiteral("headerArt"), t.headerArt);
            m_libraryGames.append(libMap);
        }
        if (detectedAppId.isEmpty() && t.running && !t.appId.isEmpty()) {
            detectedAppId = t.appId;
            detectedGameName = t.name;
        }
    }

    if (detectedAppId.isEmpty() && !m_launchedSteamAppId.isEmpty()) {
        const qint64 elapsed = QDateTime::currentMSecsSinceEpoch() - m_launchedSteamAtMs;
        if (elapsed < 45000) {
            detectedAppId = m_launchedSteamAppId;
            detectedGameName = m_launchedSteamName;
        } else {
            m_launchedSteamAppId.clear();
            m_launchedSteamName.clear();
        }
    }

    if (m_activeSteamAppId != detectedAppId || m_activeSteamGameName != detectedGameName) {
        m_activeSteamAppId = detectedAppId;
        m_activeSteamGameName = detectedGameName;
        emit activeSteamGameChanged(m_activeSteamAppId, m_activeSteamGameName);
    }

    emit tilesChanged();
}

void LauncherManager::activateTile(int index)
{
    activateTileDeferredHide(index);
    emit requestHideOverlay();
}

void LauncherManager::activateTileByIdDeferredHide(const QString &tileId)
{
    for (int i = 0; i < m_tiles.size(); ++i) {
        if (m_tiles[i].toMap().value(QStringLiteral("id")).toString() == tileId) {
            activateTileDeferredHide(i);
            return;
        }
    }
}

void LauncherManager::focusWindowById(const QString &winId)
{
    if (winId.isEmpty()) {
        return;
    }
    const QString winIdJson = QString::fromUtf8(QJsonDocument(QJsonArray{winId}).toJson(QJsonDocument::Compact));
    const QString js = QStringLiteral(R"(
        const targetId = (%1)[0];
        const wins = workspace.windowList();
        for (let i = 0; i < wins.length; i++) {
            const w = wins[i];
            if (!w || !w.normalWindow || w.skipTaskbar || w.desktopWindow || w.dock) continue;
            const cls = (w.resourceClass || "").toString();
            if (cls === "kwindeck" || cls === "plasmashell" || cls === "krunner") continue;
            if (w.internalId && w.internalId.toString() === targetId) {
                w.minimized = false;
                workspace.activeWindow = w;
            } else {
                w.minimized = true;
            }
        }
    )").arg(winIdJson);
    runKWinScript(QStringLiteral("focus-window"), js);
    m_pendingFocusJs = js;
    m_focusConfirmTimer.start(260);
}

void LauncherManager::launchTileWithSplash(const QString &tileId)
{
    int idx = -1;
    for (int i = 0; i < m_tiles.size(); ++i) {
        if (m_tiles[i].toMap().value(QStringLiteral("id")).toString() == tileId) {
            idx = i;
            break;
        }
    }
    if (idx < 0) {
        return;
    }

    const auto map = m_tiles[idx].toMap();
    if (map.value(QStringLiteral("running")).toBool()) {
        activateTile(idx);
        return;
    }

    m_launchPollTimer.stop();
    m_launchSettleTimer.stop();
    m_launchHideTimer.stop();

    m_preLaunchWindowIds.clear();
    for (const auto &rw : m_runningWindows) {
        if (!rw.windowId.isEmpty()) {
            m_preLaunchWindowIds.insert(rw.windowId);
        }
    }

    m_launchingTile = map;
    m_isLaunching = true;
    m_launchCompleting = false;
    m_launchStartedAtMs = QDateTime::currentMSecsSinceEpoch();
    const QString source = map.value(QStringLiteral("source")).toString();
    m_launchStatus = (source == QStringLiteral("steam"))
                         ? tr("Launching via Steam...")
                         : tr("Launching...");
    emit launchingChanged();
    emit launchStarted();

    activateTileDeferredHide(idx);
    if (m_isLaunching) {
        m_launchPollTimer.start();
    }
}

void LauncherManager::cancelLaunch()
{
    m_launchPollTimer.stop();
    m_launchSettleTimer.stop();
    m_launchHideTimer.stop();
    if (!m_isLaunching && !m_launchCompleting && m_launchingTile.isEmpty()) {
        return;
    }
    m_isLaunching = false;
    m_launchCompleting = false;
    m_launchingTile.clear();
    m_launchStatus.clear();
    m_preLaunchWindowIds.clear();
    emit launchingChanged();
}

void LauncherManager::checkLaunchedWindowAppeared()
{
    if (!m_isLaunching || m_launchCompleting || m_launchSettleTimer.isActive()) {
        return;
    }

    const QString source = m_launchingTile.value(QStringLiteral("source")).toString();
    const QString expectedAppId = m_launchingTile.value(QStringLiteral("appId")).toString();
    const qint64 elapsed = QDateTime::currentMSecsSinceEpoch() - m_launchStartedAtMs;

    auto isSteamHelper = [](const TileData &rw) {
        const QString cls = rw.resourceClass.toLower();
        const QString cap = rw.name.toLower();
        if (cls.contains(QStringLiteral("steamwebhelper")) || cls == QStringLiteral("steam")) {
            return true;
        }
        if (cap.startsWith(QStringLiteral("steam")) || cap.contains(QStringLiteral("updating")) || cap.contains(QStringLiteral("launching"))) {
            return true;
        }
        return false;
    };

    QString matchedWinId;

    if (source == QStringLiteral("steam") && !expectedAppId.isEmpty()) {
        for (const auto &rw : m_runningWindows) {
            if (!m_preLaunchWindowIds.contains(rw.windowId) && rw.appId == expectedAppId) {
                matchedWinId = rw.windowId;
                break;
            }
        }
        if (matchedWinId.isEmpty() && elapsed >= 2500) {
            for (const auto &rw : m_runningWindows) {
                if (!m_preLaunchWindowIds.contains(rw.windowId) && !isSteamHelper(rw)) {
                    matchedWinId = rw.windowId;
                    break;
                }
            }
        }
    } else {
        for (const auto &rw : m_runningWindows) {
            if (!m_preLaunchWindowIds.contains(rw.windowId)) {
                matchedWinId = rw.windowId;
                break;
            }
        }
    }

    if (matchedWinId.isEmpty()) {
        return;
    }

    m_launchPollTimer.stop();
    m_launchStatus = tr("Ready!");
    emit launchingChanged();
    focusWindowById(matchedWinId);
    m_launchSettleTimer.start(350);
}

void LauncherManager::activateTileDeferredHide(int index)
{
    if (index < 0 || index >= m_tiles.size()) {
        return;
    }
    const auto map = m_tiles[index].toMap();
    const QString tileId = map.value(QStringLiteral("id")).toString();
    touchMru(tileId);
    const bool running = map.value(QStringLiteral("running")).toBool();
    const QString winId = map.value(QStringLiteral("windowId")).toString();
    const QString source = map.value(QStringLiteral("source")).toString();
    const QString appId = map.value(QStringLiteral("appId")).toString();
    const QString name = map.value(QStringLiteral("name")).toString();

    if (!appId.isEmpty()) {
        m_launchedSteamAppId = appId;
        m_launchedSteamName = name;
        m_launchedSteamAtMs = QDateTime::currentMSecsSinceEpoch();
        if (m_activeSteamAppId != appId || m_activeSteamGameName != name) {
            m_activeSteamAppId = appId;
            m_activeSteamGameName = name;
            emit activeSteamGameChanged(m_activeSteamAppId, m_activeSteamGameName);
        }
    }

    if (running && !winId.isEmpty()) {
        focusWindowById(winId);
        return;
    }

    const QString command = map.value(QStringLiteral("command")).toString();

    if (source == QStringLiteral("steam") && !appId.isEmpty()) {
        if (!KWinDeckPaths::launchSteamUri(QStringLiteral("steam://rungameid/") + appId, m_steamPathOverride)) {
            cancelLaunch();
            emit launchAborted();
            emit statusMessage(tr("Steam not found to launch %1.").arg(name));
        }
    } else if (!command.isEmpty()) {
        if (!QProcess::startDetached(QStringLiteral("systemd-run"),
                                     {QStringLiteral("--user"), QStringLiteral("--scope"),
                                      QStringLiteral("--collect"), QStringLiteral("--quiet"),
                                      QStringLiteral("/bin/sh"), QStringLiteral("-c"), command})) {
            cancelLaunch();
            emit launchAborted();
            emit statusMessage(tr("Failed to launch %1.").arg(name));
        }
    }
}

void LauncherManager::closeRunningTile(int index)
{
    if (index < 0 || index >= m_tiles.size()) {
        return;
    }
    const auto map = m_tiles[index].toMap();
    closeRunningTileByWindowId(map.value(QStringLiteral("windowId")).toString(),
                               map.value(QStringLiteral("name")).toString());
}

void LauncherManager::closeRunningTileByWindowId(const QString &winId, const QString &name)
{
    if (winId.isEmpty()) {
        return;
    }

    const QString winIdJson = QString::fromUtf8(QJsonDocument(QJsonArray{winId}).toJson(QJsonDocument::Compact));
    const QString js = QStringLiteral(R"(
        const targetId = (%1)[0];
        const wins = workspace.windowList();
        for (let i = 0; i < wins.length; i++) {
            const w = wins[i];
            if (w && w.internalId && w.internalId.toString() === targetId) {
                w.closeWindow();
                break;
            }
        }
    )").arg(winIdJson);
    runKWinScript(QStringLiteral("close-window"), js);
    emit statusMessage(tr("Closing %1...").arg(name.isEmpty() ? tr("app") : name));
    QTimer::singleShot(300, this, &LauncherManager::refreshRunningWindows);
}

QString LauncherManager::accentForName(const QString &name) const
{
    static const QStringList kPalette = {
        QStringLiteral("#107C10"),
        QStringLiteral("#0078D7"),
        QStringLiteral("#5C2D91"),
        QStringLiteral("#D83B01"),
        QStringLiteral("#008272"),
        QStringLiteral("#B4009E"),
        QStringLiteral("#2D7D9A")
    };
    const uint h = qHash(name);
    return kPalette[h % kPalette.size()];
}

QString LauncherManager::glyphForClass(const QString &cls, const QString &name) const
{
    const QString s = (cls + QLatin1Char(' ') + name).toLower();
    if (s.contains(QStringLiteral("discord"))) return QStringLiteral("chat");
    if (s.contains(QStringLiteral("firefox")) || s.contains(QStringLiteral("chrom")) || s.contains(QStringLiteral("brave")) || s.contains(QStringLiteral("mozilla"))) return QStringLiteral("browser");
    if (s.contains(QStringLiteral("spotify")) || s.contains(QStringLiteral("music")) || s.contains(QStringLiteral("mpv"))) return QStringLiteral("music");
    if (s.contains(QStringLiteral("steam"))) return QStringLiteral("gamepad");
    if (s.contains(QStringLiteral("kitty")) || s.contains(QStringLiteral("konsole")) || s.contains(QStringLiteral("term"))) return QStringLiteral("terminal");
    if (s.contains(QStringLiteral("code")) || s.contains(QStringLiteral("cursor"))) return QStringLiteral("terminal");
    return QStringLiteral("window");
}
