pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ColumnLayout {
    id: panel
    required property GlovePort leftGlove
    required property GlovePort rightGlove
    property int handFilter: 2
    property int metric: 0
    signal back()
    spacing: 12

    MobileButton { text: qsTr("‹ 设备状态"); onClicked: panel.back() }
    Label { text: qsTr("双手数据"); font.pixelSize: 26; font.bold: true }
    MobileSegments {
        Layout.fillWidth: true
        labels: [qsTr("左手"), qsTr("右手"), qsTr("双手")]
        currentIndex: panel.handFilter
        onActivated: index => panel.handFilter = index
    }
    MobileSegments {
        Layout.fillWidth: true
        labels: [qsTr("加速度"), qsTr("角速度")]
        currentIndex: panel.metric
        onActivated: index => panel.metric = index
    }
    Label {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: qsTr("● 有效    ● 等待数据    ● 无效")
        textFormat: Text.RichText
        Component.onCompleted: text = '<font color="#218465">●</font> ' + qsTr("有效")
            + '　<font color="#aa731d">●</font> ' + qsTr("等待数据")
            + '　<font color="#b84b45">●</font> ' + qsTr("无效")
    }
    Repeater {
        model: [panel.leftGlove, panel.rightGlove]
        delegate: GloveCard {
            id: handCard
            required property int index
            required property GlovePort modelData
            readonly property var metrics: modelData.status
            property var snapshot: []
            visible: panel.handFilter === 2 || panel.handFilter === index
            title: index === 0 ? qsTr("左手") : qsTr("右手")
            Layout.fillWidth: true

            Timer {
                interval: 120
                repeat: true
                running: handCard.visible && handCard.metrics.streaming
                triggeredOnStart: true
                onTriggered: handCard.snapshot = handCard.modelData.readings
            }
            RowLayout {
                Layout.fillWidth: true
                MobileButton {
                    Layout.fillWidth: true
                    text: handCard.metrics.calibrating ? qsTr("校准中…") : qsTr("张手归零")
                    enabled: handCard.metrics.streaming && !handCard.metrics.calibrating
                    onClicked: handCard.modelData.calibrate()
                }
                MobileButton {
                    Layout.fillWidth: true
                    text: qsTr("抬指对齐")
                    enabled: handCard.metrics.streaming && !handCard.metrics.calibrating && handCard.metrics.calibrated > 0
                    onClicked: handCard.modelData.calibrateAxes()
                }
            }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: qsTr("归零 %1/11  ·  对齐 %2/11").arg(handCard.metrics.calibrated).arg(handCard.metrics.aligned)
                    + (handCard.metrics.error ? "\n" + handCard.metrics.error : "")
            }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: panel.metric === 0 ? qsTr("加速度合量 · 图轴 0–20 m/s²") : qsTr("角速度合量 · 图轴 0–180 °/s")
                color: "#52616b"
            }
            Repeater {
                model: 11
                delegate: RowLayout {
                    id: row
                    required property int index
                    readonly property int channelState: handCard.metrics.channels[index]
                    readonly property color ink: channelState === 0 ? "#cb5b54"
                        : channelState === 1 && handCard.metrics.streaming ? "#238868" : "#b67e22"
                    readonly property real magnitude: {
                        const reading = handCard.snapshot[index]
                        if (channelState !== 1 || !handCard.metrics.streaming || !reading)
                            return -1
                        const start = panel.metric * 3
                        const axes = reading.values
                        return Math.hypot(axes[start], axes[start + 1], axes[start + 2])
                    }
                    Layout.fillWidth: true
                    spacing: 8
                    Label { text: "IMU" + row.index; Layout.preferredWidth: 47; color: row.ink }
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 7
                        radius: 4
                        color: Qt.tint("#f1f3f5", Qt.rgba(row.ink.r, row.ink.g, row.ink.b, 0.18))
                        Rectangle {
                            height: parent.height
                            width: parent.width * Math.min(1, Math.max(0, row.magnitude) / (panel.metric === 0 ? 20 : 180))
                            radius: 4
                            color: row.ink
                            Behavior on width { NumberAnimation { duration: 115 } }
                        }
                    }
                    Label {
                        Layout.preferredWidth: 53
                        horizontalAlignment: Text.AlignRight
                        color: row.ink
                        text: row.magnitude >= 0 ? row.magnitude.toFixed(2) : row.channelState === 0 ? qsTr("无效") : "—"
                    }
                }
            }
        }
    }
}
