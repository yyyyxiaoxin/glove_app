pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ColumnLayout {
    id: panel
    required property GloveWifi wifi
    required property var preferences
    signal resetView()
    spacing: 12
    GloveCard {
        title: qsTr("通信")
        Layout.fillWidth: true
        RowLayout {
            Layout.fillWidth: true
            Label { Layout.fillWidth: true; text: qsTr("接收姿态数据") }
            Switch {
                id: listen
                checked: panel.wifi.listening
                onToggled: {
                    panel.wifi.setListening(checked)
                    // If bind fails, restore the switch to the actual socket state.
                    checked = Qt.binding(() => panel.wifi.listening)
                }
                indicator: Rectangle {
                    implicitWidth: 47; implicitHeight: 27; radius: 14
                    x: listen.leftPadding
                    y: listen.topPadding + (listen.availableHeight - height) / 2
                    color: listen.checked ? "#268473" : "#a3b1ac"
                    Behavior on color { ColorAnimation { duration: 220 } }
                    Rectangle {
                        width: 21; height: 21; radius: 11; y: 3
                        x: listen.checked ? 23 : 3
                        color: "white"
                        Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                    }
                }
            }
        }
        Label { Layout.fillWidth: true; wrapMode: Text.Wrap; text: qsTr("UDP 48150 · GIM1 · 双手同步 50 Hz") }
        Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: panel.wifi.status.error ? "#aa403a" : "#52616b"
            text: panel.wifi.status.error || (!panel.wifi.listening ? qsTr("本机接收已关闭")
                : panel.wifi.status.paired ? qsTr("正在接收双手同步帧")
                : !panel.wifi.status.leftSeen && !panel.wifi.status.rightSeen ? qsTr("本机已监听，未收到手套姿态帧")
                : !panel.wifi.status.leftSeen ? qsTr("已收到右手帧，等待左手")
                : !panel.wifi.status.rightSeen ? qsTr("已收到左手帧，等待右手")
                : qsTr("已收到左右手帧，等待时钟配对"))
        }
    }
    GloveCard {
        title: qsTr("模型与视角")
        Layout.fillWidth: true
        RowLayout {
            Layout.fillWidth: true
            Repeater {
                model: [qsTr("双手"), qsTr("左手"), qsTr("右手")]
                delegate: MobileButton {
                    required property int index
                    required property string modelData
                    Layout.fillWidth: true
                    text: modelData
                    primary: panel.preferences.modelMode === index
                    onClicked: panel.preferences.modelMode = index
                }
            }
        }
        Label { text: qsTr("背景色调") }
        Slider {
            id: hue
            Layout.fillWidth: true
            from: 0
            to: 1
            value: panel.preferences.hue
            onMoved: panel.preferences.hue = value
            background: Rectangle {
                x: hue.leftPadding; y: hue.height / 2 - 4
                width: hue.availableWidth; height: 8; radius: 4
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "#f5bebd" }
                    GradientStop { position: 0.33; color: "#ace9af" }
                    GradientStop { position: 0.66; color: "#adbff5" }
                    GradientStop { position: 1; color: "#f5bebd" }
                }
            }
            handle: Rectangle {
                width: 25; height: 25; radius: 13
                x: hue.leftPadding + hue.visualPosition * (hue.availableWidth - width)
                y: hue.height / 2 - height / 2
                color: "white"; border.color: "#268473"; border.width: 2
                Behavior on x { enabled: !hue.pressed; NumberAnimation { duration: 250; easing.type: Easing.OutBack } }
            }
        }
        MobileButton { Layout.fillWidth: true; text: qsTr("重置视角"); onClicked: panel.resetView() }
    }
    GloveCard {
        title: qsTr("应用更新")
        Layout.fillWidth: true
        Label { text: qsTr("当前版本 %1").arg(panel.wifi.appVersion) }
        Label { Layout.fillWidth: true; wrapMode: Text.Wrap; text: panel.wifi.updateStatus }
        MobileButton {
            Layout.fillWidth: true
            text: panel.wifi.updateUrl ? qsTr("下载新版") : qsTr("检查更新")
            enabled: !panel.wifi.checkingUpdate
            onClicked: panel.wifi.updateUrl ? Qt.openUrlExternally(panel.wifi.updateUrl) : panel.wifi.checkUpdate()
        }
    }
}
