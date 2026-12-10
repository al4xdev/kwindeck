#include "DisplayManager.h"
#include "KWinDeckPaths.h"

#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QStandardPaths>
#include <QVariantMap>

DisplayManager::DisplayManager(QObject *parent)
    : QObject(parent)
{
    loadProfiles();
    refresh();
}

void DisplayManager::refresh()
{
    QProcess proc;
    proc.start(QStringLiteral("kscreen-doctor"), {QStringLiteral("-j")});
    proc.waitForFinished(3000);
    const auto root = QJsonDocument::fromJson(proc.readAllStandardOutput()).object();
    const auto arr = root.value(QStringLiteral("outputs")).toArray();

    m_outputs.clear();
    for (const auto &val : arr) {
        const auto obj = val.toObject();
        QVariantMap out;
        out.insert(QStringLiteral("id"), obj.value(QStringLiteral("id")).toInt());
        out.insert(QStringLiteral("name"), obj.value(QStringLiteral("name")).toString());
        out.insert(QStringLiteral("enabled"), obj.value(QStringLiteral("enabled")).toBool());
        out.insert(QStringLiteral("priority"), obj.value(QStringLiteral("priority")).toInt(0));
        out.insert(QStringLiteral("primary"), obj.value(QStringLiteral("priority")).toInt(0) == 1);
        out.insert(QStringLiteral("scale"), obj.value(QStringLiteral("scale")).toDouble(1.0));
        out.insert(QStringLiteral("hdr"), obj.value(QStringLiteral("hdr")).toBool(false));
        out.insert(QStringLiteral("wcg"), obj.value(QStringLiteral("wcg")).toBool(false));

        const int vrr = obj.value(QStringLiteral("vrrPolicy")).toInt(2);
        QString vrrLabel = QStringLiteral("automatic");
        if (vrr == 0) vrrLabel = QStringLiteral("never");
        else if (vrr == 1) vrrLabel = QStringLiteral("always");
        out.insert(QStringLiteral("vrrPolicy"), vrrLabel);

        const QString curModeId = obj.value(QStringLiteral("currentModeId")).toString();
        out.insert(QStringLiteral("currentModeId"), curModeId);

        QVariantList modes;
        QString curModeLabel;
        const auto modesArr = obj.value(QStringLiteral("modes")).toArray();
        for (const auto &mv : modesArr) {
            const auto mobj = mv.toObject();
            const QString mid = mobj.value(QStringLiteral("id")).toString();
            const auto sz = mobj.value(QStringLiteral("size")).toObject();
            const int w = sz.value(QStringLiteral("width")).toInt();
            const int h = sz.value(QStringLiteral("height")).toInt();
            const double hz = mobj.value(QStringLiteral("refreshRate")).toDouble();
            const QString label = QStringLiteral("%1x%2 @ %3Hz").arg(w).arg(h).arg(qRound(hz));
            QVariantMap m;
            m.insert(QStringLiteral("id"), mid);
            m.insert(QStringLiteral("label"), label);
            m.insert(QStringLiteral("width"), w);
            m.insert(QStringLiteral("height"), h);
            m.insert(QStringLiteral("hz"), qRound(hz));
            modes.append(m);
            if (mid == curModeId) {
                curModeLabel = label;
            }
        }
        out.insert(QStringLiteral("modes"), modes);
        out.insert(QStringLiteral("currentModeLabel"), curModeLabel);
        m_outputs.append(out);
    }

    emit displaysChanged();
}

void DisplayManager::runDoctor(const QStringList &args)
{
    QProcess proc;
    proc.start(QStringLiteral("kscreen-doctor"), args);
    proc.waitForFinished(4000);
    refresh();
}

void DisplayManager::setEnabled(const QString &outputName, bool enabled)
{
    if (!enabled) {
        int enabledCount = 0;
        bool targetEnabled = false;
        for (const auto &v : m_outputs) {
            const auto m = v.toMap();
            if (m.value(QStringLiteral("enabled")).toBool()) {
                ++enabledCount;
                if (m.value(QStringLiteral("name")).toString() == outputName) {
                    targetEnabled = true;
                }
            }
        }
        if (targetEnabled && enabledCount <= 1) {
            emit statusMessage(tr("Cannot disable the only active display."));
            return;
        }
    }
    runDoctor({QStringLiteral("output.%1.%2").arg(outputName, enabled ? QStringLiteral("enable") : QStringLiteral("disable"))});
}

void DisplayManager::setPrimary(const QString &outputName)
{
    runDoctor({QStringLiteral("output.%1.priority.1").arg(outputName)});
}

void DisplayManager::setMode(const QString &outputName, const QString &modeId)
{
    runDoctor({QStringLiteral("output.%1.mode.%2").arg(outputName, modeId)});
}

void DisplayManager::setScale(const QString &outputName, double scale)
{
    const double clamped = qBound(0.5, scale, 3.0);
    runDoctor({QStringLiteral("output.%1.scale.%2").arg(outputName).arg(clamped, 0, 'f', 2)});
}

void DisplayManager::setHdr(const QString &outputName, bool enabled)
{
    runDoctor({QStringLiteral("output.%1.hdr.%2").arg(outputName, enabled ? QStringLiteral("enable") : QStringLiteral("disable"))});
}

