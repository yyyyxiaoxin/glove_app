pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Popup {
    id: popup
    required property GloveWifi wifi
    required property GloveProvisioning provision
    signal gloveAction(int action)
    property Item originTile: null
    property bool glass: false
    property int feature: 0
    property string tileTitle: ""
    property string tileStatus: ""
    property real progress: 0
    property real detailsOpacity: 0
    readonly property bool transitioning: opening.running || closing.running
    readonly property real targetWidth: Math.min(width - 32, 430)
    readonly property real targetHeight: Math.min(Math.max(0, height - 56), feature === 0 ? 290 : 492)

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
            color: AppTheme.dark ? Qt.alpha(AppTheme.background, 0.94)
                 : Qt.rgba(whiteLevel, whiteLevel, whiteLevel, 1 - 0.14 * Math.min(1, popup.progress))
            border.color: AppTheme.glassEdge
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
                    color: AppTheme.muted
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
                        color: AppTheme.dark ? AppTheme.surface : "#66ffffff"
                    }
                    ButtonControlPanel {
                        Layout.fillWidth: true
                        visible: popup.feature === 1
                        wifi: popup.wifi
                        glass: popup.glass
                        onGloveAction: action => popup.gloveAction(action)
                    }

                    Rectangle {
                        id: volumeCard
                        Layout.fillWidth: true
                        visible: popup.feature === 1 && !popup.glass
                        implicitHeight: 114
                        radius: 20
                        color: AppTheme.raised
                        border.color: AppTheme.edge
                        readonly property int actual: popup.wifi.speakerVolume
                        readonly property bool online: actual >= 0 && popup.wifi.status.leftSeen
                        property int previous: 12
                        property int pending: -1
                        function apply(level) {
                            if (!online) return
                            pending = Math.round(level)
                            if (pending > 0) previous = pending
                            popup.wifi.setSpeakerVolume(pending)
                            retry.restart()
                        }
                        Timer {
                            id: retry
                            interval: 300
                            onTriggered: {
                                if (volumeCard.online && volumeCard.actual !== volumeCard.pending)
                                    popup.wifi.setSpeakerVolume(volumeCard.pending)
                                settle.restart()
                            }
                        }
                        Timer { id: settle; interval: 650; onTriggered: if (!retry.running) volumeCard.pending = -1 }
                        RowLayout {
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 15; topMargin: 9 }
                            spacing: 8
                            Label { text: qsTr("左手播报音量"); font.pixelSize: 16; font.bold: true; color: AppTheme.ink; Layout.fillWidth: true }
                            Label {
                                text: volumeCard.online ? Math.round(volumeSlider.pressed ? volumeSlider.value : volumeCard.actual) + "%" : "—"
                                font.pixelSize: 18; font.bold: true; color: AppTheme.accent
                            }
                            Button {
                                enabled: volumeCard.online
                                implicitWidth: 68; implicitHeight: 38
                                text: volumeCard.actual === 0 ? qsTr("恢复") : qsTr("静音")
                                onClicked: {
                                    if (volumeCard.actual > 0) volumeCard.previous = volumeCard.actual
                                    volumeCard.apply(volumeCard.actual === 0 ? volumeCard.previous : 0)
                                }
                                background: Rectangle { radius: 14; color: parent.down ? AppTheme.actionPressed : AppTheme.surface }
                            }
                        }
                        Slider {
                            id: volumeSlider
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12; topMargin: 46 }
                            height: 38
                            enabled: volumeCard.online
                            from: 0; to: 100; stepSize: 1
                            value: Math.max(0,volumeCard.pending >= 0 ? volumeCard.pending : volumeCard.actual)
                            onMoved: volumeCard.apply(value)
                            background: Rectangle {
                                x: volumeSlider.leftPadding; y: (volumeSlider.height-height)/2
                                width: volumeSlider.availableWidth; height: 6; radius: 3; color: AppTheme.line
                                Rectangle { width: volumeSlider.visualPosition*parent.width; height: 6; radius: 3; color: AppTheme.accent }
                            }
                            handle: Rectangle {
                                x: volumeSlider.leftPadding+volumeSlider.visualPosition*(volumeSlider.availableWidth-width)
                                y: (volumeSlider.height-height)/2; width: 22; height: 22; radius: 11
                                color: AppTheme.surface; border.width: 3; border.color: volumeSlider.enabled ? AppTheme.accent : "#a6adc7"
                            }
                        }
                        Label {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 16; bottomMargin: 10 }
                            font.pixelSize: 12; color: AppTheme.muted; elide: Text.ElideRight
                            text: !popup.wifi.listening ? qsTr("请先开启本机接收") : !volumeCard.online ? qsTr("等待左手连接本机热点并上报音量")
                                : volumeCard.actual === 0 ? qsTr("已静音") : qsTr("手语与中英翻译共用，左手自动保存")
                        }
                    }
                    GloveCard {
                        showDot: false
                        Layout.fillWidth: true
                        visible: popup.feature === 1 && !popup.glass
                        title: "播报音色"
                        MobileSegments {
                            Layout.fillWidth: true
                            implicitHeight: 42
                            enabled: !!popup.wifi.cloud.fresh && popup.wifi.cloud.voice !== undefined && !popup.wifi.cloud.busy
                            labels: ["千夏 · 云端","ESP · 本地"]
                            currentIndex: popup.wifi.cloud.voice ?? -1
                            onActivated: index => popup.wifi.setVoice(index)
                        }
                        Label {
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            color: AppTheme.muted
                            text: "本地音色支持中文，英文译文自动使用千夏。录制和播报结束后可切换。"
                        }
                    }
                    GloveCard {
                        id: speechCard
                        Layout.fillWidth: true
                        visible: popup.feature === 1 && !popup.glass
                        title: "本地中文播报"
                        showDot: false
                        readonly property var dataMap: popup.wifi.cloud
                        readonly property bool available: !!dataMap.fresh && dataMap.speed !== undefined && !dataMap.busy && popup.wifi.speakerVolume >= 0
                        MobileSegments {
                            Layout.fillWidth: true
                            labels: ["小新", "小乐"]
                            enabled: speechCard.available && !!speechCard.dataMap.dual
                            opacity: enabled ? 1 : 0.55
                            currentIndex: speechCard.dataMap.timbre ?? 0
                            onActivated: index => popup.wifi.localSpeech(index)
                        }
                        Label {
                            Layout.fillWidth: true
                            color: AppTheme.muted
                            text: "语速    0 最慢 · 2 默认 · 5 最快"
                        }
                        MobileSegments {
                            Layout.fillWidth: true
                            labels: ["0","1","2","3","4","5"]
                            enabled: speechCard.available
                            opacity: enabled ? 1 : 0.55
                            currentIndex: speechCard.dataMap.speed ?? 2
                            onActivated: index => popup.wifi.localSpeech(2+index)
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Repeater {
                                model: ["试听小新","试听小乐"]
                                delegate: MobileButton {
                                    required property int index
                                    required property string modelData
                                    Layout.fillWidth: true
                                    implicitHeight: 44
                                    text: modelData
                                    enabled: speechCard.available && popup.wifi.speakerVolume>0
                                             && (index === 0 || !!speechCard.dataMap.dual)
                                    onClicked: popup.wifi.localSpeech(8+index)
                                }
                            }
                        }
                        Label {
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            color: AppTheme.muted
                            text: !speechCard.dataMap.fresh ? "等待左手连接"
                                : speechCard.dataMap.speed === undefined ? "请更新左手固件以调节本地语音"
                                : !speechCard.dataMap.dual ? "小乐语音包未加载，请检查左手语音分区"
                                : popup.wifi.speakerVolume === 0 ? "左手已静音，调高音量后可试听"
                                : "两种音色朗读同一句话。试听不改变已选音色，设置由左手保存。"
                        }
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
