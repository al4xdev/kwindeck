#pragma once

#include <QObject>
#include <QString>
#include <QVariantList>

class AudioManager : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList sinks READ sinks NOTIFY audioChanged)
    Q_PROPERTY(QVariantList sources READ sources NOTIFY audioChanged)
    Q_PROPERTY(QVariantList appStreams READ appStreams NOTIFY audioChanged)
    Q_PROPERTY(QString defaultSinkName READ defaultSinkName NOTIFY audioChanged)
    Q_PROPERTY(QString defaultSinkDesc READ defaultSinkDesc NOTIFY audioChanged)
    Q_PROPERTY(int masterVolume READ masterVolume NOTIFY audioChanged)
    Q_PROPERTY(bool masterMuted READ masterMuted NOTIFY audioChanged)
    Q_PROPERTY(QString defaultSourceName READ defaultSourceName NOTIFY audioChanged)
    Q_PROPERTY(QString defaultSourceDesc READ defaultSourceDesc NOTIFY audioChanged)
    Q_PROPERTY(int micVolume READ micVolume NOTIFY audioChanged)
    Q_PROPERTY(bool micMuted READ micMuted NOTIFY audioChanged)

public:
    explicit AudioManager(QObject *parent = nullptr);

    QVariantList sinks() const { return m_sinks; }
    QVariantList sources() const { return m_sources; }
    QVariantList appStreams() const { return m_appStreams; }
    QString defaultSinkName() const { return m_defaultSinkName; }
    QString defaultSinkDesc() const { return m_defaultSinkDesc; }
    int masterVolume() const { return m_masterVolume; }
    bool masterMuted() const { return m_masterMuted; }
    QString defaultSourceName() const { return m_defaultSourceName; }
    QString defaultSourceDesc() const { return m_defaultSourceDesc; }
    int micVolume() const { return m_micVolume; }
    bool micMuted() const { return m_micMuted; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void setDefaultSink(const QString &sinkName);
    Q_INVOKABLE void cycleSink(int delta);
    Q_INVOKABLE void setMasterVolume(int percent);
    Q_INVOKABLE void toggleMasterMute();
    Q_INVOKABLE void setDefaultSource(const QString &sourceName);
    Q_INVOKABLE void cycleSource(int delta);
    Q_INVOKABLE void setMicVolume(int percent);
    Q_INVOKABLE void toggleMicMute();
    Q_INVOKABLE void setAppVolume(int index, int percent);
    Q_INVOKABLE void toggleAppMute(int index);

signals:
    void audioChanged();

private:
    QString runSync(const QString &program, const QStringList &args) const;
    int parseVolumePercent(const QJsonObject &volObj) const;

    QVariantList m_sinks;
    QVariantList m_sources;
    QVariantList m_appStreams;
    QString m_defaultSinkName;
    QString m_defaultSinkDesc;
    int m_masterVolume = 0;
    bool m_masterMuted = false;
    QString m_defaultSourceName;
    QString m_defaultSourceDesc;
    int m_micVolume = 0;
    bool m_micMuted = false;
};