void DisplayManager::setWcg(const QString &outputName, bool enabled)
{
    runDoctor({QStringLiteral("output.%1.wcg.%2").arg(outputName, enabled ? QStringLiteral("enable") : QStringLiteral("disable"))});
}

void DisplayManager::setVrrPolicy(const QString &outputName, const QString &policy)
{
    runDoctor({QStringLiteral("output.%1.vrrpolicy.%2").arg(outputName, policy)});
}

void DisplayManager::setRgbRange(const QString &outputName, const QString &range)
{
    runDoctor({QStringLiteral("output.%1.rgbrange.%2").arg(outputName, range)});
}

void DisplayManager::activateOnlyOutput(const QString &outputName)
{
    QStringList args;
    for (const auto &v : m_outputs) {
        const QString name = v.toMap().value(QStringLiteral("name")).toString();
        if (name == outputName) {
            args << QStringLiteral("output.%1.enable").arg(name)
                 << QStringLiteral("output.%1.priority.1").arg(name);
        } else {
            args << QStringLiteral("output.%1.disable").arg(name);
        }
    }
    if (!args.isEmpty()) {
        runDoctor(args);
        emit statusMessage(tr("Active display: %1").arg(outputName));
    }
}

void DisplayManager::enableAllOutputs()
{
    QStringList args;
    for (const auto &v : m_outputs) {
        const QString name = v.toMap().value(QStringLiteral("name")).toString();
        args << QStringLiteral("output.%1.enable").arg(name);
    }
    if (!args.isEmpty()) {
        runDoctor(args);
        emit statusMessage(tr("All displays enabled"));
    }
}

QString DisplayManager::profilesPath() const
{
    return KWinDeckPaths::configDir() + QStringLiteral("/display-profiles.json");
}

void DisplayManager::loadProfiles()
{
    m_profiles.clear();
    QFile file(profilesPath());
    if (!file.open(QIODevice::ReadOnly)) {
        return;
    }
    const auto arr = QJsonDocument::fromJson(file.readAll()).array();
    for (const auto &v : arr) {
        m_profiles.append(v.toObject().toVariantMap());
    }
    emit profilesChanged();
}

void DisplayManager::saveProfiles()
{
    QJsonArray arr;
    for (const auto &v : m_profiles) {
        arr.append(QJsonObject::fromVariantMap(v.toMap()));
    }
    QFile file(profilesPath());
    if (file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        file.write(QJsonDocument(arr).toJson(QJsonDocument::Indented));
    }
}

void DisplayManager::saveCurrentAsProfile(const QString &profileName)
{
    const QString trimmed = profileName.trimmed();
    if (trimmed.isEmpty()) {
        return;
    }
    QStringList args;
    for (const auto &v : m_outputs) {
        const auto m = v.toMap();
        const QString name = m.value(QStringLiteral("name")).toString();
        const bool enabled = m.value(QStringLiteral("enabled")).toBool();
        args << QStringLiteral("output.%1.%2").arg(name, enabled ? QStringLiteral("enable") : QStringLiteral("disable"));
        if (enabled) {
            const QString modeId = m.value(QStringLiteral("currentModeId")).toString();
            if (!modeId.isEmpty()) {
                args << QStringLiteral("output.%1.mode.%2").arg(name, modeId);
            }
            const double sc = m.value(QStringLiteral("scale")).toDouble();
            args << QStringLiteral("output.%1.scale.%2").arg(name).arg(sc > 0.0 ? sc : 1.0, 0, 'f', 2);
            args << QStringLiteral("output.%1.hdr.%2").arg(name, m.value(QStringLiteral("hdr")).toBool() ? QStringLiteral("enable") : QStringLiteral("disable"));
            args << QStringLiteral("output.%1.vrrpolicy.%2").arg(name, m.value(QStringLiteral("vrrPolicy")).toString());
            if (m.value(QStringLiteral("primary")).toBool()) {
                args << QStringLiteral("output.%1.priority.1").arg(name);
            }
        }
    }

    for (int i = 0; i < m_profiles.size(); ++i) {
        if (m_profiles[i].toMap().value(QStringLiteral("name")).toString() == trimmed) {
            m_profiles.removeAt(i);
            break;
        }
    }

    QVariantMap prof;
    prof.insert(QStringLiteral("name"), trimmed);
    prof.insert(QStringLiteral("args"), args);
    m_profiles.append(prof);
    saveProfiles();
    emit profilesChanged();
    emit statusMessage(tr("Profile saved: %1").arg(trimmed));
}

void DisplayManager::applyProfile(const QString &profileName)
{
    for (const auto &v : m_profiles) {
        const auto m = v.toMap();
        if (m.value(QStringLiteral("name")).toString() == profileName) {
            runDoctor(m.value(QStringLiteral("args")).toStringList());
            emit statusMessage(tr("Profile applied: %1").arg(profileName));
            return;
        }
    }
}

void DisplayManager::deleteProfile(const QString &profileName)
{
    for (int i = 0; i < m_profiles.size(); ++i) {
        if (m_profiles[i].toMap().value(QStringLiteral("name")).toString() == profileName) {
            m_profiles.removeAt(i);
            saveProfiles();
            emit profilesChanged();
            return;
        }
    }
}
