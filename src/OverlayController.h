#pragma once

#include <QObject>
#include <QString>
#include <QTimer>
#include <QQuickWindow>

class OverlayController : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString mode READ mode NOTIFY modeChanged)
    Q_PROPERTY(bool visible READ isVisible NOTIFY modeChanged)
    Q_PROPERTY(bool showDashboardSurface READ showDashboardSurface NOTIFY surfaceStateChanged)
    Q_PROPERTY(bool quickDrawerOpen READ quickDrawerOpen NOTIFY quickDrawerOpenChanged)
    Q_PROPERTY(QString clockText READ clockText NOTIFY clockTextChanged)
    Q_PROPERTY(QString userName READ userName CONSTANT)
    Q_PROPERTY(bool gamerModeActive READ gamerModeActive NOTIFY gamerModeActiveChanged)
    Q_PROPERTY(bool autoOpenOnGamerMode READ autoOpenOnGamerMode WRITE setAutoOpenOnGamerMode NOTIFY configChanged)
    Q_PROPERTY(bool sfxEnabled READ sfxEnabled WRITE setSfxEnabled NOTIFY configChanged)
    Q_PROPERTY(QString steamGridDbApiKey READ steamGridDbApiKey WRITE setSteamGridDbApiKey NOTIFY configChanged)
    Q_PROPERTY(QString steamApiKey READ steamApiKey WRITE setSteamApiKey NOTIFY configChanged)
    Q_PROPERTY(QString geminiApiKey READ geminiApiKey WRITE setGeminiApiKey NOTIFY configChanged)
    Q_PROPERTY(QString geminiModel READ geminiModel WRITE setGeminiModel NOTIFY configChanged)
    Q_PROPERTY(QString steamPath READ steamPath WRITE setSteamPath NOTIFY configChanged)
    Q_PROPERTY(QString steamLanguage READ steamLanguage WRITE setSteamLanguage NOTIFY configChanged)
    Q_PROPERTY(QString toastMessage READ toastMessage NOTIFY toastChanged)
    Q_PROPERTY(bool toastVisible READ toastVisible NOTIFY toastChanged)

public:
    explicit OverlayController(QObject *parent = nullptr);

    void attachWindow(QQuickWindow *window);

    QString mode() const { return m_mode; }
    bool isVisible() const { return m_mode != QStringLiteral("hidden"); }
    bool showDashboardSurface() const {
        return m_mode == QStringLiteral("dashboard")
               || (m_mode == QStringLiteral("hidden") && m_gamerModeActive)
               || (m_mode == QStringLiteral("quick") && m_quickOverDashboard);
    }
    bool quickDrawerOpen() const { return m_quickDrawerOpen; }
    QString clockText() const { return m_clockText; }
    QString userName() const { return m_userName; }
    bool gamerModeActive() const { return m_gamerModeActive; }
    bool autoOpenOnGamerMode() const { return m_autoOpenOnGamerMode; }
    bool sfxEnabled() const { return m_sfxEnabled; }
    QString steamGridDbApiKey() const { return m_steamGridDbApiKey; }
    QString steamApiKey() const { return m_steamApiKey; }
    QString geminiApiKey() const { return m_geminiApiKey; }
    QString geminiModel() const { return m_geminiModel; }
    QString steamPath() const { return m_steamPath; }
    QString steamLanguage() const { return m_steamLanguage; }
    QString toastMessage() const { return m_toastMessage; }
    bool toastVisible() const { return m_toastVisible; }

    void setAutoOpenOnGamerMode(bool enabled);
    void setSfxEnabled(bool enabled);
    void setSteamGridDbApiKey(const QString &key);
    void setSteamApiKey(const QString &key);
    void setGeminiApiKey(const QString &key);
    void setGeminiModel(const QString &model);
    void setSteamPath(const QString &path);
    void setSteamLanguage(const QString &lang);

    Q_INVOKABLE void toggleDashboard();
    Q_INVOKABLE void toggleQuick();
    Q_INVOKABLE void showDashboard();
    Q_INVOKABLE void showLaunching();
    Q_INVOKABLE void showQuick();
    Q_INVOKABLE void showQuickFromDashboard();
    Q_INVOKABLE void hideOverlay();
    Q_INVOKABLE void finishQuickClose();
    Q_INVOKABLE void toggleGamerMode();
    Q_INVOKABLE void refreshGamerMode();
    Q_INVOKABLE void openSteamBigPicture();
    Q_INVOKABLE void showToast(const QString &message, int durationMs = 4000);
    Q_INVOKABLE void powerAction(const QString &action);

signals:
    void modeChanged();
    void surfaceStateChanged();
    void quickDrawerOpenChanged();
    void clockTextChanged();
    void gamerModeActiveChanged();
    void configChanged();
    void toastChanged();
    void overlayShown(const QString &mode);

private:
    void setMode(const QString &newMode);
    void openQuickInternal(bool overDashboard);
    void applyWindowState();
    void updateClock();
    void loadConfig();
    void saveConfig();
    QString configPath() const;

    QQuickWindow *m_window = nullptr;
    QString m_mode = QStringLiteral("hidden");
    QString m_clockText;
    QString m_userName;
    bool m_gamerModeActive = false;
    bool m_gamerModeRefreshing = false;
    bool m_windowInOverlayLayer = false;
    bool m_quickOverDashboard = false;
    bool m_quickDrawerOpen = false;
    bool m_autoOpenOnGamerMode = true;
    bool m_sfxEnabled = true;
    QString m_steamGridDbApiKey;
    QString m_steamApiKey;
    QString m_geminiApiKey;
    QString m_geminiModel = QStringLiteral("gemini-2.5-flash");
    QString m_steamPath;
    QString m_steamLanguage;
    QString m_toastMessage;
    bool m_toastVisible = false;
    QTimer m_clockTimer;
    QTimer m_gamerModeTimer;
    QTimer m_toastTimer;
    QTimer m_quickOpenTimer;
    QTimer m_quickCloseTimer;
};
