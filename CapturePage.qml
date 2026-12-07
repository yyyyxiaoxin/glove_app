pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ColumnLayout {
    id: page
    required property GloveWifi wifi
    readonly property var cloud: wifi.cloud
    readonly property var result: cloud.result || ({})
    readonly property string captureKeys: cloud.buttons === undefined ? "GPIO4"
        : cloud.buttons.map((action, index) => action === 1 ? "GPIO" + (index + 4) : "")
                       .filter(key => key.length > 0).join(" / ")
    spacing: 12

    GloveCard {
        title: !page.cloud.fresh ? qsTr("等待左手上报云端状态")
             : page.cloud.ready ? qsTr("大模型在线") : qsTr("大模型暂未就绪")
        accent: page.cloud.fresh && page.cloud.ready ? "#167768" : "#ae7330"
        Layout.fillWidth: true
        Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: !page.cloud.fresh ? qsTr("请确认左手已连接热点，并使用支持云端状态的新固件。")
                : page.cloud.phase === "recording"
                    ? (page.captureKeys ? qsTr("正在采集 · 再按一次左手 %1 结束").arg(page.captureKeys)
                                        : qsTr("正在采集 · 可在设备页终止"))
                : page.cloud.phase === "draining" ? qsTr("正在上传并等待翻译")
                : page.cloud.phase === "playing" ? qsTr("已收到翻译 · 手套正在播报")
                : page.cloud.busy ? qsTr("正在处理本次采集")
                : page.cloud.phase === "error" ? qsTr("本次处理失败 · 可以重新采集")
                : page.captureKeys ? qsTr("按左手 %1 开始采集").arg(page.captureKeys)
                                   : qsTr("可在设备页开始采集")
        }
        Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            visible: page.cloud.fresh && !!page.cloud.error
            text: page.cloud.error || ""
            color: "#a84234"
        }
    }
    GloveCard {
        title: qsTr("本次分析")
        Layout.fillWidth: true
        Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            font.pixelSize: 20
            font.bold: true
            text: page.result.text || qsTr("等待云端返回句子")
        }
        Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            visible: page.result.latency_ms !== undefined
            text: visible ? qsTr("结束采集 → 收到句子  %1 ms").arg(page.result.latency_ms) : ""
        }
        Repeater {
            model: page.result.selected_words || []
            delegate: Label {
                required property int index
                required property string modelData
                Layout.fillWidth: true
                text: {
                    const score = (page.result.word_confidences || [])[index]
                    return modelData + "  ·  " + (typeof score === "number"
                           ? (score * 100).toFixed(1) + "%" : qsTr("未返回置信度"))
                }
            }
        }
    }
    GloveCard {
        title: qsTr("最近十句")
        Layout.fillWidth: true
        Label { visible: page.wifi.history.length === 0; text: qsTr("暂无已完成的采集") }
        Repeater {
            model: page.wifi.history
            delegate: Label {
                required property var modelData
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: modelData.received + "   " + modelData.text
            }
        }
    }
}
