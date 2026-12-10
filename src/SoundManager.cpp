#include "SoundManager.h"
#include "KWinDeckPaths.h"

#include <QFile>
#include <QUrl>

SoundManager::SoundManager(QObject *parent)
    : QObject(parent)
{
    const QString sfxDir = KWinDeckPaths::findDataSubdir(QStringLiteral("sfx"), QStringLiteral("assets/sfx"));
    if (sfxDir.isEmpty()) {
        return;
    }
    const QString base = sfxDir + QLatin1Char('/');
    loadEffect(QStringLiteral("nav"), base + QStringLiteral("nav.wav"), 0.38);
    loadEffect(QStringLiteral("confirm"), base + QStringLiteral("confirm.wav"), 0.45);
    loadEffect(QStringLiteral("back"), base + QStringLiteral("back.wav"), 0.42);
    loadEffect(QStringLiteral("launch"), base + QStringLiteral("launch.wav"), 0.50);
    loadEffect(QStringLiteral("fly_in"), base + QStringLiteral("fly_in.wav"), 0.45);
    loadEffect(QStringLiteral("fly_out"), base + QStringLiteral("fly_out.wav"), 0.40);
    loadEffect(QStringLiteral("tab"), base + QStringLiteral("tab.wav"), 0.42);
    loadEffect(QStringLiteral("modal"), base + QStringLiteral("modal.wav"), 0.45);
    loadEffect(QStringLiteral("toast"), base + QStringLiteral("toast.wav"), 0.40);
}

void SoundManager::loadEffect(const QString &name, const QString &filePath, qreal volume)
{
    if (!QFile::exists(filePath)) {
        return;
    }
    auto *fx = new QSoundEffect(this);
    fx->setSource(QUrl::fromLocalFile(filePath));
    fx->setVolume(volume);
    m_effects.insert(name, fx);
}

void SoundManager::setEnabled(bool enabled)
{
    if (m_enabled == enabled) {
        return;
    }
    m_enabled = enabled;
    emit enabledChanged();
}

void SoundManager::play(const QString &name)
{
    if (!m_enabled) {
        return;
    }
    auto *fx = m_effects.value(name, nullptr);
    if (fx) {
        fx->play();
    }
}
