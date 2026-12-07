#include "handtracking.h"

#include <QCoreApplication>
#include <QImage>
#include <QJniEnvironment>
#include <QJniObject>
#include <QJsonDocument>
#include <QJsonObject>

namespace {
constexpr auto bridgeClass = "org/example/handpose/HandLandmarkerBridge";
}

class AndroidHandTracker : public QObject
{
public:
    bool open()
    {
        close();
        const auto context = QNativeInterface::QAndroidApplication::context();
        m_bridge = QJniObject(bridgeClass, "(Landroid/content/Context;)V", context.object());
        return m_bridge.isValid();
    }

    QJsonDocument detect(const QImage &source) const
    {
        const auto image = source.convertedTo(QImage::Format_RGBA8888);
        QJniEnvironment env;
        auto buffer = QJniObject::fromLocalRef(env->NewDirectByteBuffer(
            const_cast<uchar *>(image.constBits()), image.sizeInBytes()));
        if (!buffer.isValid() || !m_bridge.isValid())
            return {};

        const auto result = m_bridge.callObjectMethod(
            "detect", "(Ljava/nio/ByteBuffer;II)Ljava/lang/String;",
            buffer.object(), jint(image.width()), jint(image.height()));
        return QJsonDocument::fromJson(result.toString().toUtf8());
    }

    void close()
    {
        if (m_bridge.isValid()) {
            m_bridge.callMethod<void>("close");
            m_bridge = QJniObject();
        }
    }

private:
    QJniObject m_bridge;
};

void HandTracking::initializeBackend()
{
}

void HandTracking::launch()
{
    if (!m_backend) {
        m_backend = new AndroidHandTracker;
        m_backend->moveToThread(&m_backendThread);
        connect(&m_backendThread, &QThread::finished, m_backend, &QObject::deleteLater);
        m_backendThread.start();
    }
    m_status = tr("正在启动 MediaPipe…");
    m_timeout.start(20000);
    const auto generation = ++m_generation;
    QMetaObject::invokeMethod(m_backend, [this, backend = m_backend, generation] {
        const bool opened = backend->open();
        QMetaObject::invokeMethod(this, [this, generation, opened] {
            if (generation != m_generation)
                return;
            if (opened)
                backendReady();
            else
                end(tr("无法加载 Android 手部识别模型。"));
        });
    });
    emit stateChanged();
}

void HandTracking::submitFrame(const QImage &image)
{
    const auto generation = m_generation;
    QMetaObject::invokeMethod(m_backend, [this, backend = m_backend, generation, image] {
        const auto result = backend->detect(image);
        QMetaObject::invokeMethod(this, [this, generation, result] {
            if (generation != m_generation)
                return;
            if (result.isObject())
                receivePose(result.object());
            else
                end(tr("Android 手部识别失败，请重新启动摄像头。"));
        });
    });
}

void HandTracking::stopBackend()
{
    ++m_generation;
    if (m_backend)
        QMetaObject::invokeMethod(m_backend, [backend = m_backend] { backend->close(); });
}

void HandTracking::shutdownBackend()
{
    if (!m_backend)
        return;
    QMetaObject::invokeMethod(m_backend, [backend = m_backend] { backend->close(); },
                              Qt::BlockingQueuedConnection);
    m_backendThread.quit();
    m_backendThread.wait();
}
