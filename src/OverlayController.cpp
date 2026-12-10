#include "OverlayController.h"
#include "KWinDeckPaths.h"

#include <KWindowEffects>
#include <LayerShellQt/Window>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QRegion>
#include <QScreen>
#include <QStandardPaths>

OverlayController::OverlayController(QObject *parent)
    : QObject(parent)
{
    m_userName = qEnvironmentVariable("USER", QStringLiteral("gamer"));
    loadConfig();
    updateClock();
    refreshGamerMode();

    connect(&m_clockTimer, &QTimer::timeout, this, &OverlayController::updateClock);
    m_clockTimer.start(1000);

    connect(&m_gamerModeTimer, &QTimer::timeout, this, &OverlayController::refreshGamerMode);
    m_gamerModeTimer.start(2000);

    m_toastTimer.setSingleShot(true);
    connect(&m_toastTimer, &QTimer::timeout, this, [this]() {
        m_toastVisible = false;
        emit toastChanged();
    });

    m_quickOpenTimer.setSingleShot(true);
    connect(&m_quickOpenTimer, &QTimer::timeout, this, [this]() {
        if (m_mode == QStringLiteral("quick")) {
            m_quickDrawerOpen = true;
            emit quickDrawerOpenChanged();
        }
    });

    m_quickCloseTimer.setSingleShot(true);
    connect(&m_quickCloseTimer, &QTimer::timeout, this, &OverlayController::finishQuickClose);
}

void OverlayController::attachWindow(QQuickWindow *window)
{
    m_window = window;
    if (!m_window) {
        return;
    }

    auto *layerWin = LayerShellQt::Window::get(m_window);
    if (layerWin) {
        layerWin->setLayer(LayerShellQt::Window::LayerOverlay);
        layerWin->setAnchors(LayerShellQt::Window::Anchors(
            LayerShellQt::Window::AnchorTop
            | LayerShellQt::Window::AnchorBottom
            | LayerShellQt::Window::AnchorLeft
            | LayerShellQt::Window::AnchorRight));
        layerWin->setExclusiveZone(-1);
        layerWin->setKeyboardInteractivity(LayerShellQt::Window::KeyboardInteractivityExclusive);
        layerWin->setScope(QStringLiteral("kwindeck"));
    }

    m_window->setColor(Qt::transparent);
    applyWindowState();
}

void OverlayController::applyWindowState()
{
    if (!m_window) {
        return;
    }

    auto *layerWin = LayerShellQt::Window::get(m_window);

    if (m_mode == QStringLiteral("hidden") && !m_gamerModeActive) {
        m_windowInOverlayLayer = false;
        KWindowEffects::enableBlurBehind(m_window, false);
        m_window->hide();
        return;
    }

    if (m_mode == QStringLiteral("hidden") && m_gamerModeActive) {
        m_windowInOverlayLayer = false;
        KWindowEffects::enableBlurBehind(m_window, false);
        m_window->hide();
        if (layerWin) {
            layerWin->setLayer(LayerShellQt::Window::LayerBottom);
            layerWin->setKeyboardInteractivity(LayerShellQt::Window::KeyboardInteractivityNone);
        }
        m_window->show();
        return;
    }

    if (!m_windowInOverlayLayer || !m_window->isVisible()) {
        m_window->hide();
        if (layerWin) {
            layerWin->setLayer(LayerShellQt::Window::LayerOverlay);
            layerWin->setKeyboardInteractivity(LayerShellQt::Window::KeyboardInteractivityExclusive);
        }
        m_window->show();
        m_window->raise();
        m_window->requestActivate();
        m_windowInOverlayLayer = true;
    }

    if (m_mode == QStringLiteral("launching")) {
        KWindowEffects::enableBlurBehind(m_window, false);
    } else if (m_mode == QStringLiteral("quick") && !m_quickOverDashboard) {
        const QSize sz = m_window->screen() ? m_window->screen()->size() : m_window->size();
        const int drawerW = qRound(qBound(490.0, sz.width() * 0.25, 600.0));
        const QRegion drawerRegion(sz.width() - drawerW, 0, drawerW, sz.height());
        KWindowEffects::enableBlurBehind(m_window, true, drawerRegion);
    } else {
        KWindowEffects::enableBlurBehind(m_window, true);
    }
}

void OverlayController::setMode(const QString &newMode)
{
    if (m_mode == newMode) {
        return;
    }

    m_mode = newMode;
    emit modeChanged();
    emit surfaceStateChanged();

    applyWindowState();
    if (m_mode != QStringLiteral("hidden")) {
        emit overlayShown(m_mode);
    }
}

void OverlayController::toggleDashboard()
{
    if (m_mode == QStringLiteral("dashboard")) {
        if (m_gamerModeActive) {
            emit overlayShown(m_mode);
            return;
        }
        hideOverlay();
    } else {
        showDashboard();
    }
}

void OverlayController::toggleQuick()
{
    if (m_mode == QStringLiteral("quick")) {
        hideOverlay();
    } else {
        showQuick();
    }
}

