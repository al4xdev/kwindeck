#include "AudioManager.h"

#include <QHash>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QList>
#include <QProcess>
#include <QVariantMap>

AudioManager::AudioManager(QObject *parent)
    : QObject(parent)
{
    refresh();
}

QString AudioManager::runSync(const QString &program, const QStringList &args) const
{
    QProcess proc;
    proc.start(program, args);
    proc.waitForFinished(2000);
    return QString::fromUtf8(proc.readAllStandardOutput()).trimmed();
}

int AudioManager::parseVolumePercent(const QJsonObject &volObj) const
{
    if (volObj.isEmpty()) {
        return 0;
    }
    int sum = 0;
    int count = 0;
    for (auto it = volObj.constBegin(); it != volObj.constEnd(); ++it) {
        const QString pct = it.value().toObject().value(QStringLiteral("value_percent")).toString();
        QString digits = pct;
        digits.remove(QLatin1Char('%'));
        bool ok = false;
        int val = digits.toInt(&ok);
        if (ok) {
            sum += val;
            ++count;
        }
    }
    return count > 0 ? qBound(0, sum / count, 150) : 0;
}

void AudioManager::refresh()
{
    m_defaultSinkName = runSync(QStringLiteral("pactl"), {QStringLiteral("get-default-sink")});
    m_defaultSourceName = runSync(QStringLiteral("pactl"), {QStringLiteral("get-default-source")});

    m_sinks.clear();
    m_defaultSinkDesc.clear();
    const auto sinksArr = QJsonDocument::fromJson(
        runSync(QStringLiteral("pactl"), {QStringLiteral("-f"), QStringLiteral("json"), QStringLiteral("list"), QStringLiteral("sinks")}).toUtf8()).array();
    for (const auto &v : sinksArr) {
        const auto obj = v.toObject();
        const QString name = obj.value(QStringLiteral("name")).toString();
        const QString desc = obj.value(QStringLiteral("description")).toString();
        const bool mute = obj.value(QStringLiteral("mute")).toBool();
        const int vol = parseVolumePercent(obj.value(QStringLiteral("volume")).toObject());
        QVariantMap item;
        item.insert(QStringLiteral("name"), name);
        item.insert(QStringLiteral("description"), desc);
        item.insert(QStringLiteral("mute"), mute);
        item.insert(QStringLiteral("volume"), vol);
        m_sinks.append(item);
        if (name == m_defaultSinkName) {
            m_defaultSinkDesc = desc;
            m_masterVolume = vol;
            m_masterMuted = mute;
        }
    }

    m_sources.clear();
    m_defaultSourceDesc.clear();
    const auto sourcesArr = QJsonDocument::fromJson(
        runSync(QStringLiteral("pactl"), {QStringLiteral("-f"), QStringLiteral("json"), QStringLiteral("list"), QStringLiteral("sources")}).toUtf8()).array();
    for (const auto &v : sourcesArr) {
        const auto obj = v.toObject();
        const QString name = obj.value(QStringLiteral("name")).toString();
        if (name.endsWith(QStringLiteral(".monitor"))) {
            continue;
        }
        const QString desc = obj.value(QStringLiteral("description")).toString();
        const bool mute = obj.value(QStringLiteral("mute")).toBool();
        const int vol = parseVolumePercent(obj.value(QStringLiteral("volume")).toObject());
        QVariantMap item;
        item.insert(QStringLiteral("name"), name);
        item.insert(QStringLiteral("description"), desc);
        item.insert(QStringLiteral("mute"), mute);
        item.insert(QStringLiteral("volume"), vol);
        m_sources.append(item);
        if (name == m_defaultSourceName) {
            m_defaultSourceDesc = desc;
            m_micVolume = vol;
            m_micMuted = mute;
        }
    }

    m_appStreams.clear();
    const auto inputsArr = QJsonDocument::fromJson(
        runSync(QStringLiteral("pactl"), {QStringLiteral("-f"), QStringLiteral("json"), QStringLiteral("list"), QStringLiteral("sink-inputs")}).toUtf8()).array();

    struct AppGroup {
        int primaryIndex = -1;
        QVariantList indices;
        QString appName;
        QString mediaName;
        int volumeSum = 0;
        int count = 0;
        bool allMuted = true;
    };
    QList<AppGroup> groups;
    QHash<QString, int> groupIndexByKey;

    for (const auto &v : inputsArr) {
        const auto obj = v.toObject();
        const auto props = obj.value(QStringLiteral("properties")).toObject();
        QString appName = props.value(QStringLiteral("application.name")).toString().trimmed();
        const QString mediaName = props.value(QStringLiteral("media.name")).toString().trimmed();
        const QString nodeName = props.value(QStringLiteral("node.name")).toString().trimmed();
        const QString pidStr = props.value(QStringLiteral("application.process.id")).toString().trimmed();

        if (appName.isEmpty() && mediaName == QStringLiteral("device-removed")) {
            continue;
        }
        if (appName == QStringLiteral("kwindeck") || mediaName == QStringLiteral("kwindeck") || nodeName == QStringLiteral("kwindeck")) {
            continue;
        }
        bool isFallbackName = false;
        if (appName.isEmpty()) {
            if (mediaName.isEmpty()) {
                appName = tr("Application");
                isFallbackName = true;
            } else {
                appName = mediaName;
            }
        }

        const int idx = obj.value(QStringLiteral("index")).toInt();
        const bool mute = obj.value(QStringLiteral("mute")).toBool();
        const int vol = parseVolumePercent(obj.value(QStringLiteral("volume")).toObject());

        QString key = appName.toLower();
        if (isFallbackName && !pidStr.isEmpty()) {
            key += QLatin1Char(':') + pidStr;
        }

        auto it = groupIndexByKey.constFind(key);
        if (it == groupIndexByKey.constEnd()) {
            AppGroup g;
            g.primaryIndex = idx;
            g.indices.append(idx);
            g.appName = appName;
            g.mediaName = mediaName;
            g.volumeSum = vol;
            g.count = 1;
            g.allMuted = mute;
            groupIndexByKey.insert(key, groups.size());
            groups.append(g);
        } else {
            AppGroup &g = groups[it.value()];
            g.indices.append(idx);
            g.volumeSum += vol;
            g.count += 1;
            g.allMuted = g.allMuted && mute;
        }
    }

    for (const auto &g : groups) {
        QVariantMap item;
        item.insert(QStringLiteral("index"), g.primaryIndex);
        item.insert(QStringLiteral("indices"), g.indices);
        item.insert(QStringLiteral("streamCount"), g.count);
        item.insert(QStringLiteral("appName"), g.appName);
        item.insert(QStringLiteral("mediaName"), g.mediaName);
        item.insert(QStringLiteral("mute"), g.allMuted);
        item.insert(QStringLiteral("volume"), g.count > 0 ? (g.volumeSum / g.count) : 0);
        m_appStreams.append(item);
    }

    emit audioChanged();
}

