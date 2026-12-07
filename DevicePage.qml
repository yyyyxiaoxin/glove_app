pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ColumnLayout {
    id: page
    required property GlovePort leftGlove
    required property GlovePort rightGlove
    required property GloveWifi wifi
    required property GloveProvisioning provision
    required property color tint
    required property int modelMode
    required property int resetSequence
    readonly property bool manipulating: leftView.manipulating || rightView.manipulating
    property int selected: -1
    property int sensor: -1
    property bool rawOpen: false
    readonly property GlovePort glove: selected === 0 ? leftGlove : rightGlove
    readonly property var metrics: glove.status
    spacing: 12
    onResetSequenceChanged: {
        if (leftView && rightView) {
            leftView.reset()
            rightView.reset()
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Hand3DView {
            id: leftView
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.preferredHeight: 315
            visible: page.selected === 0 || (page.selected < 0 && page.modelMode !== 2)
            glove: page.leftGlove
            leftHand: true
            tint: page.tint
        }
        Hand3DView {
            id: rightView
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.preferredHeight: 315
            visible: page.selected === 1 || (page.selected < 0 && page.modelMode !== 1)
            glove: page.rightGlove
            leftHand: false
            surface: "#aa8fe3"
            tint: "#eae3fa"
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 10
        Repeater {
            model: [page.leftGlove, page.rightGlove]
            delegate: Button {
                id: tile
                required property int index
                required property GlovePort modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: 112
                padding: 14
                scale: down ? 0.96 : 1
                Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }
                onClicked: { page.selected = page.selected === index ? -1 : index; page.sensor = -1 }
                background: Rectangle {
                    radius: 22
                    border.color: tile.index === page.selected ? "#62aa99" : "#ffffff"
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#ffffff" }
                        GradientStop { position: 1; color: tile.index === 0 ? "#d9f1e9" : "#eae3fa" }
                    }
                }
                contentItem: Column {
                    spacing: 5
                    Text { text: tile.index === 0 ? qsTr("左手  ›") : qsTr("右手  ›"); color: "#284c46"; font.weight: Font.DemiBold }
                    Text {
                        text: tile.modelData.status.known ? tile.modelData.status.valid + " / 11" : "— / 11"
                        font.pixelSize: 26
                        font.bold: true
                        color: "#172e29"
                    }
                    Text {
                        text: tile.modelData.status.streaming ? tile.modelData.status.hz.toFixed(1) + " Hz"
                             : (tile.index === 0 ? page.wifi.status.leftSeen : page.wifi.status.rightSeen)
                               ? qsTr("等待配对") : qsTr("等待数据")
                        color: tile.modelData.status.streaming ? "#167768" : "#636c70"
                        Behavior on color { ColorAnimation { duration: 300 } }
                    }
                }
            }
        }
    }

    GloveCard {
        visible: page.selected >= 0
        title: page.selected === 0 ? qsTr("左手传感器") : qsTr("右手传感器")
        Layout.fillWidth: true
        Label {
            Layout.fillWidth: true
            text: {
                const seen = page.selected === 0 ? page.wifi.status.leftSeen : page.wifi.status.rightSeen
                const address = page.selected === 0 ? page.wifi.status.leftAddress : page.wifi.status.rightAddress
                return seen ? qsTr("热点地址  %1").arg(address) : qsTr("等待手套连接热点")
            }
        }
        GridLayout {
            Layout.fillWidth: true
            columns: width < 325 ? 4 : 6
            Repeater {
                model: 11
                delegate: MobileButton {
                    required property int index
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    leftPadding: 3
                    rightPadding: 3
                    font.pixelSize: 12
                    text: "IMU" + index
                    primary: page.sensor === index
                    accent: page.metrics.channels[index] === 1 ? "#167768"
                            : page.metrics.channels[index] === 0 ? "#ac4d44" : "#596874"
                    onClicked: { page.sensor = index; page.rawOpen = true }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            MobileButton {
                Layout.fillWidth: true
                text: page.metrics.calibrating ? qsTr("校准中…") : qsTr("张手归零")
                enabled: page.metrics.streaming && !page.metrics.calibrating
                onClicked: page.glove.calibrate()
            }
            MobileButton {
                Layout.fillWidth: true
                text: qsTr("抬指对齐")
                enabled: page.metrics.streaming && !page.metrics.calibrating && page.metrics.calibrated > 0
                onClicked: page.glove.calibrateAxes()
            }
        }
        Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: qsTr("归零 %1/11  ·  对齐 %2/11").arg(page.metrics.calibrated).arg(page.metrics.aligned)
                + (page.metrics.error ? "\n" + page.metrics.error : "")
        }
        MobileButton {
            Layout.fillWidth: true
            text: page.rawOpen ? qsTr("收起实时读数  ↑") : qsTr("展开实时读数  ↓")
            onClicked: page.rawOpen = !page.rawOpen
        }
        Label {
            Layout.fillWidth: true
            visible: page.rawOpen
            wrapMode: Text.Wrap
            font.family: "monospace"
            text: {
                if (!page.rawOpen)
                    return ""
                const index = Math.max(0, page.sensor)
                const reading = page.glove.readings[index]
                if (!reading || page.metrics.channels[index] !== 1)
                    return qsTr("IMU%1 · 等待有效读数").arg(index)
                const values = reading.values.map(value => Number(value).toFixed(2))
                return "IMU" + index + " · " + reading.raw.join(" ")
                    + "\n" + values.slice(0, 3).join("  ") + " m/s²"
                    + "\n" + values.slice(3, 6).join("  ") + " °/s"
            }
        }
    }
    GloveCard {
        title: qsTr("传感器概览")
        Layout.fillWidth: true
        visible: page.selected < 0
        Repeater {
            model: [page.leftGlove, page.rightGlove]
            delegate: Label {
                required property int index
                required property GlovePort modelData
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: (index ? qsTr("右手") : qsTr("左手")) + "   "
                      + modelData.status.channels.map((state, i) => i + (state > 0 ? "✓" : state === 0 ? "×" : "·")).join("  ")
            }
        }
    }
    MobileButton {
        id: pairingToggle
        Layout.fillWidth: true
        checkable: true
        text: checked ? qsTr("蓝牙配网  ↑") : qsTr("蓝牙配网  ↓")
    }
    ProvisionPanel {
        Layout.fillWidth: true
        provision: page.provision
        visible: pairingToggle.checked
    }
    MobileButton {
        id: buttonToggle
        Layout.fillWidth: true
        checkable: true
        text: checked ? qsTr("按键操作与映射  ↑") : qsTr("按键操作与映射  ↓")
    }
    ButtonControlPanel {
        Layout.fillWidth: true
        wifi: page.wifi
        visible: buttonToggle.checked
    }
}
