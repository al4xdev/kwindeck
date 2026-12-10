#pragma once

#include <QObject>
#include <QString>
#include <QVariantList>

class DisplayManager : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList outputs READ outputs NOTIFY displaysChanged)
    Q_PROPERTY(QVariantList profiles READ profiles NOTIFY profilesChanged)

public:
    explicit DisplayManager(QObject *parent = nullptr);

    QVariantList outputs() const { return m_outputs; }
    QVariantList profiles() const { return m_profiles; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void setEnabled(const QString &outputName, bool enabled);
    Q_INVOKABLE void setPrimary(const QString &outputName);
    Q_INVOKABLE void setMode(const QString &outputName, const QString &modeId);
    Q_INVOKABLE void setScale(const QString &outputName, double scale);
    Q_INVOKABLE void setHdr(const QString &outputName, bool enabled);
    Q_INVOKABLE void setWcg(const QString &outputName, bool enabled);
    Q_INVOKABLE void setVrrPolicy(const QString &outputName, const QString &policy);
    Q_INVOKABLE void setRgbRange(const QString &outputName, const QString &range);
    Q_INVOKABLE void activateOnlyOutput(const QString &outputName);
    Q_INVOKABLE void enableAllOutputs();
    Q_INVOKABLE void saveCurrentAsProfile(const QString &profileName);
    Q_INVOKABLE void applyProfile(const QString &profileName);
    Q_INVOKABLE void deleteProfile(const QString &profileName);

signals:
    void displaysChanged();
    void profilesChanged();
    void statusMessage(const QString &msg);

private:
    void runDoctor(const QStringList &args);
    QString profilesPath() const;
    void loadProfiles();
    void saveProfiles();

    QVariantList m_outputs;
    QVariantList m_profiles;
};
