pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import "GloveBindings.js" as Bindings

GloveCard {
    id: panel
    required property GlovePort glove
    property bool showSerialDetails: true
    readonly property var values: glove.status
    readonly property var bindings: Bindings.bonesFor(glove.role === "left")
    readonly property var bodyParts: ({
        Thumb3: qsTr("拇指末节"), Thumb2: qsTr("拇指近节"),
        Index2: qsTr("食指中节"), Index1: qsTr("食指近节"),
        Middle2: qsTr("中指中节"), Middle1: qsTr("中指近节"),
        Ring2: qsTr("无名指中节"), Ring1: qsTr("无名指近节"),
        Little2: qsTr("小指中节"), Little1: qsTr("小指近节"),
        Wrist: qsTr("手背")
    })

    RowLayout {
        Layout.fillWidth: true
        Label {
            text: panel.values.known ? panel.values.valid + " / 11" : "— / 11"
            font.pixelSize: 30
            font.bold: true
            color: panel.accent
        }
        Label {
            Layout.fillWidth: true
            text: panel.values.streaming ? panel.values.hz.toFixed(1) + " Hz"
                : panel.values.sync === 0 ? qsTr("时钟未同步")
                : panel.glove.connected ? qsTr("等待姿态帧") : qsTr("未连接")
            color: "#56656d"
        }
        Button {
            text: panel.values.calibrating ? qsTr("校准中…") : qsTr("张手归零")
            enabled: panel.values.streaming && !panel.values.calibrating
            onClicked: panel.glove.calibrate()
        }
        Button {
            text: qsTr("抬指对齐")
            enabled: panel.values.streaming && !panel.values.calibrating && panel.values.calibrated > 0
            onClicked: panel.glove.calibrateAxes()
        }
    }

    GridLayout {
        columns: 6
        Layout.fillWidth: true
        columnSpacing: 5
        rowSpacing: 6
        Repeater {
            model: 11
            delegate: Rectangle {
                required property int index
                readonly property int sensorState: panel.values.channels[index]
                Layout.fillWidth: true
                implicitWidth: 38
                implicitHeight: 28
                radius: 8
                color: sensorState > 0 ? panel.tint : sensorState === 0 ? "#fbeae6" : "#f0f2f3"
                Label {
                    anchors.centerIn: parent
                    text: "IMU" + parent.index
                    color: parent.sensorState > 0 ? panel.accent
                         : parent.sensorState === 0 ? "#a83022" : "#65737b"
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }
                ToolTip.visible: hover.hovered
                ToolTip.text: panel.bodyParts[panel.bindings[index]] + " · " + (sensorState > 0 ? qsTr("有效")
                              : sensorState === 0 ? qsTr("无效") : qsTr("未知"))
                HoverHandler { id: hover }
            }
        }
    }

    Label {
        Layout.fillWidth: true
        visible: panel.showSerialDetails
        text: qsTr("蓝牙配网") + "  " + panel.values.ble + "   ·   " + panel.values.wifi
        color: "#56656d"
        wrapMode: Text.Wrap
    }
    Label {
        Layout.fillWidth: true
        text: (panel.showSerialDetails ? qsTr("采集") + "  " + panel.values.capture + "   ·   " : "")
              + qsTr("姿态校准") + " " + panel.values.calibrated + "/11"
              + "   ·   " + qsTr("轴向对齐") + " " + panel.values.aligned + "/11"
              + (panel.values.streaming
                 ? "   ·   " + (panel.values.mag ? qsTr("磁场数据有效") : qsTr("磁场数据无效")) : "")
        color: "#56656d"
        wrapMode: Text.Wrap
    }
    Label {
        Layout.fillWidth: true
        visible: text !== ""
        text: panel.values.error
        color: "#a83022"
        wrapMode: Text.Wrap
    }
}
