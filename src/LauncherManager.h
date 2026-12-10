#pragma once

#include <QHash>
#include <QNetworkAccessManager>
#include <QObject>
#include <QSet>
#include <QString>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <functional>

class LauncherManager : public QObject {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "dev.al4x.KWinDeck.Windows")
    Q_PROPERTY(QVariantList tiles READ tiles NOTIFY tilesChanged)
    Q_PROPERTY(QVariantList libraryGames READ libraryGames NOTIFY tilesChanged)
    Q_PROPERTY(QString activeSteamAppId READ activeSteamAppId NOTIFY activeSteamGameChanged)
    Q_PROPERTY(QString activeSteamGameName READ activeSteamGameName NOTIFY activeSteamGameChanged)
    Q_PROPERTY(QString lastCapturedScreenUrl READ lastCapturedScreenUrl NOTIFY lastCaptureChanged)
    Q_PROPERTY(bool isLaunching READ isLaunching NOTIFY launchingChanged)
    Q_PROPERTY(bool launchCompleting READ launchCompleting NOTIFY launchingChanged)
    Q_PROPERTY(QVariantMap launchingTile READ launchingTile NOTIFY launchingChanged)
    Q_PROPERTY(QString launchStatus READ launchStatus NOTIFY launchingChanged)

public:
    explicit LauncherManager(QObject *parent = nullptr);

    QVariantList tiles() const { return m_tiles; }
    QVariantList libraryGames() const { return m_libraryGames; }
    QString activeSteamAppId() const { return m_activeSteamAppId; }
    QString activeSteamGameName() const { return m_activeSteamGameName; }
    QString lastCapturedScreenUrl() const { return m_lastCapturedScreenUrl; }
    bool isLaunching() const { return m_isLaunching; }
    bool launchCompleting() const { return m_launchCompleting; }
    QVariantMap launchingTile() const { return m_launchingTile; }
    QString launchStatus() const { return m_launchStatus; }

    void setSteamPath(const QString &steamPath);
    Q_INVOKABLE void refreshAll();
    Q_INVOKABLE void refreshRunningWindows();
    Q_INVOKABLE void minimizeAllAndRefresh();
    Q_INVOKABLE void clearLastCapturedScreen();
    void captureActiveWindowThen(std::function<void()> onDone);
    Q_INVOKABLE void activateTile(int index);
    Q_INVOKABLE void activateTileDeferredHide(int index);
    Q_INVOKABLE void activateTileByIdDeferredHide(const QString &tileId);
    Q_INVOKABLE void launchTileWithSplash(const QString &tileId);
    Q_INVOKABLE void cancelLaunch();
    Q_INVOKABLE void closeRunningTile(int index);
    Q_INVOKABLE void closeRunningTileByWindowId(const QString &windowId, const QString &name = {});
    Q_INVOKABLE void addExternalGame(const QString &name, const QString &command, const QString &artPath = {});
    Q_INVOKABLE void removeExternalGame(const QString &id);
    Q_INVOKABLE void fetchSteamGridDbArt(const QString &gameName, const QString &apiKey);

public slots:
    Q_SCRIPTABLE void reportWindows(const QString &windowsJson);
    Q_SCRIPTABLE void reportActiveWindow(const QString &infoJson);

signals:
    void tilesChanged();
    void activeSteamGameChanged(const QString &appId, const QString &gameName);
    void lastCaptureChanged();
    void launchingChanged();
    void launchStarted();
    void launchAborted();
    void requestHideOverlay();
    void statusMessage(const QString &msg);
    void steamGridDbArtReady(const QString &localPath);

private:
    struct TileData {
        QString id;
        QString name;
        QString source;
        QString command;
        QString appId;
        QString headerArt;
        QString heroArt;
        QString accentColor;
        QString iconGlyph;
        bool running = false;
        bool minimized = false;
        bool wasActive = false;
        QString windowId;
        QString resourceClass;
        int pid = 0;
    };

    void scanSteamGames();
    void loadExternalGames();
    void saveExternalGames();
    void rebuildUnifiedTiles();
    void touchMru(const QString &tileId);
    void focusWindowById(const QString &winId);
    void checkLaunchedWindowAppeared();
    void runKWinScript(const QString &scriptName, const QString &jsCode);
    QString findSteamArt(const QString &appId, const QStringList &filenames) const;
    QString gamesConfigPath() const;
    QString accentForName(const QString &name) const;
    QString glyphForClass(const QString &cls, const QString &name) const;

    QList<TileData> m_steamGames;
    QList<TileData> m_externalGames;
    QList<TileData> m_runningWindows;
    QVariantList m_tiles;
    QVariantList m_libraryGames;
    QString m_activeSteamAppId;
    QString m_activeSteamGameName;
    QString m_steamPathOverride;
    QString m_launchedSteamAppId;
    QString m_launchedSteamName;
    qint64 m_launchedSteamAtMs = 0;
    QNetworkAccessManager m_nam;
    QHash<QString, QString> m_windowThumbs;
    QStringList m_mruIds;
    bool m_waitingWindowReport = false;
    qint64 m_lastSteamScanMs = 0;
    quint64 m_captureGen = 0;
    QTimer m_focusConfirmTimer;
    QString m_pendingFocusJs;
    QString m_pendingWindowId;
    QString m_pendingRawPath;
    QString m_lastCapturedScreenUrl;
    std::function<void()> m_pendingCaptureCallback;
    int m_thumbRevision = 0;
    bool m_isLaunching = false;
    bool m_launchCompleting = false;
    QVariantMap m_launchingTile;
    QString m_launchStatus;
    QSet<QString> m_preLaunchWindowIds;
    qint64 m_launchStartedAtMs = 0;
    QTimer m_launchPollTimer;
    QTimer m_launchSettleTimer;
    QTimer m_launchHideTimer;
};
