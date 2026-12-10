#include "SteamAchievementsManager.h"
#include "KWinDeckPaths.h"

#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QRegularExpression>
#include <QUrl>
#include <QVariantMap>
#include <algorithm>

SteamAchievementsManager::SteamAchievementsManager(QObject *parent)
    : QObject(parent)
{
    m_steamId64 = detectSteamId64();
}

QString SteamAchievementsManager::detectSteamId64() const
{
    const QString steamRoot = KWinDeckPaths::findSteamRoot(m_steamPathOverride);
    if (steamRoot.isEmpty()) {
        return {};
    }
    QFile f(steamRoot + QStringLiteral("/config/loginusers.vdf"));
    if (!f.open(QIODevice::ReadOnly)) {
        return {};
    }
    const QString text = QString::fromUtf8(f.readAll());
    QRegularExpression idRe(QStringLiteral("\"([0-9]{17})\"\\s*\\{([^}]*)\\}"));
    QString fallback;
    auto it = idRe.globalMatch(text);
    while (it.hasNext()) {
        const auto m = it.next();
        const QString id = m.captured(1);
        const QString body = m.captured(2);
        if (fallback.isEmpty()) {
            fallback = id;
        }
        static const QRegularExpression mostRecentRe(QStringLiteral("\"MostRecent\"\\s+\"1\""));
        if (mostRecentRe.match(body).hasMatch()) {
            return id;
        }
    }
    return fallback;
}

QString SteamAchievementsManager::resolvedSteamLanguage() const
{
    if (!m_steamLanguageOverride.trimmed().isEmpty()) {
        return m_steamLanguageOverride.trimmed();
    }
    const QString loc = QLocale::system().name().toLower();
    if (loc.startsWith(QStringLiteral("pt_br"))) return QStringLiteral("brazilian");
    if (loc.startsWith(QStringLiteral("pt"))) return QStringLiteral("portuguese");
    if (loc.startsWith(QStringLiteral("es"))) return QStringLiteral("spanish");
    if (loc.startsWith(QStringLiteral("fr"))) return QStringLiteral("french");
    if (loc.startsWith(QStringLiteral("de"))) return QStringLiteral("german");
    if (loc.startsWith(QStringLiteral("it"))) return QStringLiteral("italian");
    if (loc.startsWith(QStringLiteral("ja"))) return QStringLiteral("japanese");
    if (loc.startsWith(QStringLiteral("ko"))) return QStringLiteral("koreana");
    if (loc.startsWith(QStringLiteral("ru"))) return QStringLiteral("russian");
    if (loc.startsWith(QStringLiteral("zh_cn"))) return QStringLiteral("schinese");
    if (loc.startsWith(QStringLiteral("zh"))) return QStringLiteral("tchinese");
    return QStringLiteral("english");
}

void SteamAchievementsManager::setSteamPath(const QString &steamPath)
{
    const QString clean = steamPath.trimmed();
    if (m_steamPathOverride == clean) {
        return;
    }
    m_steamPathOverride = clean;
    m_steamId64 = detectSteamId64();
    if (!m_appId.isEmpty()) {
        refresh();
    } else {
        emit achievementsChanged();
    }
}

void SteamAchievementsManager::setSteamLanguage(const QString &language)
{
    const QString clean = language.trimmed();
    if (m_steamLanguageOverride == clean) {
        return;
    }
    m_steamLanguageOverride = clean;
    if (!m_appId.isEmpty()) {
        refresh();
    }
}

void SteamAchievementsManager::setApiKey(const QString &apiKey)
{
    const QString trimmed = apiKey.trimmed();
    if (m_apiKey == trimmed) {
        return;
    }
    m_apiKey = trimmed;
    if (!m_appId.isEmpty()) {
        refresh();
    } else {
        emit achievementsChanged();
    }
}

void SteamAchievementsManager::setActiveGame(const QString &appId, const QString &gameName)
{
    if (m_appId == appId && m_gameName == gameName) {
        return;
    }
    m_appId = appId;
    m_gameName = gameName;
    if (m_appId.isEmpty()) {
        m_entries.clear();
        m_lockedList.clear();
        m_unlockedList.clear();
        m_loading = false;
        m_statusNote.clear();
        emit achievementsChanged();
        return;
    }
    refresh();
}

