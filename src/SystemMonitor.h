#pragma once

#include <QObject>
#include <QString>

class SystemMonitor : public QObject {
    Q_OBJECT
    Q_PROPERTY(int gpuUtil READ gpuUtil NOTIFY telemetryChanged)
    Q_PROPERTY(int gpuTemp READ gpuTemp NOTIFY telemetryChanged)
    Q_PROPERTY(int vramUsedMb READ vramUsedMb NOTIFY telemetryChanged)
    Q_PROPERTY(int vramTotalMb READ vramTotalMb NOTIFY telemetryChanged)
    Q_PROPERTY(QString gpuName READ gpuName NOTIFY telemetryChanged)
    Q_PROPERTY(int cpuUtil READ cpuUtil NOTIFY telemetryChanged)
    Q_PROPERTY(QString powerProfile READ powerProfile NOTIFY telemetryChanged)

public:
    explicit SystemMonitor(QObject *parent = nullptr);

    int gpuUtil() const { return m_gpuUtil; }
    int gpuTemp() const { return m_gpuTemp; }
    int vramUsedMb() const { return m_vramUsedMb; }
    int vramTotalMb() const { return m_vramTotalMb; }
    QString gpuName() const { return m_gpuName; }
    int cpuUtil() const { return m_cpuUtil; }
    QString powerProfile() const { return m_powerProfile; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void cyclePowerProfile();
    Q_INVOKABLE void takeScreenshot();

signals:
    void telemetryChanged();

private:
    void updateCpu();
    void updateGpu();
    void updatePowerProfile();

    int m_gpuUtil = 0;
    int m_gpuTemp = 0;
    int m_vramUsedMb = 0;
    int m_vramTotalMb = 0;
    QString m_gpuName = QStringLiteral("GPU");
    int m_cpuUtil = 0;
    QString m_powerProfile = QStringLiteral("balanced");
    quint64 m_prevIdle = 0;
    quint64 m_prevTotal = 0;
};
