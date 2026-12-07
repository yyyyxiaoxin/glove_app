pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

GloveCard {
    id: panel
    required property GloveWifi wifi
    readonly property var cloudState: wifi.cloud
    readonly property bool available: cloudState.fresh && cloudState.buttons !== undefined
    readonly property bool recording: cloudState.phase === "recording"
    readonly property var options: [qsTr("停用"), qsTr("开始 / 终止采集"), qsTr("模式键（预留）")]
    readonly property var firmwareMapping: cloudState.buttons || [1, 1, 0]
    property var draft: null
    title: qsTr("左手按键")

    MobileButton {
        Layout.fillWidth: true
        primary: true
        text: panel.recording ? qsTr("终止采集") : panel.cloudState.busy ? qsTr("等待本次处理") : qsTr("开始采集")
        enabled: panel.available && !panel.wifi.buttonPending && (panel.recording || !panel.cloudState.busy)
        onClicked: panel.wifi.controlCapture(!panel.recording)
    }
    Label {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: !panel.available
              ? qsTr("等待左手连接热点并上报按键状态")
              : panel.wifi.buttonStatus
    }
    Repeater {
        model: 3
        delegate: RowLayout {
            required property int index
            Layout.fillWidth: true
            Label { text: "GPIO" + (index + 4) }
            ComboBox {
                Layout.fillWidth: true
                model: panel.options
                enabled: panel.available && !panel.wifi.buttonPending
                currentIndex: (panel.draft || panel.firmwareMapping)[index]
                onActivated: selected => {
                    const mapping = Array.from(panel.draft || panel.firmwareMapping)
                    mapping[index] = selected
                    panel.draft = mapping
                }
            }
        }
    }
    MobileButton {
        Layout.fillWidth: true
        text: qsTr("保存到左手")
        enabled: panel.available && !panel.wifi.buttonPending && panel.draft !== null
        onClicked: panel.wifi.saveButtonMapping(panel.draft[0], panel.draft[1], panel.draft[2])
    }
    Connections {
        target: panel.wifi
        function onChanged() {
            if (panel.draft && panel.draft.every((choice, i) => choice === panel.firmwareMapping[i]))
                panel.draft = null
        }
    }
    Label {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: panel.cloudState.mode_events > 0
            ? qsTr("最近一次模式键：GPIO%1 · 已触发 %2 次").arg(panel.cloudState.mode_gpio).arg(panel.cloudState.mode_events)
            : qsTr("模式键当前只上报按键事件")
    }
}