void SteamAchievementsManager::refresh()
{
    if (m_appId.isEmpty()) {
        return;
    }

    m_entries.clear();
    m_loading = true;
    m_statusNote.clear();
    const quint64 gen = ++m_requestGen;
    m_pendingRequests = 1;
    if (!m_apiKey.isEmpty()) {
        m_pendingRequests += 1;
        if (!m_steamId64.isEmpty()) {
            m_pendingRequests += 1;
        }
    } else {
        m_statusNote = tr("Configure your Steam Web API Key in System settings to view unlocked achievements and descriptions.");
    }
    emit achievementsChanged();

    fetchGlobalPercentages(gen);
    if (!m_apiKey.isEmpty()) {
        fetchSchema(gen);
        if (!m_steamId64.isEmpty()) {
            fetchPlayerAchievements(gen);
        }
    }
}

void SteamAchievementsManager::fetchGlobalPercentages(quint64 gen)
{
    const QString targetAppId = m_appId;
    const QUrl url(QStringLiteral("https://api.steampowered.com/ISteamUserStats/GetGlobalAchievementPercentagesForApp/v2/?gameid=%1").arg(targetAppId));
    QNetworkRequest req(url);
    req.setTransferTimeout(10000);
    auto *reply = m_nam.get(req);
    connect(reply, &QNetworkReply::finished, this, [this, reply, targetAppId, gen]() {
        reply->deleteLater();
        if (gen != m_requestGen || m_appId != targetAppId) {
            return;
        }
        if (reply->error() == QNetworkReply::NoError) {
            const auto doc = QJsonDocument::fromJson(reply->readAll());
            const auto arr = doc.object().value(QStringLiteral("achievementpercentages")).toObject().value(QStringLiteral("achievements")).toArray();
            for (const auto &v : arr) {
                const auto obj = v.toObject();
                const QString name = obj.value(QStringLiteral("name")).toString();
                if (name.isEmpty()) continue;
                auto &entry = m_entries[name];
                entry.apiName = name;
                if (entry.displayName.isEmpty()) {
                    entry.displayName = name;
                }
                const auto pVal = obj.value(QStringLiteral("percent"));
                entry.globalPercent = pVal.isString() ? pVal.toString().toDouble() : pVal.toDouble();
            }
        }
        onPendingFinished(gen);
    });
}

void SteamAchievementsManager::fetchSchema(quint64 gen)
{
    const QString targetAppId = m_appId;
    const QUrl url(QStringLiteral("https://api.steampowered.com/ISteamUserStats/GetSchemaForGame/v2/?key=%1&appid=%2&l=%3")
                       .arg(m_apiKey, targetAppId, resolvedSteamLanguage()));
    QNetworkRequest req(url);
    req.setTransferTimeout(10000);
    auto *reply = m_nam.get(req);
    connect(reply, &QNetworkReply::finished, this, [this, reply, targetAppId, gen]() {
        reply->deleteLater();
        if (gen != m_requestGen || m_appId != targetAppId) {
            return;
        }
        if (reply->error() == QNetworkReply::NoError) {
            const auto doc = QJsonDocument::fromJson(reply->readAll());
            const auto arr = doc.object().value(QStringLiteral("game")).toObject()
                                 .value(QStringLiteral("availableGameStats")).toObject()
                                 .value(QStringLiteral("achievements")).toArray();
            for (const auto &v : arr) {
                const auto obj = v.toObject();
                const QString name = obj.value(QStringLiteral("name")).toString();
                if (name.isEmpty()) continue;
                auto &entry = m_entries[name];
                entry.apiName = name;
                entry.displayName = obj.value(QStringLiteral("displayName")).toString(name);
                entry.description = obj.value(QStringLiteral("description")).toString();
                entry.icon = obj.value(QStringLiteral("icon")).toString();
                entry.iconGray = obj.value(QStringLiteral("icongray")).toString();
            }
        }
        onPendingFinished(gen);
    });
}

