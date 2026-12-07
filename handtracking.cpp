#include "handtracking.h"

#include <QCoreApplication>
#include <QImage>
#include <QJsonArray>
#include <QJsonObject>
#include <QPermissions>
#include <QTransform>
#include <QVideoFrame>

#include <algorithm>
#include <cmath>
#include <limits>

namespace {

constexpr int landmarkCount = 21;
constexpr int boneCount = 16;

float coordinate(const QJsonValue &value)
{
    return float(value.toDouble(std::numeric_limits<double>::quiet_NaN()));
}

} // namespace

HandTracking::HandTracking(QObject *parent)
    : QObject(parent), m_status(tr("摄像头已关闭"))
{
    m_restDirections.fill(QVector3D(0, 1, 0));
    m_timeout.setSingleShot(true);
    connect(&m_timeout, &QTimer::timeout, this, [this] {
        end(tr("手部识别超时，可重新启动摄像头。"));
    });
    initializeBackend();
}

HandTracking::~HandTracking()
{
    shutdownBackend();
}

void HandTracking::setVideoSink(QVideoSink *sink)
{
    if (m_sink == sink)
        return;
    if (m_sink)
        disconnect(m_sink, nullptr, this, nullptr);
    m_sink = sink;
    if (m_sink)
        connect(m_sink, &QVideoSink::videoFrameChanged, this, &HandTracking::sendFrame);
    emit videoSinkChanged();
}

void HandTracking::setMirrored(bool mirrored)
{
    if (m_mirrored == mirrored)
        return;
    m_mirrored = mirrored;
    clearPose();
    emit mirroredChanged();
}

void HandTracking::setRestDirections(const QVariantList &directions)
{
    if (directions.size() != qsizetype(m_restDirections.size()))
        return;
    for (qsizetype i = 0; i < directions.size(); ++i) {
        const auto direction = directions.at(i).value<QVector3D>();
        if (!direction.isNull())
            m_restDirections[i] = direction.normalized();
    }
}

void HandTracking::start()
{
    if (m_running)
        return;
    m_running = true;
    m_status = tr("正在请求摄像头权限…");
    emit stateChanged();

    QCameraPermission permission;
    const auto access = qApp->checkPermission(permission);
    if (access == Qt::PermissionStatus::Undetermined) {
        qApp->requestPermission(permission, this, [this](const QPermission &result) {
            if (!m_running)
                return;
            if (result.status() == Qt::PermissionStatus::Granted)
                launch();
            else
                end(tr("请在系统设置中允许此应用访问摄像头。"));
        });
    } else if (access == Qt::PermissionStatus::Granted) {
        launch();
    } else {
        end(tr("请在系统设置中允许此应用访问摄像头。"));
    }
}

void HandTracking::backendReady()
{
    m_timeout.stop();
    m_lastFrame.invalidate();
    m_ready = true;
    m_status = tr("请将一只手放入画面");
    emit stateChanged();
}

void HandTracking::stop()
{
    end(tr("摄像头已关闭"));
}

void HandTracking::cameraError(const QString &message)
{
    if (m_running)
        end(tr("摄像头出错。%1").arg(message));
}

void HandTracking::end(const QString &status)
{
    m_running = false;
    m_ready = false;
    m_pending = false;
    m_status = status;
    m_timeout.stop();
    stopBackend();
    clearPose();
    emit stateChanged();
}

void HandTracking::sendFrame(const QVideoFrame &frame)
{
    if (!m_ready || m_pending || !frame.isValid()
        || (m_lastFrame.isValid() && m_lastFrame.elapsed() < 40)) {
        return;
    }

    auto image = frame.toImage();
    if (image.isNull())
        return;
    if (frame.rotation() != QtVideo::Rotation::None)
        image = image.transformed(QTransform().rotate(int(frame.rotation())));
    // Frame and output mirrors are presentation transforms. Inference uses the real hand.
    if (std::max(image.width(), image.height()) > 480)
        image = image.scaled(480, 480, Qt::KeepAspectRatio, Qt::SmoothTransformation);

    m_frameMirrored = frame.mirrored() != m_mirrored;
    m_frameOutputMirror = m_mirrored;
    m_pending = true;
    m_lastFrame.start();
    m_timeout.start(5000);
    submitFrame(image);
}

