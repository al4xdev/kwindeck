#pragma once

#include <QHash>
#include <QNetworkAccessManager>
#include <QObject>
#include <QString>
#include <QVariantList>

class SteamAchievementsManager : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool hasActiveGame READ hasActiveGame NOTIFY achievementsChanged)
    Q_PROPERTY(QString appId READ appId NOTIFY achievementsChanged)
    Q_PROPERTY(QString gameName READ gameName NOTIFY achievementsChanged)
    Q_PROPERTY(QString steamId64 READ steamId64 NOTIFY achievementsChanged)
    Q_PROPERTY(bool loading READ loading NOTIFY achievementsChanged)
    Q_PROPERTY(bool hasApiKey READ hasApiKey NOTIFY achievementsChanged)
    Q_PROPERTY(QString statusNote READ statusNote NOTIFY achievementsChanged)
    Q_PROPERTY(int unlockedCount READ unlockedCount NOTIFY achievementsChanged)
    Q_PROPERTY(int totalCount READ totalCount NOTIFY achievementsChanged)
    Q_PROPERTY(QVariantList lockedList READ lockedList NOTIFY achievementsChanged)
    Q_PROPERTY(QVariantList unlockedList READ unlockedList NOTIFY achievementsChanged)

public:
    explicit SteamAchievementsManager(QObject *parent = nullptr);

    bool hasActiveGame() const { return !m_appId.isEmpty(); }
    QString appId() const { return m_appId; }
    QString gameName() const { return m_gameName; }
    QString steamId64() const { return m_steamId64; }
    bool loading() const { return m_loading; }
    bool hasApiKey() const { return !m_apiKey.trimmed().isEmpty(); }
    QString statusNote() const { return m_statusNote; }
    int unlockedCount() const { return m_unlockedList.size(); }
    int totalCount() const { return m_lockedList.size() + m_unlockedList.size(); }
    QVariantList lockedList() const { return m_lockedList; }
    QVariantList unlockedList() const { return m_unlockedList; }

    void setApiKey(const QString &apiKey);
    void setSteamPath(const QString &steamPath);
    void setSteamLanguage(const QString &language);
    void setActiveGame(const QString &appId, const QString &gameName);
    Q_INVOKABLE void refresh();

signals:
    void achievementsChanged();

private:
    struct AchEntry {
        QString apiName;
        QString displayName;
        QString description;
        QString icon;
        QString iconGray;
        double globalPercent = 0.0;
        bool achieved = false;
    };

    QString detectSteamId64() const;
    QString resolvedSteamLanguage() const;
    void fetchGlobalPercentages(quint64 gen);
    void fetchSchema(quint64 gen);
    void fetchPlayerAchievements(quint64 gen);
    void onPendingFinished(quint64 gen);
    void rebuildLists();

    QNetworkAccessManager m_nam;
    QString m_steamId64;
    QString m_steamPathOverride;
    QString m_steamLanguageOverride;
    QString m_apiKey;
    QString m_appId;
    QString m_gameName;
    bool m_loading = false;
    QString m_statusNote;
    int m_pendingRequests = 0;
    quint64 m_requestGen = 0;

    QHash<QString, AchEntry> m_entries;
    QVariantList m_lockedList;
    QVariantList m_unlockedList;
};
