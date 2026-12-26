#include "gloveport.h"
#include "imucalibration.h"

#include <QRegularExpression>
#include <QSettings>
#include <QtMath>
#include <algorithm>
#include <cmath>
#include <utility>

namespace {
constexpr int allChannels = 0x7ff;
constexpr int calibrationFrames = 150;
constexpr float standardGravity = 9.80665f;
constexpr float gyroCountsPerDegreePerSecond = 16.4f;
constexpr float magneticMicroteslasPerCount = 0.15f; // AK09916 in the wrist ICM-20948
constexpr float accelerationRmsLimit = 0.045f; // g
constexpr float gyroRmsLimit = 3.0f; // degrees per second

// Same raw counts and per-channel profile as the glove firmware (left = 0).
QVector3D accelerationInG(const int *raw, int channel, bool rightHand)
{
    const auto &bias = s_cal_accel_bias[rightHand][channel];
    const auto &scale = s_cal_accel_sensitivity[rightHand][channel];
    return QVector3D((raw[0] - bias[0]) / scale[0],
                     (raw[1] - bias[1]) / scale[1],
                     (raw[2] - bias[2]) / scale[2]);
}

QVector3D gyroInDps(const int *raw, int channel, bool rightHand)
{
    const auto &bias = s_cal_gyro_bias[rightHand][channel];
    return QVector3D(raw[3] - bias[0], raw[4] - bias[1], raw[5] - bias[2])
        / gyroCountsPerDegreePerSecond;
}

#ifdef Q_OS_WIN
QVariantMap fields(const QString &line)
{
    static const QRegularExpression keyValue(QStringLiteral(R"((\w+)=([^\s]+))"));
    QVariantMap result;
    auto matches = keyValue.globalMatch(line.section(QStringLiteral(" text="), 0, 0));
    while (matches.hasNext()) {
        const auto match = matches.next();
        result.insert(match.captured(1), match.captured(2));
    }
    const auto text = line.indexOf(QStringLiteral(" text="));
    if (text != -1)
        result.insert(QStringLiteral("text"), line.sliced(text + 6));
    return result;
}
#endif
}

void GlovePort::StationarySamples::add(const QVector3D &acceleration, const QVector3D &gyro)
{
    ++samples;
    const auto accelerationDelta = acceleration - accelerationMean;
    const auto gyroDelta = gyro - gyroMean;
    accelerationMean += accelerationDelta / samples;
    gyroMean += gyroDelta / samples;
    accelerationM2 += QVector3D::dotProduct(accelerationDelta, acceleration - accelerationMean);
    gyroM2 += QVector3D::dotProduct(gyroDelta, gyro - gyroMean);
}

bool GlovePort::StationarySamples::stable(int minimumSamples) const
{
    return samples >= minimumSamples
        && accelerationM2 / samples <= accelerationRmsLimit * accelerationRmsLimit
        && gyroM2 / samples <= gyroRmsLimit * gyroRmsLimit;
}

QString GlovePort::StationarySamples::rejectionReason(int minimumSamples) const
{
    if (validSamples < minimumSamples)
        return tr("有效帧 %1/%2，至少需要 %3").arg(validSamples).arg(calibrationFrames).arg(minimumSamples);
    if (samples < minimumSamples)
        return tr("重力范围内 %1/%2 帧，平均加速度 %3 m/s²")
            .arg(samples).arg(calibrationFrames)
            .arg(accelerationMagnitudeSum * standardGravity / validSamples, 0, 'f', 2);

    QStringList reasons;
    const double accelerationRms = std::sqrt(accelerationM2 / samples);
    const double gyroRms = std::sqrt(gyroM2 / samples);
    if (accelerationRms > accelerationRmsLimit)
        reasons.append(tr("加速度波动 %1 m/s²").arg(accelerationRms * standardGravity, 0, 'f', 2));
    if (gyroRms > gyroRmsLimit)
        reasons.append(tr("角速度波动 %1 °/s").arg(gyroRms, 0, 'f', 2));
    return reasons.join(QStringLiteral("，"));
}

