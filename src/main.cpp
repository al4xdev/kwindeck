#include "AudioManager.h"
#include "DisplayManager.h"
#include "GamepadManager.h"
#include "KWinDeckPaths.h"
#include "LauncherManager.h"
#include "MediaManager.h"
#include "OverlayController.h"
#include "SoundManager.h"
#include "SteamAchievementsManager.h"
#include "SystemMonitor.h"
#include "VoiceDjManager.h"

#include <QCommandLineParser>
#include <QDebug>
#include <QGuiApplication>
#include <QLocalServer>
#include <QLocalSocket>
#include <QLocale>
#include <QLockFile>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QThread>
#include <QTimer>
#include <QTranslator>

namespace {
bool sendIpcCommand(const QString &socketPath, const QString &cmd)
{
    QLocalSocket socket;
    socket.connectToServer(socketPath);
    if (!socket.waitForConnected(250)) {
        return false;
    }
    socket.write(cmd.toUtf8() + '\n');
    socket.flush();
    socket.waitForBytesWritten(250);
    socket.disconnectFromServer();
    return true;
}
}

int main(int argc, char *argv[])
{
    if (qEnvironmentVariableIsEmpty("WAYLAND_DISPLAY")) {
        qWarning("KWinDeck requires a KDE Plasma 6 Wayland session (WAYLAND_DISPLAY is not set).");
        return 1;
    }

    qputenv("QT_QPA_PLATFORM", "wayland");
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("kwindeck"));
    app.setOrganizationName(QStringLiteral("kwindeck"));
#ifdef KWINDECK_VERSION
    app.setApplicationVersion(QStringLiteral(KWINDECK_VERSION));
