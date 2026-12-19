#pragma once

#include <QJniObject>
#include <QObject>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

class GloveProvisioning : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool busy READ busy NOTIFY changed)
    Q_PROPERTY(QString message READ message NOTIFY changed)
    Q_PROPERTY(QString glassStatus READ glassStatus NOTIFY changed)
    Q_PROPERTY(bool glassTarget READ glassTarget NOTIFY changed)
    Q_PROPERTY(QString leftStatus READ leftStatus NOTIFY changed)
    Q_PROPERTY(QString rightStatus READ rightStatus NOTIFY changed)
    Q_PROPERTY(QVariantList networks READ networks NOTIFY changed)
    Q_PROPERTY(bool permissionSettingsAvailable READ permissionSettingsAvailable NOTIFY changed)

public:
    explicit GloveProvisioning(QObject *parent = nullptr);
    bool busy() const { return m_busy; }
    QString message() const { return m_message; }
    QString glassStatus() const { return m_status[2]; }
    bool glassTarget() const { return m_hand == 2; }
    QString leftStatus() const { return m_status[0]; }
    QString rightStatus() const { return m_status[1]; }
    QVariantList networks() const { return m_networks; }
    bool permissionSettingsAvailable() const { return m_permissionSettingsAvailable; }
    Q_INVOKABLE bool start(const QString &hand, const QString &ssid, const QString &password, bool remember);
    Q_INVOKABLE bool scan(const QString &hand);
    Q_INVOKABLE QString savedPassword(const QString &ssid) const;
    Q_INVOKABLE void forgetPassword(const QString &ssid);
    Q_INVOKABLE void cancel();
    Q_INVOKABLE void openPermissionSettings();

signals:
    void changed();

private:
    bool begin(const QString &hand, const QString &ssid, const QString &password, bool remember, bool scan);
    void refresh();
    void update(const QString &message, bool busy);
    QJniObject m_bridge;
    QTimer m_poll;
    QString m_message;
    QString m_status[3];
    QVariantList m_networks;
    int m_hand = 0;
    bool m_busy = false;
    bool m_waitingPermission = false;
    bool m_permissionSettingsAvailable = false;
};