GlovePort::GlovePort(QObject *parent) : QObject(parent)
{
    m_clock.start();
#ifdef Q_OS_WIN
    connect(&m_port, &QSerialPort::readyRead, this, &GlovePort::read);
    connect(&m_port, &QSerialPort::errorOccurred, this, [this](QSerialPort::SerialPortError error) {
        if (error == QSerialPort::NoError || error == QSerialPort::TimeoutError)
            return;
        m_error = m_port.errorString();
        if (error == QSerialPort::ResourceError && connected())
            m_port.close();
        emit changed();
    });
#endif
    m_refresh.setInterval(50);
    connect(&m_refresh, &QTimer::timeout, this, [this] {
        const auto now = m_clock.elapsed();
        if (now - m_rateEpoch >= 1000) {
            m_rate = m_rateFrames * 1000.0 / (now - m_rateEpoch);
            m_rateEpoch = now;
            m_rateFrames = 0;
        }
        if (m_calibrationFrames > 0 && !fresh()) {
            m_calibrationFrames = 0;
            m_error = tr("校准中断：未收到连续有效帧。");
        }
        if (connected())
            emit changed();
    });
    m_refresh.start();
}

bool GlovePort::connected() const
{
#ifdef Q_OS_WIN
    return m_port.isOpen() || m_wifiActive;
#else
    return m_wifiActive;
#endif
}

bool GlovePort::fresh() const
{
    return connected() && m_lastReceipt >= 0 && m_clock.elapsed() - m_lastReceipt < 1200;
}

QVariantMap GlovePort::status() const
{
    const bool streaming = fresh();
    const int mask = !connected() ? -1 : streaming ? m_mask
        : (m_healthAt >= 0 && m_clock.elapsed() - m_healthAt < 7500 ? m_healthMask : -1);
    int count = 0, calibrated = 0, aligned = 0;
    QVariantList channels;
    for (int i = 0; i < 11; ++i) {
        const bool valid = mask >= 0 && (mask & (1 << i));
        count += valid;
        calibrated += m_sensors[i].calibrated;
        aligned += m_sensors[i].aligned;
        channels.append(mask < 0 ? -1 : valid ? 1 : 0);
    }
    return {{QStringLiteral("streaming"), streaming}, {QStringLiteral("channels"), channels},
            {QStringLiteral("valid"), count}, {QStringLiteral("known"), mask >= 0},
            {QStringLiteral("frames"), m_frames}, {QStringLiteral("hz"), streaming ? m_rate : 0},
            {QStringLiteral("missing"), m_missing}, {QStringLiteral("dropped"), m_dropped},
            {QStringLiteral("jitter"), m_jitter}, {QStringLiteral("error"), m_error},
            {QStringLiteral("sync"), connected() ? m_sync : -1},
            {QStringLiteral("mag"), streaming && m_mag},
            {QStringLiteral("wifi"), connected() ? m_wifi : tr("串口未连接")},
            {QStringLiteral("ble"), connected() ? m_ble : tr("串口未连接")},
            {QStringLiteral("capture"), connected() ? m_capture : tr("串口未连接")},
            {QStringLiteral("calibrating"), m_calibrationFrames > 0},
            {QStringLiteral("aligned"), connected() ? aligned : 0},
            {QStringLiteral("calibrated"), connected() ? calibrated : 0}};
}

QVariantList GlovePort::rotations() const
{
    QVariantList result;
    for (int i = 0; i < 11; ++i) {
        const auto &sensor = m_sensors[i];
        const bool valid = fresh() && (m_mask & (1 << i)) && sensor.calibrated && sensor.attitudeReady;
        result.append(valid ? QVariant::fromValue(
            (sensor.attitude * sensor.neutral.conjugated()).normalized()) : QVariant{});
    }
    return result;
}