void OverlayController::showDashboard()
{
    m_quickOpenTimer.stop();
    m_quickCloseTimer.stop();
    m_quickOverDashboard = false;
    m_quickDrawerOpen = false;
    emit quickDrawerOpenChanged();
    refreshGamerMode();
    setMode(QStringLiteral("dashboard"));
}

void OverlayController::showLaunching()
{
    m_quickOpenTimer.stop();
    m_quickCloseTimer.stop();
    m_quickOverDashboard = false;
    m_quickDrawerOpen = false;
    emit quickDrawerOpenChanged();
    setMode(QStringLiteral("launching"));
}

void OverlayController::openQuickInternal(bool overDashboard)
{
    m_quickOpenTimer.stop();
    m_quickCloseTimer.stop();
    m_quickOverDashboard = overDashboard;
    m_quickDrawerOpen = false;
    emit quickDrawerOpenChanged();
    refreshGamerMode();
    setMode(QStringLiteral("quick"));
    m_quickOpenTimer.start(16);
}

void OverlayController::showQuick()
{
    openQuickInternal(m_mode == QStringLiteral("dashboard"));
}

void OverlayController::showQuickFromDashboard()
{
    openQuickInternal(true);
}

void OverlayController::hideOverlay()
{
    m_quickOpenTimer.stop();
    if (m_mode == QStringLiteral("quick")) {
        if (!m_quickDrawerOpen) {
            if (!m_quickCloseTimer.isActive()) {
                finishQuickClose();
            }
            return;
        }
        m_quickDrawerOpen = false;
        emit quickDrawerOpenChanged();
        m_quickCloseTimer.start(210);
        return;
    }
    m_quickCloseTimer.stop();
    m_quickOverDashboard = false;
    setMode(QStringLiteral("hidden"));
}

void OverlayController::finishQuickClose()
{
    if (m_mode != QStringLiteral("quick") || m_quickDrawerOpen) {
        return;
    }
    if (m_quickOverDashboard) {
        m_quickOverDashboard = false;
        m_mode = QStringLiteral("dashboard");
        emit modeChanged();
        emit surfaceStateChanged();
        applyWindowState();
        return;
    }
    setMode(QStringLiteral("hidden"));
}

void OverlayController::toggleGamerMode()
{
    const bool enteringGamerMode = !m_gamerModeActive;
    if (!enteringGamerMode) {
        hideOverlay();
    }
    const QString script = QStandardPaths::findExecutable(QStringLiteral("kwindeck-toggle-gamemode"));
    if (!script.isEmpty()) {
        QProcess::startDetached(QStringLiteral("systemd-run"),
                                {QStringLiteral("--user"), QStringLiteral("--scope"),
                                 QStringLiteral("--collect"), QStringLiteral("--quiet"), script});
    } else {
        QProcess::startDetached(QStringLiteral("systemctl"),
                                {QStringLiteral("--user"),
                                 enteringGamerMode ? QStringLiteral("stop") : QStringLiteral("start"),
                                 QStringLiteral("plasma-plasmashell.service")});
    }
}

void OverlayController::refreshGamerMode()
{
    if (m_gamerModeRefreshing) {
        return;
    }
    m_gamerModeRefreshing = true;
    auto *proc = new QProcess(this);
    connect(proc, &QProcess::errorOccurred, this, [this, proc]() {
        m_gamerModeRefreshing = false;
        proc->deleteLater();
    });
    connect(proc, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished), this,
            [this, proc](int exitCode, QProcess::ExitStatus) {
                m_gamerModeRefreshing = false;
                const QStringList lines = QString::fromUtf8(proc->readAllStandardOutput())
                                              .trimmed()
                                              .split(QLatin1Char('\n'), Qt::SkipEmptyParts);
                proc->deleteLater();
                const bool unitLoaded = (exitCode == 0 && lines.size() >= 2 && lines[0].trimmed() == QStringLiteral("loaded"));
                const QString activeState = (lines.size() >= 2) ? lines[1].trimmed() : QString();
                const bool newActive = unitLoaded
                                       && activeState != QStringLiteral("active")
                                       && activeState != QStringLiteral("activating");
                const bool wasActive = m_gamerModeActive;
                if (m_gamerModeActive != newActive) {
                    m_gamerModeActive = newActive;
                    emit gamerModeActiveChanged();
                    emit surfaceStateChanged();
                    if (!wasActive && newActive && m_autoOpenOnGamerMode && !isVisible()) {
                        showDashboard();
                    } else if (wasActive && !newActive) {
                        hideOverlay();
                    } else {
                        applyWindowState();
                    }
                }
            });
    proc->start(QStringLiteral("systemctl"),
                {QStringLiteral("--user"), QStringLiteral("show"),
                 QStringLiteral("-p"), QStringLiteral("LoadState,ActiveState"),
                 QStringLiteral("--value"), QStringLiteral("plasma-plasmashell.service")});
}

void OverlayController::openSteamBigPicture()
{
    hideOverlay();
    if (!KWinDeckPaths::launchSteamUri(QStringLiteral("steam://open/bigpicture"), m_steamPath)) {
        showToast(tr("Steam not found on this system."));
    }
}

