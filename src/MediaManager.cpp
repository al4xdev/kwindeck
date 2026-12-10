#include "MediaManager.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusInterface>
#include <QDBusMessage>
#include <QDBusReply>
#include <QDBusVariant>
#include <QVariantMap>

MediaManager::MediaManager(QObject *parent)
    : QObject(parent)
{
    refresh();
}

void MediaManager::refresh()
{
    auto bus = QDBusConnection::sessionBus();
    if (!bus.isConnected() || !bus.interface()) {
        return;
    }
    auto reply = bus.interface()->registeredServiceNames();
    QStringList players;
    if (reply.isValid()) {
        for (const QString &svc : reply.value()) {
            if (svc.startsWith(QStringLiteral("org.mpris.MediaPlayer2."))) {
                players.append(svc);
            }
        }
    }
    players.sort();
    m_services = players;

    if (m_services.isEmpty()) {
        m_currentIndex = 0;
        m_playerName.clear();
        m_title.clear();
        m_artist.clear();
        m_album.clear();
        m_artUrl.clear();
        m_playing = false;
        emit mediaChanged();
        return;
    }

    if (m_currentIndex >= m_services.size()) {
        m_currentIndex = 0;
    }

    const QString service = m_services[m_currentIndex];
    QDBusInterface rootIface(service, QStringLiteral("/org/mpris/MediaPlayer2"),
                             QStringLiteral("org.mpris.MediaPlayer2"), bus);
    m_playerName = rootIface.property("Identity").toString();
    if (m_playerName.isEmpty()) {
        m_playerName = service.mid(QStringLiteral("org.mpris.MediaPlayer2.").size());
    }

    QDBusInterface playerIface(service, QStringLiteral("/org/mpris/MediaPlayer2"),
                               QStringLiteral("org.mpris.MediaPlayer2.Player"), bus);
    const QString status = playerIface.property("PlaybackStatus").toString();
    m_playing = (status == QStringLiteral("Playing"));

    QVariantMap meta;
    QDBusMessage msg = QDBusMessage::createMethodCall(
        service, QStringLiteral("/org/mpris/MediaPlayer2"),
        QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Get"));
    msg << QStringLiteral("org.mpris.MediaPlayer2.Player") << QStringLiteral("Metadata");
    QDBusMessage resp = bus.call(msg);
    if (resp.type() == QDBusMessage::ReplyMessage && !resp.arguments().isEmpty()) {
        const QVariant v = resp.arguments().first().value<QDBusVariant>().variant();
        if (v.canConvert<QDBusArgument>()) {
            v.value<QDBusArgument>() >> meta;
        } else {
            meta = v.toMap();
        }
    }
    m_title = meta.value(QStringLiteral("xesam:title")).toString();
    const QStringList artists = meta.value(QStringLiteral("xesam:artist")).toStringList();
    m_artist = artists.join(QStringLiteral(", "));
    m_album = meta.value(QStringLiteral("xesam:album")).toString();
    m_artUrl = meta.value(QStringLiteral("mpris:artUrl")).toString();

    emit mediaChanged();
}

void MediaManager::cyclePlayer(int delta)
{
    if (m_services.size() < 2) {
        return;
    }
    m_currentIndex = (m_currentIndex + delta + m_services.size()) % m_services.size();
    refresh();
}

void MediaManager::callPlayerMethod(const QString &method)
{
    if (m_services.isEmpty()) {
        return;
    }
    QDBusInterface iface(m_services[m_currentIndex], QStringLiteral("/org/mpris/MediaPlayer2"),
                         QStringLiteral("org.mpris.MediaPlayer2.Player"), QDBusConnection::sessionBus());
    iface.asyncCall(method);
}

void MediaManager::playPause()
{
    callPlayerMethod(QStringLiteral("PlayPause"));
    m_playing = !m_playing;
    emit mediaChanged();
}

void MediaManager::next()
{
    callPlayerMethod(QStringLiteral("Next"));
}

void MediaManager::previous()
{
    callPlayerMethod(QStringLiteral("Previous"));
}