QVariantList GlovePort::readings() const
{
    QVariantList result;
    if (!fresh())
        return result;
    const bool rightHand = m_role == QStringLiteral("right");
    for (int channel = 0; channel < 11; ++channel) {
        if (!(m_mask & (1 << channel))) {
            result.append(QVariant{});
            continue;
        }
        QVariantList raw, converted, corrected;
        const auto acceleration = accelerationInG(m_raw.data() + channel * 6, channel, rightHand)
                                  * standardGravity;
        const auto gyro = gyroInDps(m_raw.data() + channel * 6, channel, rightHand);
        for (int axis = 0; axis < 6; ++axis) {
            const int value = m_raw[channel * 6 + axis];
            raw.append(value);
            const float physical = axis < 3
                ? acceleration[axis]
                : gyro[axis - 3];
            converted.append(physical);
            if (axis >= 3 && m_sensors[channel].calibrated)
                corrected.append(physical - m_sensors[channel].bias[axis - 3]);
        }
        QVariantMap reading{{QStringLiteral("values"), converted},
                            {QStringLiteral("raw"), raw},
                            {QStringLiteral("correctedGyro"), corrected}};
        if (channel == 10 && m_mag) {
            QVariantList magneticField;
            for (int axis = 0; axis < 3; ++axis)
                magneticField.append(m_raw[11 * 6 + axis] * magneticMicroteslasPerCount);
            reading.insert(QStringLiteral("magneticField"), magneticField);
        }
        result.append(reading);
    }
    return result;
}

QQuaternion GlovePort::wristTilt() const
{
    const auto &wrist = m_sensors[10];
    if (!fresh() || !(m_mask & (1 << 10)) || !wrist.calibrated || wrist.gravity.isNull())
        return {};
    const QVector3D up(0, 0, 1);
    const auto gravityInNeutral = wrist.neutral.rotatedVector(wrist.gravity);
    // Near inversion the swing axis becomes ambiguous. Hold the preceding sample there.
    return QQuaternion::rotationTo(gravityInNeutral, up);
}

QVariantList GlovePort::alignedGravity() const
{
    QVariantList result;
    if (!fresh())
        return result;
    for (int i = 0; i < 11; ++i) {
        const auto &sensor = m_sensors[i];
        const bool valid = (m_mask & (1 << i)) && sensor.aligned && !sensor.gravity.isNull();
        result.append(valid ? QVariant::fromValue(sensor.neutral.rotatedVector(sensor.gravity))
                            : QVariant{});
    }
    return result;
}

void GlovePort::reset()
{
        m_buffer.clear();
#ifdef Q_OS_WIN
        m_speechSession.clear();
#endif
        m_error.clear();
        m_sensors = {};
#if defined(Q_OS_ANDROID) || defined(Q_OS_WIN)
        restoreCalibration();
#endif
        m_lastReceipt = m_lastScheduled = m_pendingTime = m_healthAt = -1;
        m_mask = m_healthMask = m_sync = -1;
        m_rateEpoch = m_clock.elapsed();
        m_rateFrames = m_frames = m_missing = m_calibrationFrames = m_dropped = 0;
        m_rate = m_jitter = 0;
        m_ble = m_wifi = tr("未收到日志");
        m_capture = tr("等待固件状态");
}

void GlovePort::toggle()
{
#ifdef Q_OS_WIN
    if (m_wifiActive) return;
    if (connected()) {
        m_calibrationFrames = 0;
        m_port.close();
    } else {
        reset();
        m_port.setPortName(m_portName.trimmed());
        m_port.setBaudRate(921600);
        m_port.setDataBits(QSerialPort::Data8);
        m_port.setParity(QSerialPort::NoParity);
        m_port.setStopBits(QSerialPort::OneStop);
        m_port.setFlowControl(QSerialPort::NoFlowControl);
        m_port.open(QIODevice::ReadWrite);
    }
    emit changed();
#endif
}

