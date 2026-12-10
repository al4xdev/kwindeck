#pragma once

#include <QObject>
#include <QString>
#include <QStringList>

class MediaManager : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool hasPlayer READ hasPlayer NOTIFY mediaChanged)
    Q_PROPERTY(QString playerName READ playerName NOTIFY mediaChanged)
    Q_PROPERTY(int playerCount READ playerCount NOTIFY mediaChanged)
    Q_PROPERTY(int playerIndex READ playerIndex NOTIFY mediaChanged)
    Q_PROPERTY(QString title READ title NOTIFY mediaChanged)
    Q_PROPERTY(QString artist READ artist NOTIFY mediaChanged)
    Q_PROPERTY(QString album READ album NOTIFY mediaChanged)
    Q_PROPERTY(QString artUrl READ artUrl NOTIFY mediaChanged)
    Q_PROPERTY(bool playing READ playing NOTIFY mediaChanged)

public:
    explicit MediaManager(QObject *parent = nullptr);

    bool hasPlayer() const { return !m_services.isEmpty(); }
    QString playerName() const { return m_playerName; }
    int playerCount() const { return m_services.size(); }
    int playerIndex() const { return m_currentIndex; }
    QString title() const { return m_title; }
    QString artist() const { return m_artist; }
    QString album() const { return m_album; }
    QString artUrl() const { return m_artUrl; }
    bool playing() const { return m_playing; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void cyclePlayer(int delta);
    Q_INVOKABLE void playPause();
    Q_INVOKABLE void next();
    Q_INVOKABLE void previous();

signals:
    void mediaChanged();

private:
    void callPlayerMethod(const QString &method);

    QStringList m_services;
    int m_currentIndex = 0;
    QString m_playerName;
    QString m_title;
    QString m_artist;
    QString m_album;
    QString m_artUrl;
    bool m_playing = false;
};
