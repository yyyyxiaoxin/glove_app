#pragma once

#include <QElapsedTimer>
#include <QQuaternion>
#ifdef Q_OS_WIN
#include <QSerialPort>
#endif
#include <QTimer>
#include <QVariant>
#include <QVector3D>
#include <QtQml/qqmlregistration.h>
#include <array>

class GlovePort : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString portName MEMBER m_portName NOTIFY changed)
    Q_PROPERTY(QString role MEMBER m_role NOTIFY changed)
    Q_PROPERTY(bool connected READ connected NOTIFY changed)
    Q_PROPERTY(QVariantMap status READ status NOTIFY changed)
    Q_PROPERTY(QVariantList rotations READ rotations NOTIFY changed)
    Q_PROPERTY(QVariantList readings READ readings NOTIFY changed)
    Q_PROPERTY(QQuaternion wristTilt READ wristTilt NOTIFY changed)
    Q_PROPERTY(QVariantList alignedGravity READ alignedGravity NOTIFY changed)

public:
    explicit GlovePort(QObject *parent = nullptr);
    bool connected() const;
    QVariantMap status() const;
    QVariantList rotations() const;
    QVariantList readings() const;
    QQuaternion wristTilt() const;
    QVariantList alignedGravity() const;
    Q_INVOKABLE void toggle();
    Q_INVOKABLE void calibrate();
    Q_INVOKABLE void calibrateAxes();
    Q_INVOKABLE void capture();
    Q_INVOKABLE QString latestAnalysis() const;
#if defined(Q_OS_ANDROID) || defined(Q_OS_WIN)
    void setWifiActive(bool active);
    void ingestWifiFrame(const std::array<int, 69> &raw, qint64 scheduled, quint32 sequence,
                         int valid, bool mag, bool synced, const QByteArray &session);
#endif

signals:
    void changed();
    void eventReceived(const QString &type, const QVariantMap &fields);

private:
    struct Sensor {
        QQuaternion attitude, neutral;
        QVector3D bias, gravity;
        bool calibrated = false;
        bool aligned = false;
        bool attitudeReady = false;
    };

    struct StationarySamples {
        QVector3D accelerationMean, gyroMean;
        double accelerationM2 = 0, gyroM2 = 0;
        double accelerationMagnitudeSum = 0;
        int validSamples = 0;
        int samples = 0;

        void add(const QVector3D &acceleration, const QVector3D &gyro);
        bool stable(int minimumSamples) const;
        QString rejectionReason(int minimumSamples) const;
    };

    void reset();
#if defined(Q_OS_ANDROID) || defined(Q_OS_WIN)
    void restoreCalibration();
    void saveCalibration() const;
#endif
#ifdef Q_OS_WIN
    void read();
    void parseLine(QByteArray line);
#endif
    void applyFrame(qint64 scheduled, quint32 sequence, int mask, bool mag, int dropped);
    bool fresh() const;

#ifdef Q_OS_WIN
    QSerialPort m_port;
    QString m_speechSession;
#endif
#if defined(Q_OS_ANDROID) || defined(Q_OS_WIN)
    bool m_wifiActive = false;
    QByteArray m_wifiSession;
#endif
    QTimer m_refresh;
    QElapsedTimer m_clock;
    QByteArray m_buffer;
    std::array<int, 69> m_pendingRaw{};
    std::array<int, 69> m_raw{};
    std::array<Sensor, 11> m_sensors{};
    std::array<StationarySamples, 11> m_stationary{};
    QString m_portName, m_role, m_error, m_capture = QStringLiteral("等待固件状态");
    QString m_wifi = QStringLiteral("未收到日志"), m_ble = QStringLiteral("未收到日志");
    qint64 m_lastReceipt = -1, m_lastScheduled = -1, m_pendingTime = -1, m_healthAt = -1;
    qint64 m_rateEpoch = 0;
    int m_rateFrames = 0, m_mask = -1, m_healthMask = -1, m_dropped = 0;
    int m_frames = 0, m_missing = 0, m_calibrationFrames = 0, m_sync = -1;
    quint32 m_sequence = 0;
    double m_rate = 0, m_jitter = 0;
    bool m_mag = false;
    bool m_axisCalibration = false;
};