#if defined(Q_OS_ANDROID) || defined(Q_OS_WIN)
void GlovePort::restoreCalibration()
{
    if (m_role != QStringLiteral("left") && m_role != QStringLiteral("right"))
        return;
    QSettings settings;
    settings.beginGroup(QStringLiteral("imuCalibration/" IMU_CALIBRATION_VERSION "/") + m_role);
    const auto entries = settings.value(QStringLiteral("channels")).toList();
    if (entries.size() != qsizetype(m_sensors.size()))
        return;
    for (size_t i = 0; i < m_sensors.size(); ++i) {
        const auto entry = entries.at(i).toMap();
        const auto neutral = entry.value(QStringLiteral("neutral")).value<QQuaternion>();
        const auto bias = entry.value(QStringLiteral("bias")).value<QVector3D>();
        if (!entry.value(QStringLiteral("calibrated")).toBool() || !qIsFinite(neutral.lengthSquared())
            || neutral.lengthSquared() < 0.9f || neutral.lengthSquared() > 1.1f
            || !qIsFinite(bias.lengthSquared()))
            continue;
        auto &sensor = m_sensors[i];
        sensor.neutral = neutral.normalized();
        sensor.bias = bias;
        sensor.calibrated = true;
        sensor.aligned = entry.value(QStringLiteral("aligned")).toBool();
    }
}

void GlovePort::saveCalibration() const
{
    if (m_role != QStringLiteral("left") && m_role != QStringLiteral("right"))
        return;
    QVariantList entries;
    for (const auto &sensor : m_sensors) {
        entries.append(QVariantMap{{QStringLiteral("neutral"), QVariant::fromValue(sensor.neutral)},
                                   {QStringLiteral("bias"), QVariant::fromValue(sensor.bias)},
                                   {QStringLiteral("calibrated"), sensor.calibrated},
                                   {QStringLiteral("aligned"), sensor.aligned}});
    }
    QSettings settings;
    settings.setValue(QStringLiteral("imuCalibration/" IMU_CALIBRATION_VERSION "/") + m_role + QStringLiteral("/channels"), entries);
    settings.sync();
}

void GlovePort::setWifiActive(bool active)
{
    reset();
    m_wifiActive = active;
    m_wifiSession.clear();
    emit changed();
}

void GlovePort::ingestWifiFrame(const std::array<int, 69> &raw, qint64 scheduled,
                               quint32 sequence, int valid, bool mag, bool synced, const QByteArray &session)
{
    if (!m_wifiActive)
        return;
    if (m_wifiSession != session) {
        reset();
        m_wifiSession = session;
    }
    if (m_lastScheduled >= scheduled)
        return;
    m_pendingRaw = raw;
    applyFrame(scheduled, sequence, valid, mag, 0);
    m_sync = synced ? 1 : 0;
}
#endif

void GlovePort::calibrate()
{
    if (!fresh() || m_calibrationFrames > 0)
        return;
    m_error.clear();
    m_stationary = {};
    m_axisCalibration = false;
    m_calibrationFrames = calibrationFrames;
    emit changed();
}

void GlovePort::calibrateAxes()
{
    if (!fresh() || m_calibrationFrames > 0)
        return;
    m_error.clear();
    m_stationary = {};
    m_axisCalibration = true;
    m_calibrationFrames = calibrationFrames;
    emit changed();
}

void GlovePort::capture()
{
#ifdef Q_OS_WIN
    if (m_port.isOpen() && m_role == QStringLiteral("left") && m_port.write("record\n") != 7) {
        m_error = tr("无法发送录制命令");
        emit changed();
    }
#endif
}

#ifdef Q_OS_WIN
void GlovePort::read()
{
    m_buffer += m_port.readAll();
    qsizetype start = 0, end;
    while ((end = m_buffer.indexOf('\n', start)) >= 0) {
        parseLine(m_buffer.mid(start, end - start).trimmed());
        start = end + 1;
    }
    m_buffer.remove(0, start);
    if (m_buffer.size() > 8192)
        m_buffer.clear();
}

