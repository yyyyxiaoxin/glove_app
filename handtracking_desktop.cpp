#include "handtracking.h"

#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QImage>
#include <QJsonDocument>
#include <QJsonObject>
#include <QtEndian>

namespace {

QString pythonExecutable()
{
    const auto configured = qEnvironmentVariable("HAND_TRACKER_PYTHON");
    if (!configured.isEmpty())
        return configured;

#ifdef Q_OS_WIN
    const QString relativePython = QStringLiteral("/.venv/Scripts/python.exe");
#else
    const QString relativePython = QStringLiteral("/.venv/bin/python");
#endif
    for (const QString &directory : {QCoreApplication::applicationDirPath(),
                                     QString::fromUtf8(HAND_TRACKER_SOURCE_DIR)}) {
        if (QFileInfo::exists(directory + relativePython))
            return directory + relativePython;
    }
    return QStringLiteral("python");
}

} // namespace

void HandTracking::initializeBackend()
{
    connect(&m_worker, &QProcess::readyReadStandardOutput, this, &HandTracking::readMessages);
    connect(&m_worker, &QProcess::readyReadStandardError, this, [this] {
        const auto output = m_worker.readAllStandardError().trimmed();
        if (!output.isEmpty())
            qInfo().noquote() << QString::fromUtf8(output);
    });
    connect(&m_worker, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
        if (m_running && error != QProcess::Crashed)
            end(tr("无法运行 Python 识别进程。%1").arg(m_worker.errorString()));
    });
    connect(&m_worker, &QProcess::finished, this, [this] {
        readMessages();
        if (m_running)
            end(tr("识别进程已退出。请检查 Python 环境及运行日志。"));
    });
}

void HandTracking::launch()
{
    if (m_worker.state() != QProcess::NotRunning) {
        end(tr("识别进程正在关闭，请稍后重试。"));
        return;
    }

    const QDir trackingDir(QCoreApplication::applicationDirPath() + QStringLiteral("/tracking"));
    const auto script = trackingDir.filePath(QStringLiteral("hand_tracker.py"));
    const auto model = trackingDir.filePath(QStringLiteral("hand_landmarker.task"));
    if (!QFileInfo::exists(script) || !QFileInfo::exists(model)) {
        end(tr("找不到 tracking 目录中的识别脚本或模型。"));
        return;
    }

    m_status = tr("正在启动 MediaPipe…");
    m_stdout.clear();
    m_timeout.start(20000);
    m_worker.start(pythonExecutable(),
                   {QStringLiteral("-u"), QStringLiteral("-X"), QStringLiteral("utf8"), script, model});
    emit stateChanged();
}

void HandTracking::stopBackend()
{
    if (m_worker.state() != QProcess::NotRunning)
        m_worker.kill();
}

void HandTracking::shutdownBackend()
{
    disconnect(&m_worker, nullptr, this, nullptr);
    stopBackend();
    if (m_worker.state() != QProcess::NotRunning)
        m_worker.waitForFinished(1500);
}

void HandTracking::submitFrame(const QImage &source)
{
    const auto image = source.convertedTo(QImage::Format_RGB888);
    const auto rowBytes = image.width() * 3;
    QByteArray packet(8 + rowBytes * image.height(), Qt::Uninitialized);
    qToLittleEndian<quint32>(quint32(image.width()), packet.data());
    qToLittleEndian<quint32>(quint32(image.height()), packet.data() + 4);
    for (int y = 0; y < image.height(); ++y)
        memcpy(packet.data() + 8 + y * rowBytes, image.constScanLine(y), rowBytes);
    if (m_worker.write(packet) != packet.size())
        end(tr("无法将视频帧发送给识别进程。"));
}

void HandTracking::readMessages()
{
    m_stdout += m_worker.readAllStandardOutput();
    while (m_running) {
        const auto newline = m_stdout.indexOf('\n');
        if (newline < 0)
            break;
        const auto message = QJsonDocument::fromJson(m_stdout.first(newline)).object();
        m_stdout.remove(0, newline + 1);
        const auto type = message.value(QStringLiteral("type")).toString();
        if (type == QStringLiteral("ready")) {
            backendReady();
        } else if (type == QStringLiteral("pose")) {
            receivePose(message);
        } else if (type == QStringLiteral("error")) {
            end(tr("MediaPipe 启动或推理失败。%1")
                    .arg(message.value(QStringLiteral("message")).toString()));
        }
    }
}