void AudioManager::setDefaultSink(const QString &sinkName)
{
    runSync(QStringLiteral("pactl"), {QStringLiteral("set-default-sink"), sinkName});
    for (const auto &v : m_appStreams) {
        const auto map = v.toMap();
        const auto indices = map.value(QStringLiteral("indices")).toList();
        if (indices.isEmpty()) {
            const int idx = map.value(QStringLiteral("index")).toInt();
            runSync(QStringLiteral("pactl"), {QStringLiteral("move-sink-input"), QString::number(idx), sinkName});
        } else {
            for (const auto &iv : indices) {
                runSync(QStringLiteral("pactl"), {QStringLiteral("move-sink-input"), QString::number(iv.toInt()), sinkName});
            }
        }
    }
    refresh();
}

void AudioManager::cycleSink(int delta)
{
    if (m_sinks.size() < 2) {
        return;
    }
    int cur = 0;
    for (int i = 0; i < m_sinks.size(); ++i) {
        if (m_sinks[i].toMap().value(QStringLiteral("name")).toString() == m_defaultSinkName) {
            cur = i;
            break;
        }
    }
    const int next = (cur + delta + m_sinks.size()) % m_sinks.size();
    setDefaultSink(m_sinks[next].toMap().value(QStringLiteral("name")).toString());
}

