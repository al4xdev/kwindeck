#pragma once

#include <QHash>
#include <QObject>
#include <QSoundEffect>
#include <QString>

class SoundManager : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool enabled READ enabled WRITE setEnabled NOTIFY enabledChanged)

public:
    explicit SoundManager(QObject *parent = nullptr);

    bool enabled() const { return m_enabled; }
    void setEnabled(bool enabled);

    Q_INVOKABLE void play(const QString &name);

signals:
    void enabledChanged();

private:
    void loadEffect(const QString &name, const QString &filePath, qreal volume);

    bool m_enabled = true;
    QHash<QString, QSoundEffect *> m_effects;
};
