#pragma once

#include <QElapsedTimer>
#include <QObject>
#include <QPointer>
#include <QQuaternion>
#include <QTimer>
#include <QVariant>
#include <QVideoSink>
#include <QtQml/qqmlregistration.h>

#include <array>

#ifdef Q_OS_ANDROID
#include <QThread>
class AndroidHandTracker;
#else
#include <QProcess>
#endif

class QImage;

class HandTracking : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QVideoSink *videoSink READ videoSink WRITE setVideoSink NOTIFY videoSinkChanged)
    Q_PROPERTY(bool running READ running NOTIFY stateChanged)
    Q_PROPERTY(bool ready READ ready NOTIFY stateChanged)
    Q_PROPERTY(QString status READ status NOTIFY stateChanged)
    Q_PROPERTY(QString handedness READ handedness NOTIFY poseChanged)
    Q_PROPERTY(QVariantList points READ points NOTIFY poseChanged)
    Q_PROPERTY(QVariantList rotations READ rotations NOTIFY poseChanged)
    Q_PROPERTY(bool mirrored READ mirrored WRITE setMirrored NOTIFY mirroredChanged)
    Q_PROPERTY(float handScaleX READ handScaleX NOTIFY poseChanged)

public:
    explicit HandTracking(QObject *parent = nullptr);
    ~HandTracking() override;

    QVideoSink *videoSink() const { return m_sink; }
    void setVideoSink(QVideoSink *sink);
    bool running() const { return m_running; }
    bool ready() const { return m_ready; }
    QString status() const { return m_status; }
    QString handedness() const { return m_handedness; }
    QVariantList points() const { return m_points; }
    QVariantList rotations() const { return m_rotations; }
    bool mirrored() const { return m_mirrored; }
    void setMirrored(bool mirrored);
    float handScaleX() const { return m_handScaleX; }

    Q_INVOKABLE void start();
    Q_INVOKABLE void stop();
    Q_INVOKABLE void cameraError(const QString &message);
    Q_INVOKABLE void setRestDirections(const QVariantList &directions);

signals:
    void videoSinkChanged();
    void stateChanged();
    void poseChanged();
    void mirroredChanged();

private:
    void initializeBackend();
    void launch();
    void stopBackend();
    void shutdownBackend();
    void submitFrame(const QImage &image);
    void backendReady();
    void end(const QString &status);
    void sendFrame(const QVideoFrame &frame);
    void receivePose(const QJsonObject &pose);
#ifndef Q_OS_ANDROID
    void readMessages();
#endif
    void applyPose(const QJsonObject &pose);
    void clearPose();

    QPointer<QVideoSink> m_sink;
#ifdef Q_OS_ANDROID
    QThread m_backendThread;
    AndroidHandTracker *m_backend = nullptr;
    quint64 m_generation = 0;
#else
    QProcess m_worker;
    QByteArray m_stdout;
#endif
    QTimer m_timeout;
    QElapsedTimer m_lastFrame;
    QString m_status;
    QString m_handedness;
    QVariantList m_points;
    QVariantList m_rotations;
    std::array<QVector3D, 15> m_restDirections;
    bool m_running = false;
    bool m_ready = false;
    bool m_pending = false;
    bool m_mirrored = true;
    bool m_frameMirrored = false;
    bool m_frameOutputMirror = true;
    float m_handScaleX = 1.0f;
};