void GlovePort::parseLine(QByteArray line)
{
    const auto role = m_role.toLatin1();
    if (line.startsWith("[DATA]")) {
        m_pendingTime = -1;
        const auto parts = line.sliced(6).split(',');
        if (parts.size() != 71)
            return;
        if (parts[1] != role) {
            m_error = tr("串口收到另一只手的数据，请检查端口配置。");
            return;
        }
        bool ok = false;
        const auto time = parts[0].toLongLong(&ok);
        if (!ok || time < 0)
            return;
        for (int i = 0; i < 69; ++i) {
            m_pendingRaw[i] = parts[i + 2].toInt(&ok);
            if (!ok || m_pendingRaw[i] < -32768 || m_pendingRaw[i] > 32767)
                return;
        }
        m_pendingTime = time;
    } else if (line.startsWith("[FRAME_META]")) {
        const auto pending = std::exchange(m_pendingTime, -1);
        const auto parts = line.sliced(12).split(',');
        if (parts.size() != 9 || parts[0] != role || pending < 0)
            return;
        bool timeOk, seqOk, maskOk, dropOk;
        const auto scheduled = parts[4].toLongLong(&timeOk);
        const auto seq = parts[1].toUInt(&seqOk);
        const auto mask = parts[6].toInt(&maskOk);
        const auto dropped = parts[8].toInt(&dropOk);
        if (timeOk && seqOk && maskOk && dropOk && scheduled >= 0
            && scheduled / 1000 == pending && mask >= 0 && mask <= allChannels
            && parts[5] == "1")
            applyFrame(scheduled, seq, mask, parts[7] == "1", dropped);
    } else {
        static const QRegularExpression ansi(QStringLiteral(R"(\x1b\[[0-9;]*m)"));
        const auto message = QString::fromUtf8(line).remove(ansi);
        if (line.startsWith("[TEST]")) {
            const auto parts = message.mid(6).split(',');
            static const QRegularExpression id(QStringLiteral("^[0-9a-fA-F]{16}$"));
            if (!id.match(parts.value(1)).hasMatch()) return;
            QVariantMap event{{"session", parts[1]}};
            if (parts[0] == "START") {
                m_speechSession.clear();
                emit eventReceived("start", event);
            } else if (parts[0] == "PLAYING" && parts.size() == 3) {
                event.insert("return_to_board_ms", parts[2]);
                emit eventReceived("playing", event);
            } else if (parts[0] == "DONE" && parts.size() == 7) {
                event.insert("status", parts[2]);
                event.insert("stop_to_pcm_ms", parts[3]);
                event.insert("tts_first_pcm_ms", parts[4]);
                event.insert("tts_synthesis_ms", parts[5]);
                event.insert("tts_playback_ms", parts[6]);
                emit eventReceived("testDone", event);
            }
            return;
        }
        const auto data = fields(message);
        if (line.contains("SENSOR_STATUS") && data.value(QStringLiteral("role")).toString() == m_role) {
            bool ok;
            const auto mask = data.value(QStringLiteral("live")).toString().toInt(&ok, 16);
            if (ok) {
                m_healthMask = mask & allChannels;
                m_healthAt = m_clock.elapsed();
            }
            m_sync = data.value(QStringLiteral("sync"), -1).toInt();
        } else if (line.contains("BLUFI_PHONE_CONNECTED")) {
            m_ble = tr("手机已连接");
        } else if (line.contains("BLUFI_ADVERTISING")) {
            m_ble = tr("等待手机配网");
        } else if (line.contains("BLUFI_WIFI_CONNECT")) {
            m_ble = tr("配网进行中");
        } else if (line.contains("BLUFI_WIFI_FAILED")) {
            m_ble = tr("配网失败");
        } else if (line.contains("BLUFI_WIFI_SAVED")) {
            m_ble = tr("配网已保存");
        } else if (line.contains("WIFI_GOT_IP")) {
            m_wifi = tr("Wi-Fi 已连接");
        } else if (line.contains("WIFI_DISCONNECTED")) {
            m_wifi = tr("Wi-Fi 已断开");
        } else if (line.contains("WIFI_SAVED_CONFIG")) {
            m_wifi = tr("已载入 Wi-Fi 配置");
        } else if (line.startsWith("[CAPTURE_START]") || line.contains("收到左手录制指令：开始")) {
            m_speechSession.clear();
            m_capture = tr("采集中");
            if (line.startsWith("[CAPTURE_START]"))
                emit eventReceived(QStringLiteral("start"), {{QStringLiteral("session"),
                    QString::fromLatin1(line.sliced(15).split(',').value(0))}});
        } else if (line.startsWith("[CAPTURE_STOP]")) {
            m_capture = tr("停录 · 等待结果");
        } else if (line.contains("收到左手录制指令：停止")) {
            m_capture = tr("采集结束");
        } else if (line.contains("Right glove not reachable")) {
            m_capture = tr("右手未同步");
        } else if (line.contains("MODEL_TEXT ")) {
            m_speechSession = data.value("session").toString();
            m_capture = tr("识别完成");
            emit eventReceived(QStringLiteral("text"), data);
        } else if (line.contains("LOCAL_TTS_DONE ") && !m_speechSession.isEmpty()) {
            // This log has no session id. Only accept it between MODEL_TEXT and MODEL_DONE.
            QVariantMap speech{{"session", m_speechSession}};
            m_speechSession.clear();
            for (const auto &key : {"first_pcm_ms", "synthesis_ms", "playback_ms"})
                if (data.contains(key) && (QString::fromLatin1(key) != "first_pcm_ms" || data.value("samples").toInt() > 0))
                    speech.insert(QStringLiteral("tts_") + key, data.value(key));
            emit eventReceived("audio", speech);
        } else if (line.contains("MODEL_DONE ")) {
            m_speechSession.clear();
            m_capture = data.value(QStringLiteral("status")).toString() == QStringLiteral("ESP_OK")
                ? tr("本轮完成") : tr("本轮失败");
            emit eventReceived(QStringLiteral("done"), data);
        } else if (line.contains("MODEL_ERROR ")) {
            m_speechSession.clear();
            m_capture = tr("识别失败");
            emit eventReceived(QStringLiteral("error"), data);
        } else if (line.contains("MODEL_SUBMIT ")) {
            m_capture = tr("已提交 · 等待文字");
            emit eventReceived(QStringLiteral("submit"), data);
        } else if (line.contains("MODEL_AUDIO ")) {
            emit eventReceived(QStringLiteral("audio"), data);
        } else if (line.startsWith("[SERVER_CAPTURE_ACK]")) {
            const auto ack = line.sliced(20).split(',');
            if (ack.size() == 3)
                emit eventReceived(QStringLiteral("upload"), {
                    {QStringLiteral("session"), QString::fromLatin1(ack[0])},
                    {QStringLiteral("status"), QString::fromLatin1(ack[2])}});
        } else if (line.contains("VALIDATION_DONE ")) {
            m_capture = data.value(QStringLiteral("status")).toString() == QStringLiteral("ESP_OK")
                ? tr("本轮完成") : tr("本轮失败");
            emit eventReceived(QStringLiteral("upload"), data);
        }
    }
}

