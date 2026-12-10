#pragma once

#include <QMap>
#include <QObject>
#include <QSocketNotifier>
#include <QString>
#include <QTimer>

struct libevdev;
struct libevdev_uinput;

class GamepadManager : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool connected READ connected NOTIFY statusChanged)
    Q_PROPERTY(QString controllerName READ controllerName NOTIFY statusChanged)
    Q_PROPERTY(int batteryLevel READ batteryLevel NOTIFY batteryChanged)
    Q_PROPERTY(int headsetBattery READ headsetBattery NOTIFY batteryChanged)
    Q_PROPERTY(bool overlayActive READ overlayActive WRITE setOverlayActive NOTIFY overlayActiveChanged)

public:
    explicit GamepadManager(QObject *parent = nullptr);
    ~GamepadManager() override;

    bool connected() const { return !m_devices.isEmpty(); }
    QString controllerName() const;
    int batteryLevel() const { return m_batteryLevel; }
    int headsetBattery() const { return m_headsetBattery; }
    bool overlayActive() const { return m_overlayActive; }
    void setOverlayActive(bool active);

signals:
    void statusChanged();
    void batteryChanged();
    void overlayActiveChanged();

    void guidePressed();
    void guideAPressed();
    void navUp();
    void navDown();
    void navLeft();
    void navRight();
    void buttonA();
    void buttonB();
    void buttonX();
    void buttonY();
    void buttonLB();
    void buttonRB();
    void buttonStart();

private:
    struct DeviceEntry {
        int fd = -1;
        libevdev *dev = nullptr;
        QSocketNotifier *notifier = nullptr;
        QString name;
        bool guideHeld = false;
        bool guideComboUsed = false;
        int stickXState = 0;
        int stickYState = 0;
        int stickXMin = -32768;
        int stickXMax = 32767;
        int stickYMin = -32768;
        int stickYMax = 32767;
        int dpadX = 0;
        int dpadY = 0;
    };

    void scanDevices();
    void readDevice(const QString &path);
    void removeDevice(const QString &path);
    void updateBattery();
    void initMouseParkDevice();
    void parkMouseBottomLeft();

    QMap<QString, DeviceEntry> m_devices;
    QTimer m_scanTimer;
    QTimer m_batteryTimer;
    int m_batteryLevel = -1;
    int m_headsetBattery = -1;
    bool m_overlayActive = false;
    bool m_uinputAttempted = false;
    libevdev *m_uinputDev = nullptr;
    libevdev_uinput *m_uinput = nullptr;
};
