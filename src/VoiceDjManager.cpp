#include "VoiceDjManager.h"
#include "KWinDeckPaths.h"

#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcessEnvironment>

VoiceDjManager::VoiceDjManager(QObject *parent)
    : QObject(parent)
    , m_statusText(tr("Click or press Y to request a song by voice"))
    , m_audioPath(KWinDeckPaths::runtimeDir() + QStringLiteral("/voice-dj.wav"))
{
}

VoiceDjManager::~VoiceDjManager()
{
    cancelRecording();
    if (m_agentProc) {
        m_agentProc->disconnect(this);
        m_agentProc->terminate();
        if (!m_agentProc->waitForFinished(1000)) {
            m_agentProc->kill();
        }
        m_agentProc->deleteLater();
        m_agentProc = nullptr;
    }
    QFile::remove(m_audioPath);
}

void VoiceDjManager::toggleRecording(const QString &geminiApiKey)
{
    if (m_state == QStringLiteral("recording")) {
        stopAndDispatch(geminiApiKey);
    } else if (m_state == QStringLiteral("idle")) {
        startRecording();
    }
}

void VoiceDjManager::startRecording()
{
    if (m_state != QStringLiteral("idle")) {
        return;
    }

    QFile::remove(m_audioPath);
    m_recordProc = new QProcess(this);
    m_recordProc->start(QStringLiteral("pw-record"),
                        {QStringLiteral("--format"), QStringLiteral("s16"),
                         QStringLiteral("--rate"), QStringLiteral("16000"),
                         QStringLiteral("--channels"), QStringLiteral("1"),
                         m_audioPath});

    if (!m_recordProc->waitForStarted(1500)) {
        m_recordProc->deleteLater();
        m_recordProc = nullptr;
        m_statusText = tr("Failed to start microphone (pw-record)");
        emit stateChanged();
        emit toastReady(m_statusText);
        return;
    }

    m_state = QStringLiteral("recording");
    m_statusText = tr("Listening... Click again to send to AI DJ");
    emit stateChanged();
}

void VoiceDjManager::cancelRecording()
{
    if (m_recordProc) {
        m_recordProc->terminate();
        if (!m_recordProc->waitForFinished(1000)) {
            m_recordProc->kill();
            m_recordProc->waitForFinished(500);
        }
        m_recordProc->deleteLater();
        m_recordProc = nullptr;
    }
    QFile::remove(m_audioPath);
    if (m_state == QStringLiteral("recording")) {
        m_state = QStringLiteral("idle");
        m_statusText = tr("Recording cancelled");
        emit stateChanged();
    }
}

void VoiceDjManager::stopAndDispatch(const QString &geminiApiKey)
{
    if (m_state != QStringLiteral("recording")) {
        return;
    }

    if (m_recordProc) {
        m_recordProc->terminate();
        if (!m_recordProc->waitForFinished(1500)) {
            m_recordProc->kill();
            m_recordProc->waitForFinished(500);
        }
        m_recordProc->deleteLater();
        m_recordProc = nullptr;
    }

    if (!QFile::exists(m_audioPath) || QFile(m_audioPath).size() < 1000) {
        QFile::remove(m_audioPath);
        m_state = QStringLiteral("idle");
        m_statusText = tr("Audio too short. Please try again.");
        emit stateChanged();
        return;
    }

    runAgent({QStringLiteral("--audio"), m_audioPath}, geminiApiKey);
}

void VoiceDjManager::quickPlayText(const QString &prompt, const QString &geminiApiKey)
{
    if (m_state != QStringLiteral("idle") || prompt.trimmed().isEmpty()) {
        return;
    }
    runAgent({QStringLiteral("--prompt"), prompt.trimmed()}, geminiApiKey);
}

