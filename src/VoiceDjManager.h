#pragma once

#include <QObject>
#include <QProcess>
#include <QString>

class VoiceDjManager : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString state READ state NOTIFY stateChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY stateChanged)
    Q_PROPERTY(QString lastResult READ lastResult NOTIFY stateChanged)

public:
    explicit VoiceDjManager(QObject *parent = nullptr);
    ~VoiceDjManager() override;

    QString state() const { return m_state; }
    QString statusText() const { return m_statusText; }
    QString lastResult() const { return m_lastResult; }

    void setGeminiModel(const QString &model) { m_geminiModel = model.trimmed(); }

    Q_INVOKABLE void toggleRecording(const QString &geminiApiKey);
    Q_INVOKABLE void startRecording();
    Q_INVOKABLE void stopAndDispatch(const QString &geminiApiKey);
    Q_INVOKABLE void cancelRecording();
    Q_INVOKABLE void quickPlayText(const QString &prompt, const QString &geminiApiKey);

signals:
    void stateChanged();
    void toastReady(const QString &message);

private:
    void runAgent(const QStringList &agentArgs, const QString &geminiApiKey);

    QString m_state = QStringLiteral("idle");
    QString m_statusText;
    QString m_lastResult;
    QString m_geminiModel = QStringLiteral("gemini-2.5-flash");
    QString m_audioPath;
    QProcess *m_recordProc = nullptr;
    QProcess *m_agentProc = nullptr;
};
