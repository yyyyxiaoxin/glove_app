pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ColumnLayout {
    id: page
    required property GlovePort leftGlove
    required property GlovePort rightGlove
    required property GloveWifi wifi
    required property color tint
    required property int modelMode
    property int section: 0
    property int viewMode: modelMode
    readonly property bool manipulating: preview.item ? preview.item.manipulating : false
    property Item expandedTile: null
    signal openImuDetails()
    signal openFeature(Item tile, int index, string title, string status)
    spacing: 14

    MobileSegments {
        Layout.fillWidth: true
        labels: [qsTr("设备状态"), qsTr("3D 显示")]
        currentIndex: page.section
        onActivated: index => page.section = index
    }
    Label {
        Layout.fillWidth: true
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
        Repeater {
            model: [qsTr("左手"), qsTr("右手")]
            delegate: RowLayout {
                id: gloveRow
                required property int index
                required property string modelData
                readonly property bool online: index === 0 ? page.wifi.status.leftSeen : page.wifi.status.rightSeen
                Layout.fillWidth: true
                Layout.leftMargin: 6
                Layout.rightMargin: 6
                spacing: 12

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 5
                    Label {
                        text: gloveRow.modelData
                        font.pixelSize: 18
                        font.bold: true
                    }
                    RowLayout {
                        spacing: 7
                        Rectangle {
                            implicitWidth: 32
                            implicitHeight: 32
                            radius: 16
                            color: "transparent"
                            border.width: 3
                            border.color: "#cfd8d6"
                            Rectangle {
                                anchors.centerIn: parent
                                width: 12
                                height: 7
                                radius: 2
                                color: "transparent"
                                border.width: 1
                                border.color: "#61736c"
                                Rectangle {
                                    anchors.left: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 2
                                    height: 3
                                    color: "#61736c"
                                }
                            }
                        }
                        Label { text: qsTr("电量未上报"); color: "#586961"; font.pixelSize: 12 }
                    }
                    Label {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        text: gloveRow.online ? qsTr("已收到姿态帧")
                            : page.wifi.listening ? qsTr("等待姿态帧") : qsTr("本机接收未开启")
                        color: gloveRow.online ? "#218465" : "#586961"
                        font.pixelSize: 12
                    }
                }
                Image {
                    Layout.preferredWidth: Math.min(170, page.width * 0.44)
                    Layout.preferredHeight: 116
                    source: gloveRow.index === 0 ? "assets/device/glove-left.png" : "assets/device/glove-right.png"
                    fillMode: Image.PreserveAspectFit
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Repeater {
                model: [qsTr("蓝牙配网"), qsTr("按键操作与映射")]
                delegate: Button {
                    id: featureTile
                    required property int index
                    required property string modelData
                    readonly property string statusText: index === 0
                        ? qsTr("通过蓝牙连接 Wi-Fi")
                        : page.wifi.cloud.fresh && page.wifi.cloud.buttons !== undefined
                            ? qsTr("已收到按键状态") : qsTr("等待左手上报")
                    text: modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: width
                    padding: 13
                    opacity: page.expandedTile === featureTile ? 0 : 1
                    onClicked: page.openFeature(featureTile, index, text, statusText)
                    background: Rectangle {
                        radius: 22
                        color: featureTile.down ? "#edf5f1" : "white"
                    }
                    contentItem: ColumnLayout {
                        spacing: 5
                        DeviceFeatureIcon { feature: featureTile.index }
                        Item { Layout.fillHeight: true }
                        Label {
                            Layout.fillWidth: true
                            text: featureTile.text
                            wrapMode: Text.Wrap
                            font.pixelSize: 16
                            font.bold: true
                        }
                        Label {
                            Layout.fillWidth: true
                            text: featureTile.statusText
                            color: "#586961"
                            wrapMode: Text.Wrap
                            font.pixelSize: 12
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
            onClicked: page.openImuDetails()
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
                                implicitHeight: 7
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
                Label { text: qsTr("查看 22 路 IMU 实时数据"); color: "#48665f"; font.pixelSize: 12 }
            }
        }
    }
    Loader {
        id: preview
        Layout.fillWidth: true
        active: page.section === 1
        visible: active
        sourceComponent: ColumnLayout {
            readonly property bool manipulating: handView.manipulating
            MobileSegments {
                Layout.fillWidth: true
                labels: [qsTr("双手"), qsTr("左手"), qsTr("右手")]
                currentIndex: page.viewMode
                onActivated: index => page.viewMode = index
            }
            Hand3DView {
                id: handView
                Layout.fillWidth: true
                Layout.preferredHeight: 360
                leftGlove: page.leftGlove
                rightGlove: page.rightGlove
                viewMode: page.viewMode
                tint: page.viewMode === 2 ? "#eae3fa" : page.tint
            }
            MobileButton {
                text: qsTr("重置视角")
                onClicked: handView.reset()
            }
        }
    }
}