void AudioManager::setMasterVolume(int percent)
{
    const int clamped = qBound(0, percent, 150);
    runSync(QStringLiteral("pactl"), {QStringLiteral("set-sink-volume"), QStringLiteral("@DEFAULT_SINK@"), QString::number(clamped) + QLatin1Char('%')});
    m_masterVolume = clamped;
    emit audioChanged();
}

void AudioManager::toggleMasterMute()
{
    runSync(QStringLiteral("pactl"), {QStringLiteral("set-sink-mute"), QStringLiteral("@DEFAULT_SINK@"), QStringLiteral("toggle")});
    refresh();
}

void AudioManager::setDefaultSource(const QString &sourceName)
{
    runSync(QStringLiteral("pactl"), {QStringLiteral("set-default-source"), sourceName});
    refresh();
}

void AudioManager::cycleSource(int delta)
{
    if (m_sources.size() < 2) {
        return;
    }
    int cur = 0;
    for (int i = 0; i < m_sources.size(); ++i) {
        if (m_sources[i].toMap().value(QStringLiteral("name")).toString() == m_defaultSourceName) {
            cur = i;
            break;
        }
    }
    const int next = (cur + delta + m_sources.size()) % m_sources.size();
    setDefaultSource(m_sources[next].toMap().value(QStringLiteral("name")).toString());
}

void AudioManager::setMicVolume(int percent)
{
    const int clamped = qBound(0, percent, 150);
    runSync(QStringLiteral("pactl"), {QStringLiteral("set-source-volume"), QStringLiteral("@DEFAULT_SOURCE@"), QString::number(clamped) + QLatin1Char('%')});
    m_micVolume = clamped;
    emit audioChanged();
}

void AudioManager::toggleMicMute()
{
    runSync(QStringLiteral("pactl"), {QStringLiteral("set-source-mute"), QStringLiteral("@DEFAULT_SOURCE@"), QStringLiteral("toggle")});
    refresh();
}

void AudioManager::setAppVolume(int index, int percent)
{
    const int clamped = qBound(0, percent, 150);
    QVariantList targetIndices;
    for (auto &v : m_appStreams) {
        auto map = v.toMap();
        if (map.value(QStringLiteral("index")).toInt() == index) {
            targetIndices = map.value(QStringLiteral("indices")).toList();
            map.insert(QStringLiteral("volume"), clamped);
            v = map;
            break;
        }
    }
    if (targetIndices.isEmpty()) {
        targetIndices.append(index);
    }
    const QString volArg = QString::number(clamped) + QLatin1Char('%');
    for (const auto &iv : targetIndices) {
        runSync(QStringLiteral("pactl"), {QStringLiteral("set-sink-input-volume"), QString::number(iv.toInt()), volArg});
    }
    emit audioChanged();
}

void AudioManager::toggleAppMute(int index)
{
    QVariantList targetIndices;
    bool currentlyMuted = false;
    bool found = false;
    for (const auto &v : m_appStreams) {
        const auto map = v.toMap();
        if (map.value(QStringLiteral("index")).toInt() == index) {
            targetIndices = map.value(QStringLiteral("indices")).toList();
            currentlyMuted = map.value(QStringLiteral("mute")).toBool();
            found = true;
            break;
        }
    }
    if (!found || targetIndices.isEmpty()) {
        runSync(QStringLiteral("pactl"), {QStringLiteral("set-sink-input-mute"), QString::number(index), QStringLiteral("toggle")});
    } else {
        const QString muteArg = currentlyMuted ? QStringLiteral("0") : QStringLiteral("1");
        for (const auto &iv : targetIndices) {
            runSync(QStringLiteral("pactl"), {QStringLiteral("set-sink-input-mute"), QString::number(iv.toInt()), muteArg});
        }
    }
    refresh();
}