void SteamAchievementsManager::fetchPlayerAchievements(quint64 gen)
{
    const QString targetAppId = m_appId;
    const QUrl url(QStringLiteral("https://api.steampowered.com/ISteamUserStats/GetPlayerAchievements/v1/?key=%1&steamid=%2&appid=%3&l=%4")
                       .arg(m_apiKey, m_steamId64, targetAppId, resolvedSteamLanguage()));
    QNetworkRequest req(url);
    req.setTransferTimeout(10000);
    auto *reply = m_nam.get(req);
    connect(reply, &QNetworkReply::finished, this, [this, reply, targetAppId, gen]() {
        reply->deleteLater();
        if (gen != m_requestGen || m_appId != targetAppId) {
            return;
        }
        if (reply->error() == QNetworkReply::NoError) {
            const auto doc = QJsonDocument::fromJson(reply->readAll());
            const auto ps = doc.object().value(QStringLiteral("playerstats")).toObject();
            if (ps.value(QStringLiteral("success")).toBool()) {
                const auto arr = ps.value(QStringLiteral("achievements")).toArray();
                for (const auto &v : arr) {
                    const auto obj = v.toObject();
                    const QString name = obj.value(QStringLiteral("apiname")).toString();
                    if (name.isEmpty()) continue;
                    auto &entry = m_entries[name];
                    entry.apiName = name;
                    entry.achieved = (obj.value(QStringLiteral("achieved")).toInt() == 1);
                    if (entry.displayName.isEmpty() || entry.displayName == name) {
                        const QString dn = obj.value(QStringLiteral("name")).toString();
                        if (!dn.isEmpty()) entry.displayName = dn;
                    }
                    if (entry.description.isEmpty()) {
                        entry.description = obj.value(QStringLiteral("description")).toString();
                    }
                }
            } else {
                m_statusNote = tr("Steam profile game details are private (showing global rarity).");
            }
        }
        onPendingFinished(gen);
    });
}

void SteamAchievementsManager::onPendingFinished(quint64 gen)
{
    if (gen != m_requestGen) {
        return;
    }
    --m_pendingRequests;
    if (m_pendingRequests <= 0) {
        m_loading = false;
        rebuildLists();
    }
}

void SteamAchievementsManager::rebuildLists()
{
    QList<AchEntry> locked;
    QList<AchEntry> unlocked;

    for (auto it = m_entries.constBegin(); it != m_entries.constEnd(); ++it) {
        if (it.value().achieved) {
            unlocked.append(it.value());
        } else {
            locked.append(it.value());
        }
    }

    auto byGlobalDesc = [](const AchEntry &a, const AchEntry &b) {
        if (qAbs(a.globalPercent - b.globalPercent) > 0.001) {
            return a.globalPercent > b.globalPercent;
        }
        return a.displayName.compare(b.displayName, Qt::CaseInsensitive) < 0;
    };

    std::sort(locked.begin(), locked.end(), byGlobalDesc);
    std::sort(unlocked.begin(), unlocked.end(), byGlobalDesc);

    auto toVariant = [](const AchEntry &e) {
        QVariantMap m;
        m.insert(QStringLiteral("apiName"), e.apiName);
        m.insert(QStringLiteral("name"), e.displayName.isEmpty() ? e.apiName : e.displayName);
        m.insert(QStringLiteral("description"), e.description);
        m.insert(QStringLiteral("icon"), e.achieved ? e.icon : (e.iconGray.isEmpty() ? e.icon : e.iconGray));
        m.insert(QStringLiteral("percent"), QString::number(e.globalPercent, 'f', 1) + QLatin1Char('%'));
        m.insert(QStringLiteral("percentValue"), e.globalPercent);
        m.insert(QStringLiteral("achieved"), e.achieved);
        return m;
    };

    m_lockedList.clear();
    for (const auto &e : locked) m_lockedList.append(toVariant(e));

    m_unlockedList.clear();
    for (const auto &e : unlocked) m_unlockedList.append(toVariant(e));

    emit achievementsChanged();
}
