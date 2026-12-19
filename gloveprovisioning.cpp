#include "gloveprovisioning.h"

#include <QCoreApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <algorithm>

GloveProvisioning::GloveProvisioning(QObject *parent) : QObject(parent)
{
    m_status[2] = tr("尚未配网");
    m_status[0] = m_status[1] = tr("未配网");
    const auto context = QNativeInterface::QAndroidApplication::context();
    m_bridge = QJniObject("org/example/handpose/GloveProvisioning",
                          "(Landroid/content/Context;)V", context.object());
    m_poll.setInterval(200);
    connect(&m_poll, &QTimer::timeout, this, &GloveProvisioning::refresh);
}

bool GloveProvisioning::start(const QString &hand, const QString &ssid, const QString &password, bool remember)
{
    return begin(hand, ssid, password, remember, false);
}

bool GloveProvisioning::scan(const QString &hand)
{
    return begin(hand, {}, {}, false, true);
}

QString GloveProvisioning::savedPassword(const QString &ssid) const
{
    return m_bridge.isValid() ? m_bridge.callObjectMethod("savedPassword", "(Ljava/lang/String;)Ljava/lang/String;",
                                                          QJniObject::fromString(ssid).object()).toString() : QString();
}

void GloveProvisioning::forgetPassword(const QString &ssid)
{
    if (m_bridge.isValid())
        m_bridge.callMethod<void>("forgetPassword", "(Ljava/lang/String;)V", QJniObject::fromString(ssid).object());
}

bool GloveProvisioning::begin(const QString &hand, const QString &ssid, const QString &password, bool remember, bool scan)
{
    if (m_busy)
        return false;
    if ((!scan && ssid.isEmpty()) || ssid.toUtf8().size() > 32 || ssid.contains(QChar::Null)) {
        m_message = tr("热点名称须为 1–32 个 UTF-8 字节");
    } else if (const auto length = password.toUtf8().size();
               password.contains(QChar::Null) || (length != 0 && (length < 8 || length > 63))) {
        m_message = tr("热点密码须为 8–63 个 UTF-8 字节，开放网络留空");
    } else if (!m_bridge.isValid()) {
        m_message = tr("无法初始化 Android 蓝牙");
    } else {
        m_hand = hand == QStringLiteral("glass") ? 2 : hand == QStringLiteral("right") ? 1 : 0;
        m_networks.clear();
        const auto name = QJniObject::fromString(m_hand == 2 ? QStringLiteral("BLUFI-Glass") : m_hand ? QStringLiteral("BLUFI-Right")
                                                       : QStringLiteral("BLUFI-Left"));
        const auto network = QJniObject::fromString(ssid);
        const auto secret = QJniObject::fromString(password);
        m_bridge.callMethod<void>("start", "(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Z)V",
                                  name.object(), network.object(), secret.object(), jboolean(remember));
        m_poll.start();
        refresh();
        return true;
    }
    emit changed();
    return false;
}

void GloveProvisioning::cancel()
{
    if (m_busy && !m_waitingPermission)
        m_bridge.callMethod<void>("cancel");
}

void GloveProvisioning::openPermissionSettings()
{
    if (m_bridge.isValid() && m_permissionSettingsAvailable && !m_busy)
        m_bridge.callMethod<void>("openPermissionSettings");
}

void GloveProvisioning::update(const QString &message, bool busy)
{
    if (m_busy == busy && m_message == message && m_status[m_hand] == message)
        return;
    m_busy = busy;
    m_message = m_status[m_hand] = message;
    emit changed();
}

void GloveProvisioning::refresh()
{
    const auto state = m_bridge.callObjectMethod("state", "()Ljava/lang/String;").toString();
    m_waitingPermission = state == QStringLiteral("requesting-permission");
    m_permissionSettingsAvailable = state == QStringLiteral("permission") || state == QStringLiteral("location-off");
    if (m_waitingPermission) {
        return update(m_bridge.callMethod<jboolean>("usesNearbyPermission")
                          ? tr("请在系统弹窗中允许附近设备")
                          : tr("请在系统弹窗中允许位置权限"), true);
    }
    if (state == QStringLiteral("scanning"))
        return update(tr("正在扫描设备"), true);
    if (state == QStringLiteral("connecting"))
        return update(tr("正在连接蓝牙"), true);
    if (state == QStringLiteral("security"))
        return update(tr("正在协商加密"), true);
    if (state == QStringLiteral("sending"))
        return update(tr("正在发送热点配置"), true);
    if (state == QStringLiteral("joining"))
        return update(tr("等待设备连接热点"), true);
    if (state == QStringLiteral("wifi-scan"))
        return update(tr("设备正在扫描 Wi-Fi"), true);

    m_poll.stop();
    if (state == QStringLiteral("wifi-results")) {
        m_networks = QJsonDocument::fromJson(m_bridge.callObjectMethod("networks", "()Ljava/lang/String;")
                                                .toString().toUtf8()).array().toVariantList();
        std::sort(m_networks.begin(), m_networks.end(), [](const QVariant &a, const QVariant &b) {
            return a.toMap().value(QStringLiteral("rssi")).toInt() > b.toMap().value(QStringLiteral("rssi")).toInt();
        });
        update(m_networks.isEmpty() ? tr("未发现 Wi-Fi，可手动输入") : tr("请选择 Wi-Fi"), false);
    } else if (state == QStringLiteral("wifi-scan-failed"))
        update(tr("设备扫描 Wi-Fi 失败，可点「手动输入」连接新手机的 2.4 GHz 热点"), false);
    else if (state == QStringLiteral("success"))
        update(tr("配网成功，设备已获得 IP"), false);
    else if (state == QStringLiteral("success-save-error"))
        update(tr("配网成功，密码保存失败"), false);
    else if (state == QStringLiteral("idle"))
        update(tr("配网已取消"), false);
    else if (state == QStringLiteral("bluetooth-off"))
        update(tr("请开启手机蓝牙"), false);
    else if (state == QStringLiteral("timeout"))
        update(tr("配网超时，请检查设备、热点名称和密码"), false);
    else if (state == QStringLiteral("permission"))
        update(m_bridge.callMethod<jboolean>("usesNearbyPermission")
                   ? tr("请在应用权限中允许附近设备，再点扫描")
                   : tr("请在应用权限中允许位置信息，再点扫描"), false);
    else if (state == QStringLiteral("permission-unavailable"))
        update(tr("暂时无法打开授权窗口，请返回应用后重试"), false);
    else if (state == QStringLiteral("location-off"))
        update(tr("此 Android 版本需要开启系统定位才能扫描设备"), false);
    else if (state == QStringLiteral("disconnected"))
        update(tr("设备蓝牙已断开"), false);
    else
        update(tr("配网失败 (%1)").arg(state), false);
}