#endif

void GlovePort::applyFrame(qint64 scheduled, quint32 sequence, int mask, bool mag, int dropped)
{
    const auto now = m_clock.elapsed();
    const auto interval = scheduled - m_lastScheduled;
    const auto arrival = now - m_lastReceipt;
    const quint32 sequenceStep = sequence - m_sequence;
    if (m_lastScheduled >= 0 && interval == 0 && sequenceStep == 0)
        return;
    m_raw = m_pendingRaw;
    if (m_lastScheduled >= 0 && interval > 0 && sequenceStep > 0 && sequenceStep < 10000) {
        m_missing += static_cast<int>(sequenceStep - 1);
        const auto variation = std::abs(arrival - interval / 1000.0);
        m_jitter += 0.08 * (variation - m_jitter);
    } else if (m_lastScheduled >= 0) {
        m_sensors = {};
#if defined(Q_OS_ANDROID) || defined(Q_OS_WIN)
        restoreCalibration();
#endif
        m_calibrationFrames = 0;
    }
#if defined(Q_OS_ANDROID) || defined(Q_OS_WIN)
    if (m_lastReceipt >= 0 && !fresh()) {
        for (auto &sensor : m_sensors) {
            sensor.attitudeReady = false;
            sensor.gravity = {};
        }
        m_calibrationFrames = 0;
    }
#endif
    m_lastScheduled = scheduled;
    m_lastReceipt = now;
    m_sequence = sequence;
    m_mask = mask;
    m_mag = mag;
    m_dropped = dropped;
    m_sync = 1;
    ++m_rateFrames;
    ++m_frames;
    const float dt = interval > 0 && interval <= 100000 ? interval / 1000000.0f : 0;
    const QVector3D up(0, 0, 1);
    const bool rightHand = m_role == QStringLiteral("right");
    for (int i = 0; i < 11; ++i) {
        if (!(mask & (1 << i)))
            continue;
        auto &sensor = m_sensors[i];
        const int k = i * 6;
        const auto accel = accelerationInG(m_raw.data() + k, i, rightHand);
        const QVector3D gyro = gyroInDps(m_raw.data() + k, i, rightHand);
        const float magnitude = accel.length();
        const bool gravityReliable = std::abs(magnitude - 1.0f) < 0.18f;
        if (gravityReliable
            && (i != 10 || sensor.neutral.rotatedVector(accel.normalized()).z() > -0.9f)) {
            const auto gravity = accel.normalized();
            sensor.gravity = sensor.gravity.isNull() ? gravity
                : (sensor.gravity * 0.8f + gravity * 0.2f).normalized();
        }
        if (m_calibrationFrames > 0) {
            auto &samples = m_stationary[i];
            ++samples.validSamples;
            samples.accelerationMagnitudeSum += magnitude;
            if (gravityReliable)
                samples.add(accel, gyro);
        }
        if (sensor.calibrated && !sensor.attitudeReady && gravityReliable) {
            sensor.attitude = (QQuaternion::rotationTo(sensor.neutral.rotatedVector(accel.normalized()), up)
                               * sensor.neutral).normalized();
            sensor.attitudeReady = true;
        } else if (sensor.attitudeReady && dt > 0) {
            const auto angularVelocity = gyro - sensor.bias;
            const auto speed = angularVelocity.length();
            if (speed > 0.001f)
                sensor.attitude = (sensor.attitude * QQuaternion::fromAxisAndAngle(
                    angularVelocity / speed, speed * dt)).normalized();
            if (gravityReliable) {
                const auto error = QQuaternion::rotationTo(
                    sensor.attitude.rotatedVector(accel.normalized()), up);
                sensor.attitude = (QQuaternion::slerp({}, error, dt * 1.5f)
                    * sensor.attitude).normalized();
            }
        }
    }
    if (m_calibrationFrames > 0 && --m_calibrationFrames == 0) {
        QStringList rejected, largeBias;
        float handTilt = 0;
        if (m_axisCalibration) {
            const auto &wrist = m_sensors[10];
            const auto &samples = m_stationary[10];
            const auto raised = wrist.neutral.rotatedVector(samples.accelerationMean.normalized());
            handTilt = qRadiansToDegrees(std::acos(std::clamp(raised.z(), -1.0f, 1.0f)));
            if (!wrist.calibrated || !samples.stable(calibrationFrames * 9 / 10)
                || handTilt < 25 || handTilt > 75) {
                m_error = tr("手背 IMU10 未稳定抬起 25–75°。请伸直手指，抬起整个手掌约 45° 再试。");
                return;
            }
        }
        for (int i = 0; i < 11; ++i) {
            auto &sensor = m_sensors[i];
            const auto &samples = m_stationary[i];
            if (!samples.stable(calibrationFrames * 9 / 10)) {
                rejected.append(tr("IMU%1（%2）").arg(i).arg(samples.rejectionReason(calibrationFrames * 9 / 10)));
                continue;
            }
            if (m_axisCalibration) {
                auto tilted = sensor.neutral.rotatedVector(samples.accelerationMean.normalized());
                const float tilt = qRadiansToDegrees(std::acos(std::clamp(tilted.z(), -1.0f, 1.0f)));
                if (!sensor.calibrated || std::abs(tilt - handTilt) > 12) {
                    rejected.append(tr("IMU%1（%2°）").arg(i).arg(tilt, 0, 'f', 0));
                    continue;
                }
                // With the fingertips raised, gravity in the neutral hand frame
                // projects toward +Y. Match that azimuth for each mounted sensor.
                const auto heading = QQuaternion::fromAxisAndAngle(up,
                    qRadiansToDegrees(std::atan2(tilted.x(), tilted.y())));
                sensor.neutral = (heading * sensor.neutral).normalized();
                sensor.attitude = (QQuaternion::fromAxisAndAngle(1, 0, 0, tilt)
                                   * sensor.neutral).normalized();
                sensor.aligned = true;
                sensor.attitudeReady = true;
                sensor.gravity = samples.accelerationMean.normalized();
                continue;
            }
            const auto measuredUp = samples.accelerationMean.normalized();
            const auto previousUp = sensor.neutral.rotatedVector(measuredUp);
            if (sensor.aligned && previousUp.z() < 0.965926f) {
                rejected.append(tr("IMU%1（与原平放姿势相差超过 15°）").arg(i));
                continue;
            }
            sensor.bias = samples.gyroMean;
            sensor.neutral = sensor.aligned
                ? (QQuaternion::rotationTo(previousUp, up) * sensor.neutral).normalized()
                : QQuaternion::rotationTo(measuredUp, up);
            sensor.attitude = sensor.neutral;
            sensor.calibrated = true;
            sensor.attitudeReady = true;
            sensor.gravity = measuredUp;
            if (sensor.bias.length() > 10)
                largeBias.append(QStringLiteral("IMU%1").arg(i));
        }
#if defined(Q_OS_ANDROID) || defined(Q_OS_WIN)
        if (rejected.size() < qsizetype(m_sensors.size()))
            saveCalibration();
#endif
        if (m_axisCalibration) {
            if (!rejected.isEmpty())
                m_error = tr("本次未更新：%1。手背抬起 %2°，请让手指跟随手掌一起抬起。")
                    .arg(rejected.join(QStringLiteral("、"))).arg(handTilt, 0, 'f', 0);
            return;
        }
        if (!rejected.isEmpty())
            m_error = tr("本次未更新\n%1").arg(rejected.join(u'\n'));
        if (!largeBias.isEmpty()) {
            if (!m_error.isEmpty())
                m_error += u'\n';
            m_error += tr("%1 的静止偏移超过 10 °/s，已应用补偿，请复测。")
                .arg(largeBias.join(QStringLiteral("、")));
        }
    }
}

QString GlovePort::latestAnalysis() const
{
    if (!connected())
        return tr("连接串口后可查看链路诊断。");
    if (m_sync == 0)
        return tr("固件报告双手时钟未同步。确认两只手套已联网并处在同一 Wi-Fi 信道。");
    if (!fresh())
        return tr("等待同步有效的 DATA / FRAME_META 帧。");
    if (m_mask != allChannels)
        return tr("固件有效位显示部分 IMU 缺失，请检查对应通道。");
    if (m_missing || m_dropped)
        return tr("已观察到序号缺口或板端串口丢帧，可对照采样率和上传批次排查。");
    return tr("当前接收有效。到达抖动反映桌面接收间隔的波动，单向时延需要设备与电脑时钟对齐。");
}
