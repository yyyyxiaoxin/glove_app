#pragma once
#include "batteryreading.h"

#include "gloveport.h"
#include <QMap>
#include <QPointer>
#include <QUdpSocket>
#ifdef Q_OS_ANDROID
#include <QJniObject>
#endif

class GloveWifi : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(GlovePort *left READ left WRITE setLeft NOTIFY changed)
    Q_PROPERTY(GlovePort *right READ right WRITE setRight NOTIFY changed)
    Q_PROPERTY(QVariantMap glassState MEMBER m_glass NOTIFY glassChanged)
    Q_PROPERTY(bool receptionEnabled READ receptionEnabled NOTIFY changed)
    Q_PROPERTY(bool listening READ listening NOTIFY changed)
    Q_PROPERTY(QVariantMap status READ status NOTIFY changed)
    Q_PROPERTY(QString appVersion READ appVersion CONSTANT)
    Q_PROPERTY(QString updateStatus MEMBER m_updateStatus NOTIFY changed)
    Q_PROPERTY(QString updateUrl MEMBER m_updateUrl NOTIFY changed)
    Q_PROPERTY(bool checkingUpdate MEMBER m_checkingUpdate NOTIFY changed)
    Q_PROPERTY(QVariantMap cloud READ cloud NOTIFY changed)
    Q_PROPERTY(QVariantList history MEMBER m_history NOTIFY historyChanged)
    Q_PROPERTY(QVariantList linkHistory MEMBER m_linkHistory NOTIFY linkHistoryChanged)
    Q_PROPERTY(int speakerVolume READ speakerVolume NOTIFY changed)
    Q_PROPERTY(bool buttonPending READ buttonPending NOTIFY changed)
    Q_PROPERTY(QString buttonStatus READ buttonStatus NOTIFY changed)

public:
    explicit GloveWifi(QObject *parent = nullptr);
    GlovePort *left() const { return m_hands[0]; }
    GlovePort *right() const { return m_hands[1]; }
    void setLeft(GlovePort *hand) { setHand(0, hand); }
    void setRight(GlovePort *hand) { setHand(1, hand); }
    bool receptionEnabled() const { return m_enabled; }
    bool listening() const { return m_socket.state() == QAbstractSocket::BoundState; }
    QVariantMap status() const;
    Q_INVOKABLE void toggle();
    Q_INVOKABLE void watchGlass(bool active);
    Q_INVOKABLE void pairGlass();
    Q_INVOKABLE void pressGlass();
    Q_INVOKABLE void mapGlass(int action);
    Q_INVOKABLE void setListening(bool enabled);
    QString appVersion() const;
    QVariantMap cloud() const;
    int speakerVolume() const { return m_volumeAt>=0 && m_clock.elapsed()-m_volumeAt<3500 ? m_volume : -1; }
    Q_INVOKABLE void localSpeech(int command);
    Q_INVOKABLE void setVoice(int voice);
    Q_INVOKABLE void pressDemoKey(int key);
    Q_INVOKABLE void setSpeakerVolume(int percent);
    bool buttonPending() const { return m_buttonRequest != 0; }
    QString buttonStatus() const { return m_buttonStatus; }
    Q_INVOKABLE void controlCapture(bool start);
    Q_INVOKABLE void saveButtonMapping(int gpio4, int gpio5, int gpio6);
    Q_INVOKABLE void checkUpdate(bool automatic = false);
    Q_INVOKABLE void cardDragFeedback() const;

signals:
    void changed();
    void glassChanged();
    void historyChanged();
    void modelReport(const QVariantMap &report);
    void linkHistoryChanged();
    void updateAvailable();

private:
    void read();
    void readCloud(const QByteArray &payload, const QString &address);
    void sendButtonCommand(const QByteArray &command);
    void setHand(int index, GlovePort *hand);
    QUdpSocket m_glassSocket;
    QTimer m_glassTimer;
    QVariantMap m_glass;
    QHostAddress m_glassAddress;
    QByteArray m_glassId;
    qint64 m_glassSeen = -1, m_pairUntil = -1;
    void pollGlass(char op = '?');
    void refreshListener();
    bool m_enabled = false;
    bool m_foreground = false;
    QTimer m_retry;
    QUdpSocket m_socket;
    std::array<QPointer<GlovePort>, 2> m_hands;
    std::array<QMap<qint64, bool>, 2> m_pending;
    std::array<QByteArray, 2> m_sessions;
    std::array<QList<QByteArray>, 2> m_previousSessions;
    std::array<qint64, 2> m_lastSeen{{-1, -1}};
    std::array<QString, 2> m_addresses;
    std::array<qint64, 2> m_batterySeen{{-1, -1}};
    std::array<BatteryReading, 2> m_power{};
    BatteryReading m_glassPower;
    int m_volume=-1;
    qint64 m_volumeAt=-1;
    quint16 m_volumePort=0;
    QElapsedTimer m_clock;
    QTimer m_refresh;
    qint64 m_lastPair = -1, m_lastSlot = -1;
    quint64 m_pairs = 0;
    QString m_error;
#ifdef Q_OS_ANDROID
    QJniObject m_updateBridge;
#endif
    QTimer m_updatePoll;
    QString m_updateStatus, m_updateUrl;
    bool m_checkingUpdate = false;
    QVariantMap m_cloud;
    QVariantList m_history;
    QVariantList m_linkHistory;
    qint64 m_cloudSeen = -1;
    QTimer m_buttonTimeout;
    quint32 m_buttonRequest = 0;
    QString m_buttonStatus;
};