void OverlayController::showToast(const QString &message, int durationMs)
{
    m_toastMessage = message;
    m_toastVisible = true;
    emit toastChanged();
    m_toastTimer.start(durationMs);
}

void OverlayController::powerAction(const QString &action)
{
    if (action == QStringLiteral("suspend")) {
        hideOverlay();
        QProcess::startDetached(QStringLiteral("systemctl"), {QStringLiteral("suspend")});
    } else if (action == QStringLiteral("reboot")) {
        QProcess::startDetached(QStringLiteral("systemctl"), {QStringLiteral("reboot")});
    } else if (action == QStringLiteral("poweroff")) {
        QProcess::startDetached(QStringLiteral("systemctl"), {QStringLiteral("poweroff")});
    }
}

void OverlayController::updateClock()
{
    const QString text = QDateTime::currentDateTime().toString(QStringLiteral("HH:mm"));
    if (m_clockText != text) {
        m_clockText = text;
        emit clockTextChanged();
    }
}

QString OverlayController::configPath() const
{
    return KWinDeckPaths::configDir() + QStringLiteral("/config.json");
}

void OverlayController::loadConfig()
{
    QFile file(configPath());
    if (!file.open(QIODevice::ReadOnly)) {
        return;
    }
    const auto obj = QJsonDocument::fromJson(file.readAll()).object();
    m_autoOpenOnGamerMode = obj.value(QStringLiteral("autoOpenOnGamerMode")).toBool(true);
    m_sfxEnabled = obj.value(QStringLiteral("sfxEnabled")).toBool(true);
    m_steamGridDbApiKey = obj.value(QStringLiteral("steamGridDbApiKey")).toString();
    m_steamApiKey = obj.value(QStringLiteral("steamApiKey")).toString();
    m_geminiApiKey = obj.value(QStringLiteral("geminiApiKey")).toString();
    m_geminiModel = obj.value(QStringLiteral("geminiModel")).toString(QStringLiteral("gemini-2.5-flash"));
    m_steamPath = obj.value(QStringLiteral("steamPath")).toString();
    m_steamLanguage = obj.value(QStringLiteral("steamLanguage")).toString();
}

void OverlayController::saveConfig()
{
    QJsonObject obj;
    obj.insert(QStringLiteral("autoOpenOnGamerMode"), m_autoOpenOnGamerMode);
    obj.insert(QStringLiteral("sfxEnabled"), m_sfxEnabled);
    obj.insert(QStringLiteral("steamGridDbApiKey"), m_steamGridDbApiKey);
    obj.insert(QStringLiteral("steamApiKey"), m_steamApiKey);
    obj.insert(QStringLiteral("geminiApiKey"), m_geminiApiKey);
    obj.insert(QStringLiteral("geminiModel"), m_geminiModel);
    obj.insert(QStringLiteral("steamPath"), m_steamPath);
    obj.insert(QStringLiteral("steamLanguage"), m_steamLanguage);

    QFile file(configPath());
    if (file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        file.write(QJsonDocument(obj).toJson(QJsonDocument::Indented));
        file.close();
        file.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner);
    }
}

void OverlayController::setAutoOpenOnGamerMode(bool enabled)
{
    if (m_autoOpenOnGamerMode == enabled) {
        return;
    }
    m_autoOpenOnGamerMode = enabled;
    saveConfig();
    emit configChanged();
}

void OverlayController::setSfxEnabled(bool enabled)
{
    if (m_sfxEnabled == enabled) {
        return;
    }
    m_sfxEnabled = enabled;
    saveConfig();
    emit configChanged();
}

void OverlayController::setSteamGridDbApiKey(const QString &key)
{
    if (m_steamGridDbApiKey == key) {
        return;
    }
    m_steamGridDbApiKey = key;
    saveConfig();
    emit configChanged();
}

void OverlayController::setSteamApiKey(const QString &key)
{
    if (m_steamApiKey == key) {
        return;
    }
    m_steamApiKey = key;
    saveConfig();
    emit configChanged();
}

void OverlayController::setGeminiApiKey(const QString &key)
{
    if (m_geminiApiKey == key) {
        return;
    }
    m_geminiApiKey = key;
    saveConfig();
    emit configChanged();
}

void OverlayController::setGeminiModel(const QString &model)
{
    const QString clean = model.trimmed().isEmpty() ? QStringLiteral("gemini-2.5-flash") : model.trimmed();
    if (m_geminiModel == clean) {
        return;
    }
    m_geminiModel = clean;
    saveConfig();
    emit configChanged();
}

void OverlayController::setSteamPath(const QString &path)
{
    const QString clean = path.trimmed();
    if (m_steamPath == clean) {
        return;
    }
    m_steamPath = clean;
    saveConfig();
    emit configChanged();
}

void OverlayController::setSteamLanguage(const QString &lang)
{
    const QString clean = lang.trimmed();
    if (m_steamLanguage == clean) {
        return;
    }
    m_steamLanguage = clean;
    saveConfig();
    emit configChanged();
}