void VoiceDjManager::runAgent(const QStringList &agentArgs, const QString &geminiApiKey)
{
    m_state = QStringLiteral("processing");
    m_statusText = tr("Gemini + KioskTunes creating your playlist...");
    emit stateChanged();

    if (QStandardPaths::findExecutable(QStringLiteral("uv")).isEmpty()) {
        QFile::remove(m_audioPath);
        m_state = QStringLiteral("idle");
        m_lastResult = tr("Install 'uv' (optional dependency) to use Voice DJ.");
        m_statusText = m_lastResult;
        emit stateChanged();
        emit toastReady(m_lastResult);
        return;
    }

    const QString voiceDjDir = KWinDeckPaths::findDataSubdir(QStringLiteral("voice-dj"), QStringLiteral("voice-dj"));
    if (voiceDjDir.isEmpty()) {
        QFile::remove(m_audioPath);
        m_state = QStringLiteral("idle");
        m_lastResult = tr("voice-dj module not found.");
        m_statusText = m_lastResult;
        emit stateChanged();
        emit toastReady(m_lastResult);
        return;
    }

    m_agentProc = new QProcess(this);
    m_agentProc->setWorkingDirectory(KWinDeckPaths::dataDir());

    QProcessEnvironment env = QProcessEnvironment::systemEnvironment();
    env.insert(QStringLiteral("UV_PROJECT_ENVIRONMENT"),
               KWinDeckPaths::dataDir() + QStringLiteral("/voice-dj-venv"));
    env.insert(QStringLiteral("PYTHONDONTWRITEBYTECODE"), QStringLiteral("1"));
    if (!geminiApiKey.trimmed().isEmpty()) {
        env.insert(QStringLiteral("GEMINI_API_KEY"), geminiApiKey.trimmed());
    }
    if (!m_geminiModel.isEmpty()) {
        env.insert(QStringLiteral("GEMINI_DJ_MODEL"), m_geminiModel);
    }
    m_agentProc->setProcessEnvironment(env);

    QStringList args = {QStringLiteral("run"), QStringLiteral("--frozen"),
                        QStringLiteral("--project"), voiceDjDir,
                        QStringLiteral("python"), voiceDjDir + QStringLiteral("/dj_agent.py")};
    args.append(agentArgs);

    connect(m_agentProc, &QProcess::errorOccurred, this, [this](QProcess::ProcessError) {
        if (!m_agentProc) {
            return;
        }
        m_agentProc->deleteLater();
        m_agentProc = nullptr;
        QFile::remove(m_audioPath);
        m_state = QStringLiteral("idle");
        m_lastResult = tr("Failed to start AI DJ (uv not found or failed).");
        m_statusText = m_lastResult;
        emit stateChanged();
        emit toastReady(m_lastResult);
    });

    connect(m_agentProc, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished), this,
            [this](int exitCode, QProcess::ExitStatus) {
                if (!m_agentProc) {
                    return;
                }
                const QByteArray stdoutData = m_agentProc->readAllStandardOutput();
                const QByteArray stderrData = m_agentProc->readAllStandardError();
                m_agentProc->deleteLater();
                m_agentProc = nullptr;
                QFile::remove(m_audioPath);

                m_state = QStringLiteral("idle");
                const auto doc = QJsonDocument::fromJson(stdoutData);
                if (doc.isObject()) {
                    const auto obj = doc.object();
                    const QString summary = obj.value(QStringLiteral("summary")).toString();
                    m_lastResult = summary.isEmpty() ? tr("Playlist started!") : summary;
                    m_statusText = m_lastResult;
                } else if (exitCode == 0) {
                    m_lastResult = QString::fromUtf8(stdoutData).trimmed();
                    m_statusText = m_lastResult.isEmpty() ? tr("Music playing!") : m_lastResult;
                } else {
                    const QString err = QString::fromUtf8(stderrData).trimmed();
                    m_lastResult = tr("AI DJ error: %1").arg(err.left(140));
                    m_statusText = m_lastResult;
                }
                emit stateChanged();
                emit toastReady(m_lastResult);
            });

    m_agentProc->start(QStringLiteral("uv"), args);
}
