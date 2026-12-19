pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Popup {
    id: popup
    required property GloveWifi wifi
    required property GloveProvisioning provision
    property Item originTile: null
    property bool glass: false
    property int feature: 0
    property string tileTitle: ""
    property string tileStatus: ""
    property real progress: 0
    property real detailsOpacity: 0
    readonly property bool transitioning: opening.running || closing.running
    readonly property real targetWidth: Math.min(width - 32, 430)
    readonly property real targetHeight: Math.min(Math.max(0, height - 56), feature === 0 ? 290 : 375)

    parent: Overlay.overlay
    width: parent ? parent.width : 0
    height: parent ? parent.height : 0
    padding: 0
    modal: true
    dim: false
    focus: true
    closePolicy: Popup.NoAutoClose
    background: null

    function present(tile, index, title, status) {
        if (visible)
            return
        originTile = tile
        feature = index
        tileTitle = title
        tileStatus = status
        const flick = panelScroll.contentItem as Flickable
        if (flick)
            flick.contentY = flick.originY
        open()
        opening.start()
    }

    function dismiss() {
        if (visible && !transitioning)
            closing.start()
    }

    onClosed: originTile = null

    contentItem: Item {
        id: overlay
        readonly property rect origin: popup.originTile
            ? popup.originTile.mapToItem(overlay, 0, 0, popup.originTile.width, popup.originTile.height)
            : Qt.rect(0, 0, 0, 0)

        Keys.onEscapePressed: popup.dismiss()
        Keys.onBackPressed: popup.dismiss()

        Rectangle {
            anchors.fill: parent
            color: "#253641"
            opacity: 0.19 * Math.min(1, popup.progress)
        }
        MouseArea {
            anchors.fill: parent
            onClicked: popup.dismiss()
        }

        Rectangle {
            id: panel
            x: overlay.origin.x + ((overlay.width - popup.targetWidth) / 2 - overlay.origin.x) * popup.progress
            y: overlay.origin.y + ((overlay.height - popup.targetHeight) / 2 - overlay.origin.y) * popup.progress
            width: overlay.origin.width + (popup.targetWidth - overlay.origin.width) * popup.progress
            height: overlay.origin.height + (popup.targetHeight - overlay.origin.height) * popup.progress
            radius: 22 + Math.min(1, popup.progress) * 4
            readonly property real whiteLevel: 0.9 + 0.1 * Math.min(1, popup.progress * 4)
            color: Qt.rgba(whiteLevel, whiteLevel, whiteLevel, 1 - 0.14 * Math.min(1, popup.progress))
            border.color: "#aaffffff"
            clip: true

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                x: 13
                y: 13
                width: overlay.origin.width - 26
                height: overlay.origin.height - 26
                spacing: 5
                opacity: 1 - Math.min(1, popup.progress * 2.5)
                DeviceFeatureIcon { feature: popup.feature }
                Item { Layout.fillHeight: true }
                Label {
                    Layout.fillWidth: true
                    text: popup.tileTitle
                    wrapMode: Text.Wrap
                    font.pixelSize: 16
                    font.weight: Font.Medium
                }
                Label {
                    Layout.fillWidth: true
                    text: popup.tileStatus
                    wrapMode: Text.Wrap
                    color: "#586961"
                    font.pixelSize: 12
                }
            }

            ScrollView {
                id: panelScroll
                x: 12
                y: 12
                width: popup.targetWidth - 24
                height: popup.targetHeight - 24
                opacity: popup.detailsOpacity
                visible: opacity > 0
                enabled: !popup.transitioning
                clip: true
                contentWidth: availableWidth
                contentHeight: panelBody.implicitHeight
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                ColumnLayout {
                    id: panelBody
                    width: panelScroll.availableWidth
                    height: implicitHeight
                    ProvisionPanel {
                        Layout.fillWidth: true
                        visible: popup.feature === 0
                        provision: popup.provision
                        glass: popup.glass
                        color: "#66ffffff"
                    }
                    GloveCard {
                        Layout.fillWidth: true
                        visible: popup.feature === 1 && popup.glass
                        title: qsTr("IO7 · 短按功能")
                        Label {
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            text: popup.wifi.glassState.online ? qsTr("长按 0.8 秒切换主页和姿态页。选中项以眼镜回传为准。") : qsTr("请先在眼镜状态卡片绑定并连接设备")
                        }
                        Repeater {
                            model: [qsTr("开始 / 停止转写"), qsTr("切换主页和姿态页"), qsTr("返回主页"), qsTr("关闭短按")]
                            delegate: MobileButton {
                                required property string modelData
                                required property int index
                                Layout.fillWidth: true
                                enabled: !!popup.wifi.glassState.online
                                text: modelData
                                primary: popup.wifi.glassState.key === index
                                onClicked: popup.wifi.mapGlass(index)
                            }
                        }
                    }
                    ButtonControlPanel {
                        Layout.fillWidth: true
                        visible: popup.feature === 1 && !popup.glass
                        wifi: popup.wifi
                        color: "#66ffffff"
                    }
                }
            }
        }
    }

    ParallelAnimation {
        id: opening
        NumberAnimation {
            target: popup; property: "progress"; to: 1
            duration: 330
            easing.type: Easing.OutBack
            easing.overshoot: 0.45
        }
        SequentialAnimation {
            PauseAnimation { duration: 140 }
            NumberAnimation { target: popup; property: "detailsOpacity"; to: 1; duration: 170 }
        }
    }
    SequentialAnimation {
        id: closing
        NumberAnimation { target: popup; property: "detailsOpacity"; to: 0; duration: 75 }
        NumberAnimation {
            target: popup; property: "progress"; to: 0
            duration: 240
            easing.type: Easing.InOutCubic
        }
        ScriptAction { script: popup.close() }
    }
}
