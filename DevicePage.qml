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
    property int section: 0
    property int viewMode: modelMode
    readonly property bool manipulating: preview.item ? preview.item.manipulating : false
    spacing: 14

    MobileSegments {
        Layout.fillWidth: true
        visible: page.section !== 2
        labels: [qsTr("设备状态"), qsTr("3D 显示")]
        currentIndex: Math.min(1, page.section)
        onActivated: index => page.section = index
    }
    Label {
        Layout.fillWidth: true
        visible: page.section !== 2
        text: "Sign Language Translation Glove 1"
        wrapMode: Text.Wrap
        font.pixelSize: 22
        font.bold: true
        color: "#183331"
    }
    ColumnLayout {
        Layout.fillWidth: true
        visible: page.section === 0
        spacing: 14
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Repeater {
                model: [qsTr("左手"), qsTr("右手")]
                delegate: Rectangle {
                    id: gloveTile
                    required property int index
                    required property string modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: width
                    radius: 22
                    color: "white"
                    readonly property bool online: index === 0 ? page.wifi.status.leftSeen : page.wifi.status.rightSeen
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 2
                        Label { text: gloveTile.modelData; font.bold: true }
                        Image {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            source: gloveTile.index === 0 ? "assets/device/glove-left.png" : "assets/device/glove-right.png"
                            fillMode: Image.PreserveAspectFit
                        }
                        Label {
                            Layout.fillWidth: true
                            text: gloveTile.online ? qsTr("已收到姿态帧")
                                : page.wifi.listening ? qsTr("等待姿态帧") : qsTr("本机接收未开启")
                            color: gloveTile.online ? "#218465" : "#646f75"
                            font.pixelSize: 12
                        }
                        Label {
                            Layout.fillWidth: true
                            text: qsTr("电量未上报")
                            color: "#646f75"
                            font.pixelSize: 11
                        }
                    }
                }
            }
        }
        Button {
            id: dataTile
            text: qsTr("双手数据")
            Layout.fillWidth: true
            implicitHeight: 208
            padding: 16
            scale: down ? 0.98 : 1
            Behavior on scale { NumberAnimation { duration: 245; easing.type: Easing.OutBack } }
            onClicked: page.section = 2
            background: Rectangle { color: "white"; radius: 22 }
            contentItem: ColumnLayout {
                spacing: 9
                RowLayout {
                    Label { Layout.fillWidth: true; text: dataTile.text; font.pixelSize: 17; font.bold: true }
                    Label { text: "›"; color: "#63717a"; font.pixelSize: 20 }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Repeater {
                        model: [page.leftGlove, page.rightGlove]
                        delegate: ColumnLayout {
                            id: summary
                            required property int index
                            required property GlovePort modelData
                            readonly property var metrics: modelData.status
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            spacing: 3
                            Label {
                                text: (summary.index ? qsTr("右") : qsTr("左")) + "  "
                                    + (summary.metrics.known ? summary.metrics.valid : "—") + "/11"
                                font.pixelSize: 21
                                font.bold: true
                            }
                            Label {
                                Layout.fillWidth: true
                                wrapMode: Text.Wrap
                                text: qsTr("归零 %1/11\n对齐 %2/11")
                                    .arg(summary.metrics.calibrated).arg(summary.metrics.aligned)
                                color: "#566569"
                                font.pixelSize: 12
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                height: 7
                                radius: 4
                                color: "#edf1f2"
                                Rectangle {
                                    height: parent.height
                                    width: parent.width * summary.metrics.valid / 11
                                    radius: 4
                                    color: summary.index ? "#7262ad" : "#278675"
                                    Behavior on width { NumberAnimation { duration: 250 } }
                                }
                            }
                        }
                    }
                }
                Label { text: qsTr("查看 22 路 IMU 实时柱状图"); color: "#48665f"; font.pixelSize: 12 }
            }
        }
        MobileButton {
            id: pairingToggle
            Layout.fillWidth: true
            checkable: true
            text: checked ? qsTr("蓝牙配网  ↑") : qsTr("蓝牙配网  ↓")
        }
        ProvisionPanel { Layout.fillWidth: true; provision: page.provision; visible: pairingToggle.checked }
        MobileButton {
            id: buttonToggle
            Layout.fillWidth: true
            checkable: true
            text: checked ? qsTr("按键操作与映射  ↑") : qsTr("按键操作与映射  ↓")
        }
        ButtonControlPanel { Layout.fillWidth: true; wifi: page.wifi; visible: buttonToggle.checked }
    }
    Loader {
        id: preview
        Layout.fillWidth: true
        active: page.section === 1
        visible: active
        sourceComponent: ColumnLayout {
            readonly property bool manipulating: leftView.manipulating || rightView.manipulating
            MobileSegments {
                Layout.fillWidth: true
                labels: [qsTr("双手"), qsTr("左手"), qsTr("右手")]
                currentIndex: page.viewMode
                onActivated: index => page.viewMode = index
            }
            RowLayout {
                Layout.fillWidth: true
                Hand3DView {
                    id: leftView
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 360
                    visible: page.viewMode !== 2
                    glove: page.leftGlove
                    leftHand: true
                    tint: page.tint
                }
                Hand3DView {
                    id: rightView
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 360
                    visible: page.viewMode !== 1
                    glove: page.rightGlove
                    leftHand: false
                    tint: "#eae3fa"
                    surface: "#aa8fe3"
                }
            }
            MobileButton {
                text: qsTr("重置视角")
                onClicked: { leftView.reset(); rightView.reset() }
            }
        }
    }
    Loader {
        Layout.fillWidth: true
        visible: active
        active: page.section === 2
        sourceComponent: ImuDetails {
            leftGlove: page.leftGlove
            rightGlove: page.rightGlove
            onBack: page.section = 0
        }
    }
}
