#include "SystemMonitor.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QProcess>
#include <QStandardPaths>

SystemMonitor::SystemMonitor(QObject *parent)
    : QObject(parent)
{
    refresh();
}

void SystemMonitor::refresh()
{
    updateCpu();
    updateGpu();
    updatePowerProfile();
    emit telemetryChanged();
}

void SystemMonitor::updateCpu()
{
    QFile file(QStringLiteral("/proc/stat"));
    if (!file.open(QIODevice::ReadOnly)) {
        return;
    }
    const QString line = QString::fromUtf8(file.readLine());
    const QStringList parts = line.split(QLatin1Char(' '), Qt::SkipEmptyParts);
    if (parts.size() < 5) {
        return;
    }
    quint64 total = 0;
    for (int i = 1; i < parts.size(); ++i) {
        total += parts[i].toULongLong();
    }
    const quint64 idle = parts[4].toULongLong() + (parts.size() > 5 ? parts[5].toULongLong() : 0);
    if (m_prevTotal > 0 && total > m_prevTotal) {
        const quint64 dt = total - m_prevTotal;
        const quint64 di = idle - m_prevIdle;
        m_cpuUtil = qBound(0, static_cast<int>((100 * (dt - di)) / dt), 100);
    }
    m_prevTotal = total;
    m_prevIdle = idle;
}

void SystemMonitor::updateGpu()
{
    if (!QStandardPaths::findExecutable(QStringLiteral("nvidia-smi")).isEmpty()) {
        QProcess proc;
        proc.start(QStringLiteral("nvidia-smi"),
                   {QStringLiteral("--query-gpu=name,utilization.gpu,temperature.gpu,memory.used,memory.total"),
                    QStringLiteral("--format=csv,noheader,nounits")});
        if (proc.waitForFinished(1500) && proc.exitCode() == 0) {
            const QString firstLine = QString::fromUtf8(proc.readAllStandardOutput())
                                          .trimmed()
                                          .section(QLatin1Char('\n'), 0, 0);
            const QStringList cols = firstLine.split(QLatin1Char(','));
            if (cols.size() >= 5) {
                m_gpuName = cols[0].trimmed();
                m_gpuUtil = qRound(cols[1].trimmed().toDouble());
                m_gpuTemp = qRound(cols[2].trimmed().toDouble());
                m_vramUsedMb = qRound(cols[3].trimmed().toDouble());
                m_vramTotalMb = qRound(cols[4].trimmed().toDouble());
                return;
            }
        }
    }

    auto readSysfsInt = [](const QString &path, qint64 *out) -> bool {
        QFile f(path);
        if (!f.open(QIODevice::ReadOnly)) {
            return false;
        }
        bool ok = false;
        const qint64 val = QString::fromUtf8(f.readAll()).trimmed().toLongLong(&ok);
        if (ok && out) {
            *out = val;
        }
        return ok;
    };

    QDir drmDir(QStringLiteral("/sys/class/drm"));
    const QStringList cards = drmDir.entryList({QStringLiteral("card[0-9]*")}, QDir::Dirs);
    for (const QString &card : cards) {
        if (card.contains(QLatin1Char('-'))) {
            continue;
        }
        const QString devDir = drmDir.absoluteFilePath(card) + QStringLiteral("/device");
        if (!QFile::exists(devDir + QStringLiteral("/vendor"))) {
            continue;
        }

        qint64 busy = 0;
        const bool hasBusy = readSysfsInt(devDir + QStringLiteral("/gpu_busy_percent"), &busy);
        if (hasBusy) {
            m_gpuUtil = qBound(0, static_cast<int>(busy), 100);
        }

        qint64 vramUsed = 0;
        qint64 vramTotal = 0;
        if (readSysfsInt(devDir + QStringLiteral("/mem_info_vram_used"), &vramUsed)) {
            m_vramUsedMb = static_cast<int>(vramUsed / (1024 * 1024));
        }
        if (readSysfsInt(devDir + QStringLiteral("/mem_info_vram_total"), &vramTotal)) {
            m_vramTotalMb = static_cast<int>(vramTotal / (1024 * 1024));
        }

        QDir hwmonDir(devDir + QStringLiteral("/hwmon"));
        const QStringList hwmons = hwmonDir.entryList({QStringLiteral("hwmon*")}, QDir::Dirs);
        for (const QString &hm : hwmons) {
            qint64 milliC = 0;
            if (readSysfsInt(hwmonDir.absoluteFilePath(hm) + QStringLiteral("/temp1_input"), &milliC)) {
                m_gpuTemp = static_cast<int>(milliC / 1000);
                break;
            }
        }

        if (m_gpuName.isEmpty() || m_gpuName == QStringLiteral("GPU")) {
            QFile prod(devDir + QStringLiteral("/product_name"));
            if (prod.open(QIODevice::ReadOnly)) {
                const QString p = QString::fromUtf8(prod.readAll()).trimmed();
                if (!p.isEmpty()) {
                    m_gpuName = p;
                }
            }
            if (m_gpuName.isEmpty() || m_gpuName == QStringLiteral("GPU")) {
                QFile vendor(devDir + QStringLiteral("/vendor"));
                if (vendor.open(QIODevice::ReadOnly)) {
                    const QString v = QString::fromUtf8(vendor.readAll()).trimmed().toLower();
                    if (v == QStringLiteral("0x1002")) m_gpuName = QStringLiteral("AMD Radeon GPU");
                    else if (v == QStringLiteral("0x8086")) m_gpuName = QStringLiteral("Intel GPU");
                    else if (v == QStringLiteral("0x10de")) m_gpuName = QStringLiteral("NVIDIA GPU");
                }
            }
        }
        if (hasBusy || m_gpuTemp > 0 || m_vramTotalMb > 0) {
            return;
        }
    }
}

void SystemMonitor::updatePowerProfile()
{
    if (QStandardPaths::findExecutable(QStringLiteral("powerprofilesctl")).isEmpty()) {
        return;
    }
    QProcess proc;
    proc.start(QStringLiteral("powerprofilesctl"), {QStringLiteral("get")});
    if (proc.waitForFinished(1000) && proc.exitCode() == 0) {
        const QString out = QString::fromUtf8(proc.readAllStandardOutput()).trimmed();
        if (!out.isEmpty()) {
            m_powerProfile = out;
        }
    }
}

void SystemMonitor::cyclePowerProfile()
{
    if (QStandardPaths::findExecutable(QStringLiteral("powerprofilesctl")).isEmpty()) {
        return;
    }
    static const QStringList kProfiles = {
        QStringLiteral("power-saver"),
        QStringLiteral("balanced"),
        QStringLiteral("performance")
    };
    int idx = kProfiles.indexOf(m_powerProfile);
    const QString next = kProfiles[(idx + 1) % kProfiles.size()];
    if (QProcess::execute(QStringLiteral("powerprofilesctl"), {QStringLiteral("set"), next}) == 0) {
        m_powerProfile = next;
        emit telemetryChanged();
    }
}

void SystemMonitor::takeScreenshot()
{
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::PicturesLocation)
                        + QStringLiteral("/Screenshots");
    QDir().mkpath(dir);
    const QString path = dir + QStringLiteral("/game-%1.png")
                                   .arg(QDateTime::currentDateTime().toString(QStringLiteral("yyyyMMdd-HHmmss")));
    QProcess::startDetached(QStringLiteral("spectacle"), {QStringLiteral("-b"), QStringLiteral("-n"), QStringLiteral("-o"), path});
}
