#include "glovewifi.h"

#include <QNetworkDatagram>
#include <QNetworkInterface>
#include <QCoreApplication>
#include <QGuiApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QVersionNumber>
#include <QSettings>
#include <QUuid>
#include <QDateTime>
#include <QRandomGenerator>
#include <QtEndian>
#include <QUrl>
#include <algorithm>
#include <utility>

namespace {
constexpr quint16 previewPort = 48150;
constexpr quint16 buttonPort = 48151;
constexpr int headerBytes = 12;
constexpr int frameBytes = 174;
constexpr int maxPending = 16;
constexpr qint64 framePeriodMicros = 20000;
constexpr int maxPreviousSessions = 8;

// Approximate resting voltage curve for a single 4.2 V Li-ion cell.
bool isPreviewSession(const QByteArray &session)
{
    return session.startsWith("preview-") && session.size() == 16
        && std::all_of(session.cbegin() + 8, session.cend(), [](char c) {
            return (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f');
        });
}
}

GloveWifi::GloveWifi(QObject *parent) : QObject(parent)
{
    m_clock.start();
    QSettings deviceSettings;
    m_glassId = deviceSettings.value("glass/client").toByteArray();
    if (m_glassId.size() != 32) {
        m_glassId = QUuid::createUuid().toByteArray(QUuid::Id128);
        deviceSettings.setValue("glass/client", m_glassId);
    }
    m_glassTimer.setInterval(500);
    connect(&m_glassTimer, &QTimer::timeout, this, [this] { pollGlass(); });
    connect(&m_glassSocket, &QUdpSocket::readyRead, this, [this] {
        while (m_glassSocket.hasPendingDatagrams()) {
            const auto datagram = m_glassSocket.receiveDatagram(1500);
            if (!m_glassTimer.isActive() || datagram.senderPort()!=48152) continue;
            const auto bytes = datagram.data();
            if (m_glassAddress.isNull() && bytes=="glass1!") {
                m_glassAddress=datagram.senderAddress();
                m_glassSeen=m_clock.elapsed();
                pollGlass();
                continue;
            }
            if (m_glassAddress != datagram.senderAddress()) continue;
            if (bytes=="glass1-lock") {
                m_glassPower = {};
                m_glass={{"locked",true},{"pairing",m_pairUntil>m_clock.elapsed()}};
            } else {
                auto obj=QJsonDocument::fromJson(bytes).object();
                if (obj.value("glass").toInt()!=1) continue;
                m_glass=obj.toVariantMap();
                m_glassPower.update(obj.value("mv").toInt(), false);
                m_glass.insert("estimatedCharging", m_glassPower.charging);
                m_glass.insert("online",true);
                m_pairUntil=-1;
            }
            m_glassSeen=m_clock.elapsed();
            emit glassChanged();
        }
    });
    const QSettings settings;
    m_history = settings.value(QStringLiteral("cloud/history")).toList();
    m_linkHistory = settings.value(QStringLiteral("cloud/linkHistory")).toList();
    connect(&m_socket, &QUdpSocket::readyRead, this, &GloveWifi::read);
    m_retry.setSingleShot(true);
    m_retry.setInterval(2000);
    connect(&m_retry, &QTimer::timeout, this, &GloveWifi::refreshListener);
#ifdef Q_OS_WIN
    m_foreground = true;
#else
    m_foreground = QGuiApplication::applicationState() == Qt::ApplicationActive;
    connect(qGuiApp, &QGuiApplication::applicationStateChanged, this, [this](Qt::ApplicationState state) {
        if (state == Qt::ApplicationInactive)
            return; // transient overlays, including permission dialogs
        m_foreground = state == Qt::ApplicationActive;
        refreshListener();
    });
#endif
    connect(qGuiApp, &QCoreApplication::aboutToQuit, this, [this] { setListening(false); });
    connect(&m_socket, &QUdpSocket::stateChanged, this, [this](QAbstractSocket::SocketState state) {
        if (state == QAbstractSocket::UnconnectedState && m_enabled && m_foreground)
            m_retry.start();
    });
    m_refresh.setInterval(200);
    connect(&m_refresh, &QTimer::timeout, this, &GloveWifi::changed);
    m_buttonTimeout.setSingleShot(true);
    connect(&m_buttonTimeout, &QTimer::timeout, this, [this] {
        m_buttonRequest = 0;
        m_buttonStatus = tr("未收到确认，请核对手套状态后再试");
        emit changed();
    });
}

void GloveWifi::watchGlass(bool active)
{
    if (active) {
        if (m_glassSocket.state()!=QAbstractSocket::BoundState &&
            !m_glassSocket.bind(QHostAddress::AnyIPv4, 0)) return;
        m_glassTimer.start();
        pollGlass();
    } else {
        m_glassTimer.stop();
        m_glassSocket.close();
        m_glassAddress.clear();
        m_pairUntil=-1;
        m_glass.clear();
        m_glassPower = {};
        emit glassChanged();
    }
}

void GloveWifi::pollGlass(char op)
{
    if (!m_glassTimer.isActive()) return;
    if (!m_glassAddress.isNull() && m_clock.elapsed()-m_glassSeen>3000) {
        m_glassAddress.clear();
        m_glass.clear();
        m_glassPower = {};
        emit glassChanged();
    }
    if (m_glassAddress.isNull()) {
        const QByteArray probe("glass1?");
        m_glassSocket.writeDatagram(probe,QHostAddress::Broadcast,48152);
        const auto interfaces=QNetworkInterface::allInterfaces();
        for (const auto &iface : interfaces) {
            if (!iface.flags().testFlag(QNetworkInterface::IsUp) ||
                iface.flags().testFlag(QNetworkInterface::IsLoopBack)) continue;
            const auto entries=iface.addressEntries();
            for (const auto &entry : entries)
                if (entry.broadcast().protocol()==QAbstractSocket::IPv4Protocol)
                    m_glassSocket.writeDatagram(probe,entry.broadcast(),48152);
        }
        return;
    }
    if (m_pairUntil>m_clock.elapsed()) op='P';
    m_glassSocket.writeDatagram(QByteArray("glass1:")+m_glassId+":"+op,m_glassAddress,48152);
}

void GloveWifi::pairGlass()
{
    m_pairUntil=m_clock.elapsed()+15000;
    pollGlass();
}

void GloveWifi::pressGlass()
{
    if (m_glass.value("online").toBool() && m_glass.value("remoteKey").toBool())
        pollGlass('K');
}

void GloveWifi::mapGlass(int action)
{
    if (action>=0 && action<=3 && m_glass.value("online").toBool())
        pollGlass(char('0'+action));
}

void GloveWifi::setHand(int index, GlovePort *hand)
{
    if (m_hands[index] == hand)
        return;
    if (m_hands[index])
        m_hands[index]->setWifiActive(false);
    m_hands[index] = hand;
    if (hand)
        hand->setWifiActive(listening());
    emit changed();
}

void GloveWifi::toggle()
{
    setListening(!m_enabled);
}

void GloveWifi::setListening(bool enabled)
{
    m_enabled = enabled;
    refreshListener();
}

void GloveWifi::refreshListener()
{
    m_retry.stop();
    if (m_enabled && m_foreground && listening())
        return;
    m_refresh.stop();
    m_buttonTimeout.stop();
    m_buttonRequest = 0;
    m_buttonStatus.clear();
    m_error.clear();
    m_socket.abort();
    m_cloudSeen = -1;
    m_pending = {};
    m_addresses = {};
    m_sessions = {};
    m_volumeAt=-1;
    m_previousSessions = {};
    m_lastSeen = {{-1, -1}};
    m_batterySeen = {{-1, -1}};
    m_lastPair = m_lastSlot = -1;
    m_pairs = 0;
    if (m_enabled && m_foreground) {
        if (m_socket.bind(QHostAddress::AnyIPv4, previewPort, QAbstractSocket::DontShareAddress)) {
            m_retry.stop();
            m_refresh.start();
        } else {
            m_error = m_socket.error() == QAbstractSocket::AddressInUseError
                ? tr("UDP %1 已被占用，请关闭其他接收程序。每 2 秒自动重试。").arg(previewPort)
                : tr("无法监听 UDP %1（%2），每 2 秒自动重试。").arg(previewPort).arg(m_socket.errorString());
            m_socket.abort();
            m_retry.start();
        }
    }
    for (auto &hand : m_hands) {
        if (hand)
            hand->setWifiActive(listening());
    }
    emit changed();
}

QString GloveWifi::appVersion() const
{
    return QStringLiteral(GLOVE_ANDROID_VERSION);
}

void GloveWifi::cardDragFeedback() const
{
#ifdef Q_OS_ANDROID
    const auto context = QNativeInterface::QAndroidApplication::context();
    QJniObject::callStaticMethod<void>("org/example/handpose/GloveActivity",
                                      "cardDragFeedback", "(Landroid/content/Context;)V",
                                      context.object());
#endif
}

void GloveWifi::checkUpdate(bool automatic)
{
#ifdef Q_OS_ANDROID
    if (m_checkingUpdate)
        return;
    m_checkingUpdate = true;
    m_updateStatus = tr("正在检查更新…");
    emit changed();
    if (!m_updateBridge.isValid()) {
        const auto context = QNativeInterface::QAndroidApplication::context();
        m_updateBridge = QJniObject("org/example/handpose/GloveProvisioning",
                                   "(Landroid/content/Context;)V", context.object());
    }
    if (!m_updateBridge.isValid()) {
        m_checkingUpdate = false;
        m_updateStatus = tr("无法启动更新检查");
        emit changed();
        return;
    }
    m_updateBridge.callMethod<void>("requestRelease");
    m_updatePoll.disconnect(this);
    connect(&m_updatePoll, &QTimer::timeout, this, [this, automatic] {
        const auto result = m_updateBridge.callObjectMethod("releaseResult", "()Ljava/lang/String;").toString();
        if (result.isEmpty())
            return;
        m_updatePoll.stop();
        const auto release = QJsonDocument::fromJson(result.toUtf8()).object();
        m_checkingUpdate = false;
        m_updateUrl.clear();
        QString tag = release.value(QStringLiteral("tag_name")).toString();
        if (tag.startsWith(u'v'))
            tag.remove(0, 1);
        const auto version = QVersionNumber::fromString(tag);
        if (result == QStringLiteral("404"))
            m_updateStatus = tr("暂未发布更新");
        else if (version.isNull())
            m_updateStatus = tr("更新检查失败，请检查网络");
        else if (version <= QVersionNumber::fromString(appVersion()))
            m_updateStatus = tr("已是最新版本");
        else {
            // Gitee and GitHub both report the asset's direct link as browser_download_url.
            for (const auto &asset : release.value(QStringLiteral("assets")).toArray()) {
                const auto object = asset.toObject();
                if (object.value(QStringLiteral("name")).toString() == QStringLiteral("GloveWifi-Android-arm64.apk")) {
                    const QUrl url(object.value(QStringLiteral("browser_download_url")).toString());
                    if (url.isValid() && url.scheme() == QStringLiteral("https"))
                        m_updateUrl = url.toString();
                    break;
                }
            }
            m_updateStatus = m_updateUrl.isEmpty() ? tr("新版尚未上传安装包") : tr("发现新版本 %1").arg(tag);
        }
        emit changed();
        if (automatic && !m_updateUrl.isEmpty())
            emit updateAvailable();
    });
    m_updatePoll.start(300);
#else
    Q_UNUSED(automatic)
#endif
}

QVariantMap GloveWifi::cloud() const
{
    auto state = m_cloud;
    const bool fresh = listening() && m_cloudSeen >= 0 && m_clock.elapsed() - m_cloudSeen < 6500;
    state.insert(QStringLiteral("fresh"), fresh);
    return state;
}

void GloveWifi::controlCapture(bool start)
{
    const auto state = cloud();
    const auto session = state.value(QStringLiteral("session")).toByteArray();
    bool valid = false;
    session.toULongLong(&valid, 16);
    if (!valid || session.size() != 16)
        return;
    sendButtonCommand(QByteArray("capture ") + (start ? "1 " : "0 ") + session);
}

void GloveWifi::saveButtonMapping(int gpio4, int gpio5, int gpio6)
{
    for (int action : {gpio4, gpio5, gpio6}) {
        if (action < 0 || action > (m_cloud.value("button_version").toInt() >= 2 ? 3 : 2))
            return;
    }
    sendButtonCommand("mapping " + QByteArray::number(gpio4) + ' ' + QByteArray::number(gpio5)
                      + ' ' + QByteArray::number(gpio6));
}

void GloveWifi::sendButtonCommand(const QByteArray &command)
{
    if (buttonPending() || !cloud().value(QStringLiteral("fresh")).toBool()
        || !m_cloud.contains(QStringLiteral("buttons"))) {
        return;
    }
    quint32 request;
    do {
        request = QRandomGenerator::global()->generate();
    } while (!request || request == m_cloud.value(QStringLiteral("button_ack")).toUInt());
    const auto packet = "GCT1 " + QByteArray::number(request, 16) + ' ' + command;
    if (m_socket.writeDatagram(packet, QHostAddress(m_addresses[0]), buttonPort) == packet.size()) {
        m_buttonRequest = request;
        m_buttonTimeout.start(4500);
        m_buttonStatus = tr("等待左手确认…");
    } else {
        m_buttonStatus = tr("发送失败，请检查手机热点");
    }
    emit changed();
}

void GloveWifi::readCloud(const QByteArray &payload, const QString &address)
{
    if (address != m_addresses[0] || payload.size() > 1300)
        return;
    const auto event = QJsonDocument::fromJson(payload).object().toVariantMap();
    if (!event.contains(QStringLiteral("ready")) || !event.contains(QStringLiteral("phase")))
        return;
    m_cloudSeen = m_clock.elapsed();
    if (buttonPending() && event.value(QStringLiteral("button_ack")).toUInt() == m_buttonRequest) {
        m_buttonTimeout.stop();
        m_buttonRequest = 0;
        const auto result = event.value(QStringLiteral("button_result")).toString();
        if (result == QStringLiteral("ok"))
            m_buttonStatus = tr("左手已确认");
        else if (result == QStringLiteral("changed"))
            m_buttonStatus = tr("手套状态已变化，请确认后再试");
        else if (result == QStringLiteral("storage"))
            m_buttonStatus = tr("手套未能保存按键映射");
        else
            m_buttonStatus = tr("左手未执行，请查看采集分析");
    }
    const auto session = event.value(QStringLiteral("session")).toString();
    auto result = event.value(QStringLiteral("result")).toMap();
#ifdef Q_OS_WIN
    if (!session.isEmpty() && (!result.contains("session") || result.value("session") == session)) {
        for (auto it = event.cbegin(); it != event.cend(); ++it)
            if (it.key().endsWith("_ms") || it.key() == "frames_left" || it.key() == "frames_right")
                if (!result.contains(it.key())) result.insert(it.key(), it.value());
        result.insert("session", session);
        result.insert("phase", event.value("phase"));
        if (!event.value("error").toString().isEmpty()) result.insert("error", event.value("error"));
        if (event != m_cloud) emit modelReport(result);
    }
#endif
    bool newTranslation = false;
    bool historyUpdated = false;
    if (!session.isEmpty() && !result.isEmpty()
        && (!result.contains("session") || result.value("session") == session)) {
        result.insert(QStringLiteral("session"), session);
        auto previous = std::find_if(m_history.begin(), m_history.end(), [&session](const QVariant &item) {
            return item.toMap().value(QStringLiteral("session")).toString() == session;
        });
        if (previous == m_history.end() && !result.value("text").toString().trimmed().isEmpty()) {
            result.insert(QStringLiteral("received"), QDateTime::currentDateTime().toString(QStringLiteral("yyyy-MM-dd HH:mm:ss")));
            m_history.prepend(result);
            newTranslation = true;
        } else if (previous != m_history.end()) {
            // Playback measurements may arrive after the text for this session.
            auto saved = previous->toMap();
            auto timing = saved.value("timing").toMap();
            const auto update = result.value("timing").toMap();
            for (auto it = update.cbegin(); it != update.cend(); ++it) {
                if (it.value().toDouble() >= 0 && !it.value().isNull())
                    timing.insert(it.key(), it.value());
            }
            if (!timing.isEmpty()) saved.insert("timing", timing);
            for (const auto &key : {"latency_ms", "selected_words", "word_confidences", "word_alternatives", "voice_name", "source"}) {
                if (result.contains(key) && !result.value(key).isNull() && !saved.contains(key))
                    saved.insert(key, result.value(key));
            }
            if (saved != previous->toMap()) {
                *previous = saved;
                historyUpdated = true;
            }
        }
        if (newTranslation || historyUpdated)
            QSettings().setValue(QStringLiteral("cloud/history"), m_history);
    }
    const auto phase = event.value(QStringLiteral("phase"));
    const auto ready = event.value(QStringLiteral("ready"));
    const auto error = event.value(QStringLiteral("error"));
    if (session != m_cloud.value(QStringLiteral("session")).toString()
        || phase != m_cloud.value(QStringLiteral("phase"))
        || ready != m_cloud.value(QStringLiteral("ready"))
        || error != m_cloud.value(QStringLiteral("error")) || newTranslation) {
        QVariantMap entry{{QStringLiteral("received"), QDateTime::currentDateTime().toString(QStringLiteral("yyyy-MM-dd HH:mm:ss"))},
                          {QStringLiteral("session"), session}, {QStringLiteral("phase"), phase},
                          {QStringLiteral("ready"), ready}, {QStringLiteral("error"), error}};
        if (newTranslation && result.contains(QStringLiteral("latency_ms")))
            entry.insert(QStringLiteral("latency_ms"), result.value(QStringLiteral("latency_ms")));
        m_linkHistory.prepend(entry);
        QSettings().setValue(QStringLiteral("cloud/linkHistory"), m_linkHistory);
        emit linkHistoryChanged();
    }
    if (newTranslation || historyUpdated)
        emit historyChanged();
    if (m_cloud != event) {
        m_cloud = event;
        emit changed();
    }
}

QVariantMap GloveWifi::status() const
{
    const auto now = m_clock.elapsed();
    const auto recent = [this, now](qint64 time) {
        return listening() && time >= 0 && now - time < 1200;
    };
    const auto battery = [&](int hand) {
        const bool fresh = recent(m_lastSeen[hand]) && m_batterySeen[hand] >= 0
                           && now - m_batterySeen[hand] < 4000;
        const auto reading = fresh ? m_power[hand] : BatteryReading{};
        return QVariantMap{{QStringLiteral("mv"), reading.mv},
                           {QStringLiteral("percent"), reading.percent},
                           {QStringLiteral("estimatedCharging"), reading.charging}};
    };
    return {{QStringLiteral("leftBattery"), battery(0)},
            {QStringLiteral("rightBattery"), battery(1)},
            {QStringLiteral("leftSeen"), recent(m_lastSeen[0])},
            {QStringLiteral("rightSeen"), recent(m_lastSeen[1])},
            {QStringLiteral("leftAddress"), m_addresses[0]},
            {QStringLiteral("rightAddress"), m_addresses[1]},
            {QStringLiteral("paired"), recent(m_lastPair)},
            {QStringLiteral("pairs"), m_pairs},
            {QStringLiteral("error"), m_error}};
}

void GloveWifi::read()
{
    while (m_socket.hasPendingDatagrams()) {
        const auto datagram = m_socket.receiveDatagram(1400);
        const auto data = datagram.data();
        if (data.startsWith("GVL1")) {
            if(data.size()!=21 || quint8(data[20])>100 || data.mid(4,16)!=m_sessions[0]
               || datagram.senderAddress().toString()!=m_addresses[0] || datagram.senderPort()<=0) continue;
            m_volumePort=datagram.senderPort();
            m_volumeAt=m_clock.elapsed();
            m_volume=quint8(data[20]);
            emit changed();
            continue;
        }
        if (data.startsWith("GBV1")) {
            if (data.size() != 23) continue;
            const int hand = quint8(data[4]);
            if (hand > 1 || m_sessions[hand] != data.mid(5, 16)
                || m_addresses[hand] != datagram.senderAddress().toString()) continue;
            if (m_batterySeen[hand] < 0 || m_clock.elapsed() - m_batterySeen[hand] >= 4000)
                m_power[hand] = {};
            m_power[hand].update(qFromLittleEndian<quint16>(data.constData() + 21));
            m_batterySeen[hand] = m_clock.elapsed();
            continue;
        }
        if (data.startsWith("GCL1")) {
            readCloud(data.mid(4), datagram.senderAddress().toString());
            continue;
        }
        if (data.size() < headerBytes + frameBytes || !data.startsWith("GIM1")
            || data[4] != 1 || (data[5] != 0 && data[5] != 1)
            || qFromLittleEndian<quint16>(data.constData() + 8) != 1
            || qFromLittleEndian<quint16>(data.constData() + 10) != 0) {
            continue;
        }
        const int hand = data[5];
        const int sessionBytes = quint8(data[6]);
        const int deviceBytes = quint8(data[7]);
        const int offset = headerBytes + sessionBytes + deviceBytes;
        if (deviceBytes < 1 || deviceBytes > 80 || data.size() != offset + frameBytes)
            continue;
        const auto session = data.mid(headerBytes, sessionBytes);
        if (!isPreviewSession(session))
            continue;
        const auto device = data.mid(headerBytes + sessionBytes, deviceBytes);
        if (device != (hand == 0 ? "glove-left-test-001" : "glove-right-test-001"))
            continue;
        const auto *wire = data.constData() + offset;
        const auto sourceTime = qFromLittleEndian<qint64>(wire + 4);
        const auto slot = qFromLittleEndian<qint64>(wire + 20);
        const auto flags = qFromLittleEndian<quint16>(wire + 28);
        const auto mask = qFromLittleEndian<quint16>(wire + 30);
        const auto mag = qFromLittleEndian<quint16>(wire + 32);
        if (sourceTime < 0 || flags > 1 || (flags == 1 && (slot < 0 || slot % framePeriodMicros))
            || (mask & ~0x7ff) || (mag & ~0x400)
            || qFromLittleEndian<quint16>(wire + 34)) {
            continue;
        }
        if (m_sessions[hand] != session) {
            auto &previous = m_previousSessions[hand];
            if (previous.contains(session))
                continue;
            if (!m_sessions[hand].isEmpty()) {
                previous.append(m_sessions[hand]);
                if (previous.size() > maxPreviousSessions)
                    previous.removeFirst();
                m_pending[hand].clear();
                if (hand == 0) {
                    // The left glove owns the clock. The right can keep its boot ID across this restart.
                    m_pending[1].clear();
                    m_lastSlot = m_lastPair = -1;
                }
            }
            m_batterySeen[hand] = -1;
            if(hand==0) m_volumeAt=-1;
            m_sessions[hand] = session;
        }
        m_lastSeen[hand] = m_clock.elapsed();
        m_addresses[hand] = datagram.senderAddress().toString();
        std::array<int, 69> raw;
        for (size_t i = 0; i < raw.size(); ++i)
            raw[i] = qFromLittleEndian<qint16>(wire + 36 + 2 * i);
        if (m_hands[hand])
            m_hands[hand]->ingestWifiFrame(raw, sourceTime, qFromLittleEndian<quint32>(wire),
                                           mask, mag != 0, flags == 1, session);
        if (flags != 1) {
            m_pending[hand].clear();
            continue;
        }
        if (slot <= m_lastSlot)
            continue;

        m_pending[hand].insert(slot, true);
        if (m_pending[1 - hand].contains(slot)) {
            for (int i = 0; i < 2; ++i) {
                while (!m_pending[i].isEmpty() && m_pending[i].firstKey() <= slot)
                    m_pending[i].erase(m_pending[i].begin());
            }
            m_lastSlot = slot;
            m_lastPair = m_clock.elapsed();
            ++m_pairs;
        }
        while (m_pending[hand].size() > maxPending)
            m_pending[hand].erase(m_pending[hand].begin());
    }
}

void GloveWifi::setSpeakerVolume(int percent)
{
    if(speakerVolume()<0 || percent<0 || percent>100 || m_sessions[0].size()!=16 || !listening()) return;
    const QByteArray packet=QByteArray("GVS1")+m_sessions[0]+char(percent);
    m_socket.writeDatagram(packet,QHostAddress(m_addresses[0]),m_volumePort);
}

void GloveWifi::localSpeech(int command)
{
    if (speakerVolume()<0 || command<0 || command>9 || m_sessions[0].size()!=16) return;
    m_socket.writeDatagram(QByteArray("GVP1")+m_sessions[0]+char(command),QHostAddress(m_addresses[0]),m_volumePort);
}

void GloveWifi::setVoice(int voice)
{
    if (speakerVolume()<0 || voice<0 || voice>1 || m_sessions[0].size()!=16) return;
    m_socket.writeDatagram(QByteArray("GVT1")+m_sessions[0]+char(voice),QHostAddress(m_addresses[0]),m_volumePort);
}
void GloveWifi::pressDemoKey(int key)
{
    if (speakerVolume()<0 || key<4 || key>6 || m_sessions[0].size()!=16) return;
    m_socket.writeDatagram(QByteArray("GVK1")+m_sessions[0]+char(key),QHostAddress(m_addresses[0]),m_volumePort);
}
