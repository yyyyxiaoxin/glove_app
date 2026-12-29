pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

GloveCard {
    showDot: false
    id: panel
    required property GloveWifi wifi
    required property bool glass
    signal gloveAction(int action)
    readonly property var stateData: glass ? wifi.glassState : wifi.cloud
    readonly property bool available: glass ? !!stateData.online : !!stateData.fresh && !!stateData.buttons
    readonly property bool upgraded: glass ? !!stateData.remoteKey : stateData.button_version >= 2
    readonly property var mapping: glass ? [stateData.key ?? 0] : stateData.buttons || [1,2,3]
    readonly property var actions: glass ? ["开始 / 停止转写","切换主页与姿态页","返回主页","停用"] : ["停用","开始 / 结束","单词 / 长句","手语 / 中英翻译"]
    property int editing: -1
    onAvailableChanged: if (!available) editing = -1
    onGlassChanged: editing = -1
    onVisibleChanged: editing = -1
    title: glass ? "眼镜按键" : "手套按键"
    Timer { id: cooldown; interval: 800 }
    Repeater {
        model: panel.glass ? 1 : 3
        delegate: RowLayout {
            id: keyRow
            required property int index
            readonly property int action: panel.mapping[index] ?? 0
            readonly property string name: panel.glass ? "IO7" : "GPIO" + (4 + index)
            Layout.fillWidth: true
            MobileButton {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                primary: true
                font.pixelSize: 13
                leftPadding: 5
                rightPadding: 5
                text: keyRow.name + "  " + (panel.glass && keyRow.action === 0 ? (panel.stateData.recording ? "停止转写" : "开始转写")
                    : !panel.glass && keyRow.action === 1 ? (panel.stateData.phase === "recording" ? "结束" : "开始") : panel.actions[keyRow.action])
                enabled: panel.available && !cooldown.running && (panel.glass ? panel.upgraded && keyRow.action !== 3
                    : !panel.wifi.buttonPending && keyRow.action !== 0 && (keyRow.action !== 1 || panel.stateData.phase === "recording" || !panel.stateData.busy))
                onClicked: {
                    cooldown.restart()
                    if (panel.glass) panel.wifi.pressGlass()
                    else if (panel.stateData.voice !== undefined) panel.wifi.pressDemoKey(4 + keyRow.index)
                    else if (keyRow.action === 1) panel.wifi.controlCapture(panel.stateData.phase !== "recording")
                    else panel.gloveAction(keyRow.action)
                }
            }
            MobileButton {
                visible: panel.glass || panel.stateData.voice === undefined
                text: panel.editing === keyRow.index ? "收起" : "自定义"
                enabled: panel.available && !panel.wifi.buttonPending && !cooldown.running
                onClicked: panel.editing = panel.editing === keyRow.index ? -1 : keyRow.index
            }
        }
    }
    Label {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        font.pixelSize: 12
        color: AppTheme.muted
        text: !panel.available ? (panel.glass ? "请连接并绑定眼镜" : "等待左手上报按键状态")
            : !panel.upgraded ? (panel.glass ? "远程短按需要更新眼镜固件" : "请更新左手固件")
            : panel.glass ? "点击 IO7 触发短按，长按实体键可切换页面" : panel.stateData.voice !== undefined ? "GPIO4 升调开始、降调结束。GPIO5 一声单词、两声长句。GPIO6 一声手语、两声中英翻译。" : panel.wifi.buttonStatus
    }
    ColumnLayout {
        visible: panel.editing >= 0
        Layout.fillWidth: true
        Label { text: (panel.glass ? "IO7" : "GPIO" + (panel.editing + 4)) + " · 选择后保存到设备"; font.bold: true }
        Repeater {
            model: panel.actions
            delegate: MobileButton {
                required property int index
                required property string modelData
                Layout.fillWidth: true
                primary: panel.mapping[panel.editing] === index
                enabled: panel.available && !cooldown.running && !panel.wifi.buttonPending && (panel.glass || index < 3 || panel.upgraded)
                text: modelData
                onClicked: {
                    if (panel.glass) panel.wifi.mapGlass(index)
                    else {
                        const m = Array.from(panel.mapping)
                        m[panel.editing] = index
                        panel.wifi.saveButtonMapping(m[0],m[1],m[2])
                    }
                    cooldown.restart()
                    panel.editing = -1
                }
            }
        }
    }
    MobileButton {
        visible: !panel.glass && panel.stateData.voice === undefined && panel.upgraded && panel.editing < 0
        enabled: panel.available && !panel.wifi.buttonPending
        Layout.fillWidth: true
        text: "恢复默认映射"
        onClicked: panel.wifi.saveButtonMapping(1,2,3)
    }
}
