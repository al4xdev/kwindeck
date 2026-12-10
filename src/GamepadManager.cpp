#include "GamepadManager.h"

#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusObjectPath>
#include <QDBusReply>
#include <QDir>
#include <QFile>
#include <fcntl.h>
#include <libevdev/libevdev-uinput.h>
#include <libevdev/libevdev.h>
#include <unistd.h>

namespace {
constexpr double kStickDeadzone = 0.55;
constexpr double kStickRelease = 0.30;

double normalizeAxis(int value, int minVal, int maxVal)
{
    const double span = static_cast<double>(maxVal) - static_cast<double>(minVal);
    if (span <= 0.0) {
        return 0.0;
    }
    const double center = (static_cast<double>(minVal) + static_cast<double>(maxVal)) * 0.5;
    return (static_cast<double>(value) - center) / (span * 0.5);
}
}

GamepadManager::GamepadManager(QObject *parent)
    : QObject(parent)
{
    initMouseParkDevice();
    scanDevices();
    updateBattery();

    connect(&m_scanTimer, &QTimer::timeout, this, &GamepadManager::scanDevices);
    m_scanTimer.start(3000);

    connect(&m_batteryTimer, &QTimer::timeout, this, &GamepadManager::updateBattery);
    m_batteryTimer.start(30000);
}

GamepadManager::~GamepadManager()
{
    const auto keys = m_devices.keys();
    for (const auto &path : keys) {
        removeDevice(path);
    }
    if (m_uinput) {
        libevdev_uinput_destroy(m_uinput);
        m_uinput = nullptr;
    }
    if (m_uinputDev) {
        libevdev_free(m_uinputDev);
        m_uinputDev = nullptr;
    }
}

void GamepadManager::initMouseParkDevice()
{
    m_uinputAttempted = true;
    m_uinputDev = libevdev_new();
    if (!m_uinputDev) {
        return;
    }
    libevdev_set_name(m_uinputDev, "kwindeck-mouse-park");
    libevdev_enable_event_type(m_uinputDev, EV_REL);
    libevdev_enable_event_code(m_uinputDev, EV_REL, REL_X, nullptr);
    libevdev_enable_event_code(m_uinputDev, EV_REL, REL_Y, nullptr);
    libevdev_enable_event_type(m_uinputDev, EV_KEY);
    libevdev_enable_event_code(m_uinputDev, EV_KEY, BTN_LEFT, nullptr);

    if (libevdev_uinput_create_from_device(m_uinputDev, LIBEVDEV_UINPUT_OPEN_MANAGED, &m_uinput) != 0) {
        m_uinput = nullptr;
        libevdev_free(m_uinputDev);
        m_uinputDev = nullptr;
    }
}

void GamepadManager::parkMouseBottomLeft()
{
    if (!m_uinput) {
        if (!m_uinputAttempted) {
            initMouseParkDevice();
        }
        if (!m_uinput) {
            return;
        }
    }
    libevdev_uinput_write_event(m_uinput, EV_REL, REL_X, -4000);
    libevdev_uinput_write_event(m_uinput, EV_REL, REL_Y, 4000);
    libevdev_uinput_write_event(m_uinput, EV_SYN, SYN_REPORT, 0);
}

QString GamepadManager::controllerName() const
{
    if (m_devices.isEmpty()) {
        return {};
    }
    return m_devices.first().name;
}

void GamepadManager::setOverlayActive(bool active)
{
    if (m_overlayActive == active) {
        return;
    }
    m_overlayActive = active;
    emit overlayActiveChanged();
}

void GamepadManager::scanDevices()
{
    QDir dir(QStringLiteral("/dev/input"));
    const QStringList entries = dir.entryList({QStringLiteral("event*")}, QDir::System | QDir::Readable);

    bool changed = false;
    for (const QString &entry : entries) {
        const QString path = dir.absoluteFilePath(entry);
        if (m_devices.contains(path)) {
            continue;
        }

        int fd = ::open(path.toLocal8Bit().constData(), O_RDONLY | O_NONBLOCK);
        if (fd < 0) {
            continue;
        }

        libevdev *dev = nullptr;
        if (libevdev_new_from_fd(fd, &dev) != 0) {
            ::close(fd);
            continue;
        }

        const bool isGamepad = libevdev_has_event_code(dev, EV_KEY, BTN_SOUTH)
                               && (libevdev_has_event_code(dev, EV_KEY, BTN_MODE)
                                   || libevdev_has_event_code(dev, EV_KEY, BTN_EAST));
        if (!isGamepad) {
            libevdev_free(dev);
            ::close(fd);
            continue;
        }

        DeviceEntry item;
        item.fd = fd;
        item.dev = dev;
        item.name = QString::fromUtf8(libevdev_get_name(dev));
        if (const input_absinfo *absX = libevdev_get_abs_info(dev, ABS_X); absX && absX->maximum > absX->minimum) {
            item.stickXMin = absX->minimum;
            item.stickXMax = absX->maximum;
        }
        if (const input_absinfo *absY = libevdev_get_abs_info(dev, ABS_Y); absY && absY->maximum > absY->minimum) {
            item.stickYMin = absY->minimum;
            item.stickYMax = absY->maximum;
        }
        item.notifier = new QSocketNotifier(fd, QSocketNotifier::Read, this);
        connect(item.notifier, &QSocketNotifier::activated, this, [this, path]() {
            readDevice(path);
        });

        m_devices.insert(path, item);
        changed = true;
    }

    if (changed) {
        emit statusChanged();
        updateBattery();
    }
}