#endif
    app.setQuitOnLastWindowClosed(false);

    QTranslator translator;
    if (translator.load(QLocale::system(), QStringLiteral("kwindeck"), QStringLiteral("_"), QStringLiteral(":/i18n"))) {
        app.installTranslator(&translator);
    }

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral("KWinDeck — Console Dashboard & Quick Panel for KDE Plasma 6 Wayland"));
    parser.addHelpOption();
    parser.addVersionOption();
    QCommandLineOption optToggleDash(QStringLiteral("toggle-dashboard"), QStringLiteral("Toggle KWinDeck Dashboard"));
    QCommandLineOption optToggleQuick(QStringLiteral("toggle-quick"), QStringLiteral("Toggle Quick Panel"));
    QCommandLineOption optShowDash(QStringLiteral("show-dashboard"), QStringLiteral("Show KWinDeck Dashboard"));
    QCommandLineOption optShowQuick(QStringLiteral("show-quick"), QStringLiteral("Show Quick Panel"));
    QCommandLineOption optHide(QStringLiteral("hide"), QStringLiteral("Hide overlay"));
    QCommandLineOption optQuit(QStringLiteral("quit"), QStringLiteral("Quit running daemon"));
    parser.addOptions({optToggleDash, optToggleQuick, optShowDash, optShowQuick, optHide, optQuit});
    parser.process(app);

    QString initialCmd;
    if (parser.isSet(optToggleDash)) initialCmd = QStringLiteral("toggle-dashboard");
    else if (parser.isSet(optToggleQuick)) initialCmd = QStringLiteral("toggle-quick");
    else if (parser.isSet(optShowDash)) initialCmd = QStringLiteral("show-dashboard");
    else if (parser.isSet(optShowQuick)) initialCmd = QStringLiteral("show-quick");
    else if (parser.isSet(optHide)) initialCmd = QStringLiteral("hide");
    else if (parser.isSet(optQuit)) initialCmd = QStringLiteral("quit");

    const QString socketPath = KWinDeckPaths::ipcSocketPath();
    const QString lockPath = KWinDeckPaths::runtimeDir() + QStringLiteral("/kwindeck.lock");

    if (!initialCmd.isEmpty()) {
        if (sendIpcCommand(socketPath, initialCmd)) {
            return 0;
        }
        if (initialCmd == QStringLiteral("quit") || initialCmd == QStringLiteral("hide")) {
            return 0;
        }
    } else if (sendIpcCommand(socketPath, QStringLiteral("ping"))) {
        qInfo("KWinDeck is already running.");
        return 0;
    }

    QLockFile instanceLock(lockPath);
    instanceLock.setStaleLockTime(0);
    if (!instanceLock.tryLock(0)) {
        const QString cmdToSend = initialCmd.isEmpty() ? QStringLiteral("ping") : initialCmd;
        for (int attempt = 0; attempt < 20; ++attempt) {
            QThread::msleep(100);
            if (sendIpcCommand(socketPath, cmdToSend)) {
                if (initialCmd.isEmpty()) {
                    qInfo("KWinDeck is already running.");
                }
                return 0;
            }
        }
        qWarning("KWinDeck instance lock is held at %s, aborting duplicate start.", qPrintable(lockPath));
        return 1;
    }

    QLocalServer::removeServer(socketPath);
    QLocalServer ipcServer;
    ipcServer.setSocketOptions(QLocalServer::UserAccessOption);
    if (!ipcServer.listen(socketPath)) {
        qWarning("KWinDeck failed to bind IPC socket at %s: %s",
                 qPrintable(socketPath), qPrintable(ipcServer.errorString()));
        return 1;
    }

    OverlayController overlay;
    AudioManager audio;
    MediaManager media;
    DisplayManager display;
    LauncherManager launcher;
    launcher.setSteamPath(overlay.steamPath());
    GamepadManager gamepad;
    SystemMonitor sysmon;
    VoiceDjManager voiceDj;
    voiceDj.setGeminiModel(overlay.geminiModel());
    SteamAchievementsManager steamAch;
    steamAch.setSteamPath(overlay.steamPath());
    steamAch.setSteamLanguage(overlay.steamLanguage());
    steamAch.setApiKey(overlay.steamApiKey());
    SoundManager sfx;
    sfx.setEnabled(overlay.sfxEnabled());

    auto openDashboardWithThumb = [&]() {
        if (overlay.mode() == QStringLiteral("launching")) {
            launcher.cancelLaunch();
            overlay.showDashboard();
            return;
        }
        if (!overlay.isVisible()) {
            launcher.captureActiveWindowThen([&]() {
                overlay.showDashboard();
            });
        } else {
            overlay.toggleDashboard();
        }
    };

    auto dispatchCommand = [&](const QString &cmd) {
        if (cmd == QStringLiteral("ping")) return;
        if (cmd == QStringLiteral("toggle-dashboard")) openDashboardWithThumb();
        else if (cmd == QStringLiteral("toggle-quick")) overlay.toggleQuick();
        else if (cmd == QStringLiteral("show-dashboard")) {
            launcher.captureActiveWindowThen([&]() { overlay.showDashboard(); });
        }
        else if (cmd == QStringLiteral("show-quick")) overlay.showQuick();
        else if (cmd == QStringLiteral("hide")) overlay.hideOverlay();
        else if (cmd == QStringLiteral("quit")) app.quit();
    };

    QObject::connect(&ipcServer, &QLocalServer::newConnection, &app, [&]() {
        while (auto *client = ipcServer.nextPendingConnection()) {
            QObject::connect(client, &QLocalSocket::disconnected, client, &QObject::deleteLater);
            QObject::connect(client, &QLocalSocket::readyRead, client, [client, &dispatchCommand]() {
                const QString cmd = QString::fromUtf8(client->readAll()).trimmed();
                dispatchCommand(cmd);
                client->disconnectFromServer();
            });
        }
    });

    QObject::connect(&gamepad, &GamepadManager::guidePressed, &overlay, openDashboardWithThumb);
    QObject::connect(&gamepad, &GamepadManager::guideAPressed, &overlay, &OverlayController::toggleQuick);
    QObject::connect(&overlay, &OverlayController::modeChanged, &gamepad, [&]() {
        gamepad.setOverlayActive(overlay.isVisible());
        if (overlay.mode() != QStringLiteral("launching") && launcher.isLaunching()) {
            launcher.cancelLaunch();
        }
    });
    QObject::connect(&overlay, &OverlayController::configChanged, &steamAch, [&]() {
        launcher.setSteamPath(overlay.steamPath());
        steamAch.setSteamPath(overlay.steamPath());
        steamAch.setSteamLanguage(overlay.steamLanguage());
        steamAch.setApiKey(overlay.steamApiKey());
        voiceDj.setGeminiModel(overlay.geminiModel());
        sfx.setEnabled(overlay.sfxEnabled());
    });
    QObject::connect(&launcher, &LauncherManager::activeSteamGameChanged, &steamAch,
                     [&](const QString &appId, const QString &gameName) {
                         steamAch.setActiveGame(appId, gameName);
                     });
    QObject::connect(&overlay, &OverlayController::overlayShown, &app, [&](const QString &mode) {
        audio.refresh();
        media.refresh();
        display.refresh();
        sysmon.refresh();
        if (mode == QStringLiteral("dashboard")) {
            sfx.play(QStringLiteral("fly_in"));
            launcher.minimizeAllAndRefresh();
        } else if (mode == QStringLiteral("quick")) {
            sfx.play(QStringLiteral("fly_in"));
            launcher.refreshRunningWindows();
            if (steamAch.hasActiveGame()) {
                steamAch.refresh();
            }
        } else if (mode == QStringLiteral("launching")) {
            if (steamAch.hasActiveGame()) {
                steamAch.refresh();
            }
        }
    });
    QObject::connect(&launcher, &LauncherManager::launchStarted, &overlay, &OverlayController::showLaunching);
    QObject::connect(&launcher, &LauncherManager::launchAborted, &overlay, [&]() {
        if (overlay.mode() == QStringLiteral("launching")) {
            overlay.showDashboard();
        }
    });
    QObject::connect(&launcher, &LauncherManager::requestHideOverlay, &overlay, &OverlayController::hideOverlay);
    QObject::connect(&launcher, &LauncherManager::statusMessage, &overlay, [&](const QString &msg) {
        overlay.showToast(msg);
    });
    QObject::connect(&display, &DisplayManager::statusMessage, &overlay, [&](const QString &msg) {
        overlay.showToast(msg);
    });
    QObject::connect(&voiceDj, &VoiceDjManager::toastReady, &overlay, [&](const QString &msg) {
        overlay.showToast(msg, 5000);
        media.refresh();
    });

    QTimer liveRefresh;
    liveRefresh.setInterval(2500);
    QObject::connect(&liveRefresh, &QTimer::timeout, &app, [&]() {
        if (!overlay.isVisible()) {
            liveRefresh.stop();
            return;
        }
        sysmon.refresh();
        media.refresh();
        if (overlay.mode() == QStringLiteral("quick")) {
            audio.refresh();
        } else if (overlay.mode() == QStringLiteral("dashboard")) {
            launcher.refreshRunningWindows();
        }
    });
    QObject::connect(&overlay, &OverlayController::modeChanged, &liveRefresh, [&]() {
        if (overlay.isVisible()) {
            if (!liveRefresh.isActive()) {
                liveRefresh.start();
            }
        } else {
            liveRefresh.stop();
        }
    });

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("App"), &overlay);
    engine.rootContext()->setContextProperty(QStringLiteral("Audio"), &audio);
    engine.rootContext()->setContextProperty(QStringLiteral("Media"), &media);
    engine.rootContext()->setContextProperty(QStringLiteral("Display"), &display);
    engine.rootContext()->setContextProperty(QStringLiteral("Launcher"), &launcher);
    engine.rootContext()->setContextProperty(QStringLiteral("Gamepad"), &gamepad);
    engine.rootContext()->setContextProperty(QStringLiteral("SysMon"), &sysmon);
    engine.rootContext()->setContextProperty(QStringLiteral("VoiceDj"), &voiceDj);
    engine.rootContext()->setContextProperty(QStringLiteral("SteamAch"), &steamAch);
    engine.rootContext()->setContextProperty(QStringLiteral("Sfx"), &sfx);

    engine.loadFromModule(QStringLiteral("KWinDeck"), QStringLiteral("Main"));
    if (engine.rootObjects().isEmpty()) {
        return 1;
    }

    auto *quickWin = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    overlay.attachWindow(quickWin);

    if (!initialCmd.isEmpty()) {
        QTimer::singleShot(50, &app, [&, initialCmd]() {
            dispatchCommand(initialCmd);
        });
    }

    return app.exec();
}