void HandTracking::receivePose(const QJsonObject &pose)
{
    m_pending = false;
    m_timeout.stop();
    if (m_frameOutputMirror == m_mirrored)
        applyPose(pose);
}

void HandTracking::applyPose(const QJsonObject &pose)
{
    const auto world = pose.value(QStringLiteral("world")).toArray();
    const auto points = pose.value(QStringLiteral("points")).toArray();
    const auto side = pose.value(QStringLiteral("side")).toString();
    if (world.size() != landmarkCount || points.size() != landmarkCount || side.isEmpty()) {
        clearPose();
        return;
    }

    QVariantList overlay;
    overlay.reserve(landmarkCount);
    std::array<QVector3D, landmarkCount> locations;
    const float mirror = m_frameMirrored ? -1.0f : 1.0f;
    for (int i = 0; i < landmarkCount; ++i) {
        const auto p = world[i].toArray();
        const auto uv = points[i].toArray();
        if (p.size() != 3 || uv.size() != 2)
            return;
        const float x = coordinate(p[0]), y = coordinate(p[1]), z = coordinate(p[2]);
        const float u = coordinate(uv[0]), v = coordinate(uv[1]);
        if (!std::isfinite(x) || !std::isfinite(y) || !std::isfinite(z)
            || !std::isfinite(u) || !std::isfinite(v)) {
            return;
        }
        locations[i] = QVector3D(mirror * x, -y, -z);
        overlay.append(QPointF(m_frameMirrored ? 1 - u : u, v));
    }

    // The demo's open palm faces +Z with the thumb on its -X side.
    const float handScaleX = (side == QStringLiteral("Right") ? 1.0f : -1.0f) * mirror;
    const auto across = (locations[17] - locations[5]).normalized() * handScaleX;
    const auto forward = ((locations[5] + locations[9] + locations[13] + locations[17]) * 0.25f
                          - locations[0]).normalized();
    const auto normal = QVector3D::crossProduct(across, forward).normalized();
    if (normal.isNull())
        return;
    const auto up = QVector3D::crossProduct(normal, across).normalized();
    const auto wrist = QQuaternion::fromAxes(across, up, normal).normalized();
    const auto inverseWrist = wrist.conjugated();

    std::array<QQuaternion, boneCount> poseRotations;
    poseRotations[0] = wrist;
    for (int finger = 0; finger < 5; ++finger) {
        QQuaternion parent;
        for (int segment = 0; segment < 3; ++segment) {
            const int point = 1 + finger * 4 + segment;
            const int bone = finger * 3 + segment;
            auto direction = inverseWrist.rotatedVector(locations[point + 1] - locations[point]);
            direction.setX(direction.x() * handScaleX);
            const auto target = parent.conjugated().rotatedVector(direction);
            const auto local = QQuaternion::rotationTo(m_restDirections[bone], target);
            poseRotations[bone + 1] = local;
            parent = (parent * local).normalized();
        }
    }

    const bool smooth = m_handedness == side && m_rotations.size() == boneCount;
    QVariantList rotations;
    rotations.reserve(boneCount);
    for (int i = 0; i < boneCount; ++i) {
        const auto rotation = smooth
            ? QQuaternion::slerp(m_rotations.at(i).value<QQuaternion>(), poseRotations[i], 0.48f)
            : poseRotations[i];
        rotations.append(QVariant::fromValue(rotation));
    }
    m_handedness = side;
    m_handScaleX = handScaleX;
    m_points = std::move(overlay);
    m_rotations = std::move(rotations);
    emit poseChanged();
}

void HandTracking::clearPose()
{
    if (m_handedness.isEmpty())
        return;
    m_handedness.clear();
    m_points.clear();
    m_rotations.clear();
    m_handScaleX = 1.0f;
    emit poseChanged();
}