void GamepadManager::readDevice(const QString &path)
{
    auto it = m_devices.find(path);
    if (it == m_devices.end()) {
        return;
    }

    DeviceEntry &entry = it.value();
    input_event ev{};
    int rc = 0;

    while (true) {
        rc = libevdev_next_event(entry.dev, LIBEVDEV_READ_FLAG_NORMAL, &ev);
        if (rc == -EAGAIN) {
            break;
        }
        if (rc == -ENODEV) {
            removeDevice(path);
            return;
        }
        if (rc != LIBEVDEV_READ_STATUS_SUCCESS && rc != LIBEVDEV_READ_STATUS_SYNC) {
            break;
        }

        if (ev.type == EV_KEY) {
            if (ev.code == BTN_MODE) {
                if (ev.value == 1) {
                    entry.guideHeld = true;
                    entry.guideComboUsed = false;
                } else if (ev.value == 0) {
                    if (entry.guideHeld && !entry.guideComboUsed) {
                        parkMouseBottomLeft();
                        emit guidePressed();
                    }
                    entry.guideHeld = false;
                    entry.guideComboUsed = false;
                }
                continue;
            }

            if (ev.code == BTN_SOUTH && ev.value == 1 && entry.guideHeld) {
                entry.guideComboUsed = true;
                parkMouseBottomLeft();
                emit guideAPressed();
                continue;
            }

            if (!m_overlayActive || ev.value != 1) {
                continue;
            }

            switch (ev.code) {
            case BTN_SOUTH: emit buttonA(); break;
            case BTN_EAST: emit buttonB(); break;
            case BTN_NORTH: emit buttonX(); break;
            case BTN_WEST: emit buttonY(); break;
            case BTN_TL: emit buttonLB(); break;
            case BTN_TR: emit buttonRB(); break;
            case BTN_START: emit buttonStart(); break;
            case BTN_DPAD_UP: emit navUp(); break;
            case BTN_DPAD_DOWN: emit navDown(); break;
            case BTN_DPAD_LEFT: emit navLeft(); break;
            case BTN_DPAD_RIGHT: emit navRight(); break;
            default: break;
            }
        } else if (ev.type == EV_ABS && m_overlayActive) {
            if (ev.code == ABS_HAT0X) {
                if (ev.value == -1 && entry.dpadX != -1) emit navLeft();
                if (ev.value == 1 && entry.dpadX != 1) emit navRight();
                entry.dpadX = ev.value;
            } else if (ev.code == ABS_HAT0Y) {
                if (ev.value == -1 && entry.dpadY != -1) emit navUp();
                if (ev.value == 1 && entry.dpadY != 1) emit navDown();
                entry.dpadY = ev.value;
            } else if (ev.code == ABS_X) {
                const double norm = normalizeAxis(ev.value, entry.stickXMin, entry.stickXMax);
                if (norm < -kStickDeadzone && entry.stickXState != -1) {
                    entry.stickXState = -1;
                    emit navLeft();
                } else if (norm > kStickDeadzone && entry.stickXState != 1) {
                    entry.stickXState = 1;
                    emit navRight();
                } else if (qAbs(norm) < kStickRelease) {
                    entry.stickXState = 0;
                }
            } else if (ev.code == ABS_Y) {
                const double norm = normalizeAxis(ev.value, entry.stickYMin, entry.stickYMax);
                if (norm < -kStickDeadzone && entry.stickYState != -1) {
                    entry.stickYState = -1;
                    emit navUp();
                } else if (norm > kStickDeadzone && entry.stickYState != 1) {
                    entry.stickYState = 1;
                    emit navDown();
                } else if (qAbs(norm) < kStickRelease) {
                    entry.stickYState = 0;
                }
            }
        }
    }
}

void GamepadManager::removeDevice(const QString &path)
{
    auto it = m_devices.find(path);
    if (it == m_devices.end()) {
        return;
    }

    DeviceEntry entry = it.value();
    m_devices.erase(it);

    if (entry.notifier) {
        entry.notifier->setEnabled(false);
        entry.notifier->deleteLater();
    }
    if (entry.dev) {
        libevdev_free(entry.dev);
    }
    if (entry.fd >= 0) {
        ::close(entry.fd);
    }

    emit statusChanged();
    updateBattery();
}

void GamepadManager::updateBattery()
{
    int gamepadLevel = -1;
    int headsetLevel = -1;

    auto bus = QDBusConnection::systemBus();
    QDBusInterface upower(QStringLiteral("org.freedesktop.UPower"),
                          QStringLiteral("/org/freedesktop/UPower"),
                          QStringLiteral("org.freedesktop.UPower"), bus);
    QDBusReply<QList<QDBusObjectPath>> reply = upower.call(QStringLiteral("EnumerateDevices"));
    if (reply.isValid()) {
        for (const auto &objPath : reply.value()) {
            QDBusInterface dev(QStringLiteral("org.freedesktop.UPower"),
                               objPath.path(),
                               QStringLiteral("org.freedesktop.UPower.Device"), bus);
            const uint type = dev.property("Type").toUInt();
            const bool present = dev.property("IsPresent").toBool();
            if (!present) {
                continue;
            }
            const int pct = qRound(dev.property("Percentage").toDouble());
            if (type == 12) {
                gamepadLevel = pct;
            } else if (type == 14 || type == 15) {
                headsetLevel = pct;
            }
        }
    }

    if (m_batteryLevel != gamepadLevel || m_headsetBattery != headsetLevel) {
        m_batteryLevel = gamepadLevel;
        m_headsetBattery = headsetLevel;
        emit batteryChanged();
    }
}
