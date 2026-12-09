pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Page {
    id: page
    required property GlovePort leftGlove
    required property GlovePort rightGlove
    required property color surfaceColor
    readonly property var hands: [leftGlove, rightGlove]
    readonly property var statuses: [leftGlove.status, rightGlove.status]
    readonly property var handNames: [qsTr("左手"), qsTr("右手")]
    readonly property color ink: "#18342d"
    readonly property color muted: "#526963"
    signal back()

    background: Rectangle { color: page.surfaceColor }
    header: DetailHeader {
        surfaceColor: page.surfaceColor
        title: qsTr("设备校准")
        onBack: page.back()
    }
    ScrollView {
        id: scroll
        anchors.fill: parent
        contentWidth: availableWidth
        contentHeight: card.height + 24
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        GloveCard {
            id: card
            width: Math.min(640, scroll.availableWidth - 24)
            x: (scroll.availableWidth - width) / 2
            y: 4
            height: implicitHeight
                title: qsTr("手套校准")

                Repeater {
                    model: page.hands
                    delegate: ColumnLayout {
                        id: calibration
                        required property int index
                        required property GlovePort modelData
                        readonly property var metrics: page.statuses[index]
                        Layout.fillWidth: true
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            Label {
                                Layout.fillWidth: true
                                text: page.handNames[calibration.index]
                                color: page.ink
                                font.bold: true
                            }
                            Label {
                                text: calibration.metrics.calibrating ? qsTr("采样中…")
                                    : qsTr("归零 %1/11  ·  对齐 %2/11")
                                        .arg(calibration.metrics.calibrated).arg(calibration.metrics.aligned)
                                color: page.muted
                                font.pixelSize: 12
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            MobileButton {
                                Layout.fillWidth: true
                                implicitHeight: 40
                                text: qsTr("张手归零")
                                enabled: calibration.metrics.streaming && !calibration.metrics.calibrating
                                onClicked: calibration.modelData.calibrate()
                            }
                            MobileButton {
                                Layout.fillWidth: true
                                implicitHeight: 40
                                text: qsTr("抬指对齐")
                                enabled: calibration.metrics.streaming && !calibration.metrics.calibrating
                                         && calibration.metrics.calibrated > 0
                                onClicked: calibration.modelData.calibrateAxes()
                            }
                        }
                        Label {
                            Layout.fillWidth: true
                            visible: text.length > 0
                            text: calibration.metrics.error || ""
                            wrapMode: Text.Wrap
                            font.pixelSize: 12
                            color: "#9b451f"
                        }
                    }
                }
            }

    }
}
