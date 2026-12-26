pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Effects
import QtCore

ApplicationWindow {
    id: window
    width: 420
    height: 800
    visible: true
    title: qsTr("双手姿态")
    color: "#eff1f3"
    font.pixelSize: 14
    palette.windowText: "#193832"
    palette.text: "#193832"
    palette.base: "#f0f6f4"
    palette.highlight: "#207b6d"
    palette.highlightedText: "white"
    property int currentPage: 1
    signal switchGloveMode()
    property int queuedAction: 0
    function gloveAction(action) {
        if (action !== 2 && action !== 3) return
        if (featurePopup.visible) {
            queuedAction = action
            featurePopup.dismiss()
            return
        }
        if (pages.depth !== 1 || pages.busy) return
        if (action === 3) pages.pushItem(calibrationScreen)
        else switchGloveMode()
    }
    property int resetSequence: 0
    property bool pendingUpdate: false
    readonly property var titles: [qsTr("采集分析"), qsTr("设备"), qsTr("设置")]
    readonly property color tint: Qt.hsla(appPreferences.hue, 0.43, 0.89, 1)

    function showPendingUpdate() {
        if (pendingUpdate && !splash.visible && !featurePopup.visible) {
            pendingUpdate = false
            updatePopup.open()
        }
    }

    Settings {
        id: appPreferences
        category: "AndroidPreview"
        property real hue: 0.45
        property int modelMode: 0
        property string deviceCardOrder: "0,1"
    }
    GlovePort { id: leftReceiver; role: "left" }
    GlovePort { id: rightReceiver; role: "right" }
    GloveWifi {
        id: receiver
        left: leftReceiver
        right: rightReceiver
        Component.onCompleted: { setListening(true); checkUpdate(true) }
        property int lastEvent: -1
        onChanged: {
            const state = cloud
            if (!state.fresh || !state.buttons || !Number.isFinite(state.mode_events)) { lastEvent = -1; return }
            const n = state.mode_events ?? 0
            if (lastEvent >= 0 && n > lastEvent && Qt.application.state === Qt.ApplicationActive)
                window.gloveAction(state.buttons[state.mode_gpio - 4])
            lastEvent = n
        }
        onUpdateAvailable: {
            window.pendingUpdate = true
            window.showPendingUpdate()
        }
    }
    GloveProvisioning { id: provisioning }

    StackView {
        id: pages
        anchors.fill: parent
        clip: true
        enabled: !splash.visible
        layer.enabled: featurePopup.visible
        layer.effect: MultiEffect {
            autoPaddingEnabled: false
            blurEnabled: true
            blurMax: 24
            blur: Math.min(1, featurePopup.progress) * 0.8
        }
        initialItem: mainScreen
        pushEnter: Transition {
            NumberAnimation { property: "x"; from: pages.width; to: 0; duration: 340; easing.type: Easing.OutCubic }
        }
        pushExit: Transition {
            NumberAnimation { property: "x"; from: 0; to: -pages.width * 0.22; duration: 340; easing.type: Easing.OutCubic }
        }
        popEnter: Transition {
            NumberAnimation { property: "x"; from: -pages.width * 0.22; to: 0; duration: 280; easing.type: Easing.OutCubic }
        }
        popExit: Transition {
            NumberAnimation { property: "x"; from: 0; to: pages.width; duration: 280; easing.type: Easing.OutCubic }
        }
    }
    Shortcut {
        sequences: ["Back", "Escape"]
        enabled: pages.depth > 1 && !updatePopup.visible && !splash.visible
        onActivated: pages.popCurrentItem()
    }
    Component {
        id: imuScreen
        ImuDetails {
            leftGlove: leftReceiver
            rightGlove: rightReceiver
            surfaceColor: window.color
            onBack: if (pages.depth > 1) pages.popCurrentItem()
        }
    }
    Component {
        id: calibrationScreen
        DeviceCalibration {
            leftGlove: leftReceiver
            rightGlove: rightReceiver
            surfaceColor: window.color
            onBack: if (pages.depth > 1) pages.popCurrentItem()
        }
    }
    Component {
        id: mainScreen
        Page {
            background: Rectangle { color: window.color }
            header: ToolBar {
                implicitHeight: 62
                background: Rectangle { color: window.color }
                Label {
                    anchors.left: parent.left
                    anchors.leftMargin: 19
                    anchors.verticalCenter: parent.verticalCenter
                    text: window.titles[window.currentPage]
                    font.pixelSize: 27
                    font.bold: true
                }
                ToolButton {
                    id: menuButton
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: 46
                    implicitHeight: 46
                    text: qsTr("更多功能")
                    onClicked: mainMenu.visible ? mainMenu.close() : mainMenu.open()
                    background: Rectangle {
                        radius: 14
                        color: menuButton.down || mainMenu.visible ? "#dce0e3" : "transparent"
                    }
                    contentItem: Item {
                        Grid {
                            anchors.centerIn: parent
                            columns: 2
                            spacing: 5
                            Repeater {
                                model: 4
                                delegate: Rectangle { width: 3; height: 3; radius: 1.5; color: "#193832" }
                            }
                        }
                    }
                    Menu {
                        id: mainMenu
                        x: menuButton.width - width
                        y: menuButton.height
                        width: 160
                        padding: 5
                        background: Item {
                            Rectangle {
                                anchors.fill: parent
                                anchors.topMargin: 3
                                anchors.bottomMargin: -3
                                radius: 15
                                color: "#120b1920"
                            }
                            Rectangle { anchors.fill: parent; radius: 14; color: "white" }
                        }
                        MenuItem {
                            id: calibrationEntry
                            implicitHeight: 45
                            leftPadding: 12
                            text: qsTr("设备校准")
                            contentItem: Label {
                                text: calibrationEntry.text
                                color: "#202624"
                                verticalAlignment: Text.AlignVCenter
                                font.pixelSize: 15
                            }
                            background: Rectangle {
                                radius: 10
                                color: calibrationEntry.highlighted || calibrationEntry.down ? "#eff1f3" : "transparent"
                            }
                            onTriggered: {
                                mainMenu.close()
                                if (pages.depth === 1 && !pages.busy)
                                    Qt.callLater(() => pages.pushItem(calibrationScreen))
                            }
                        }
                    }
                }
            }
            footer: ToolBar {
                implicitHeight: 65
                background: Rectangle { color: window.color }
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 8
                    Repeater {
                        model: window.titles
                        delegate: MobileNavButton {
                            required property int index
                            required property string modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            text: modelData
                            iconIndex: index
                            selection: Math.max(0, 1 - Math.abs(index - tabs.pagePosition))
                            onClicked: if (!pageDrag.active) tabs.goTo(index)
                        }
                    }
                }
            }
            Item {
                id: tabs
                Connections {
                    target: window
                    function onSwitchGloveMode() {
                        tabs.goTo(1)
                        screens.itemAt(1).item.toggleMode()
                    }
                }
                property real pagePosition: 1
                property real dragStart: 1
                anchors.fill: parent
                clip: true

                function goTo(index) {
                    snap.stop()
                    window.currentPage = index
                    snap.to = index
                    snap.start()
                }

                NumberAnimation {
                    id: snap
                    target: tabs
                    property: "pagePosition"
                    duration: 240
                    easing.type: Easing.OutCubic
                }
                Row {
                    x: -tabs.pagePosition * tabs.width
                    Repeater {
                        id: screens
                        model: [captureScreen, deviceScreen, settingsScreen]
                        delegate: Loader {
                            required property Component modelData
                            width: tabs.width
                            height: tabs.height
                            sourceComponent: modelData
                        }
                    }
                }
                DragHandler {
                    id: pageDrag
                    // 0 waits for direction, 1 changes tabs, 2 changes the device overview.
                    property int gesture: 0
                    property var overview: null
                    target: null
                    xAxis.enabled: true
                    yAxis.enabled: false
                    maximumPointCount: 1
                    enabled: active || !screens.itemAt(window.currentPage)?.item?.blocksPageSwipe
                    onActiveChanged: {
                        if (active) {
                            const screen = screens.itemAt(window.currentPage)?.item
                            overview = screen?.ownsOverviewSwipe?.(tabs, centroid.pressPosition) ? screen : null
                            gesture = overview ? 0 : 1
                            snap.stop()
                            tabs.dragStart = tabs.pagePosition
                        } else if (gesture === 1) {
                            gesture = 0
                            const offset = tabs.pagePosition - tabs.dragStart
                            tabs.goTo(Math.max(0, Math.min(2, Math.round(tabs.dragStart)
                                + (Math.abs(offset) > 0.26 ? Math.sign(offset) : 0))))
                        } else if (gesture === 2) {
                            gesture = 0
                            overview.finishOverviewSwipe(false)
                        }
                    }
                    onCanceled: {
                        if (gesture === 2)
                            overview.finishOverviewSwipe(true)
                    }
                    onActiveTranslationChanged: if (active && tabs.width > 0) {
                        const dx = activeTranslation.x
                        if (gesture === 0 && dx !== 0)
                            gesture = overview.overviewSection === 0 && dx > 0 ? 1 : 2
                        if (gesture === 2) {
                            overview.moveOverviewSwipe(dx)
                            return
                        }
                        if (gesture !== 1)
                            return
                        const origin = Math.round(tabs.dragStart)
                        const offset = overview ? Math.max(0, dx) : dx
                        tabs.pagePosition = Math.max(Math.max(0, origin - 1),
                            Math.min(Math.min(2, origin + 1), tabs.dragStart - offset / tabs.width))
                    }
                }
            }
        }
    }
    Component {
        id: captureScreen
        ScrollView {
            id: scroll
            contentWidth: availableWidth
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            CapturePage {
                id: captureContent
                x: 14; y: 12
                width: Math.min(760, scroll.availableWidth - 28)
                height: implicitHeight
                wifi: receiver
            }
            contentHeight: captureContent.height + 24
        }
    }
    Component {
        id: deviceScreen
        ScrollView {
            id: scroll
            readonly property bool blocksPageSwipe: deviceContent.blocksPageSwipe
            readonly property int overviewSection: deviceContent.section
            function toggleMode() {
                deviceContent.glass = false
                deviceContent.selectSection(1 - deviceContent.section)
            }
            function moveOverviewSwipe(delta) { deviceContent.dragSection(delta) }
            function finishOverviewSwipe(cancelled) { deviceContent.finishSectionDrag(cancelled) }
            function ownsOverviewSwipe(source, position) {
                return deviceContent.ownsOverviewSwipe(source, position)
            }
            contentWidth: availableWidth
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            DevicePage {
                id: deviceContent
                provision: provisioning
                x: Math.round((scroll.availableWidth - width) / 2); y: 12
                width: Math.min(760, scroll.availableWidth - 28)
                height: implicitHeight
                leftGlove: leftReceiver
                rightGlove: rightReceiver
                wifi: receiver
                tint: window.tint
                modelMode: appPreferences.modelMode
                cardOrder: appPreferences.deviceCardOrder
                onCardOrderCommitted: order => {
                    appPreferences.deviceCardOrder = order
                    appPreferences.sync()
                }
                expandedTile: featurePopup.originTile
                onOpenFeature: (tile, index, title, status) => {
                    featurePopup.glass = glass
                    featurePopup.present(tile, index, title, status)
                }
                onOpenImuDetails: if (pages.depth === 1 && !pages.busy) pages.pushItem(imuScreen)
                onSectionChanged: {
                    const flick = scroll.contentItem as Flickable
                    if (flick)
                        flick.contentY = flick.originY
                }
            }
            contentHeight: deviceContent.height + 24
            Binding {
                target: scroll.contentItem as Flickable
                property: "interactive"
                value: !deviceContent.manipulating
            }
        }
    }
    Component {
        id: settingsScreen
        ScrollView {
            id: scroll
            contentWidth: availableWidth
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            ControlPanel {
                id: settingsContent
                x: 14; y: 12
                width: Math.min(760, scroll.availableWidth - 28)
                height: implicitHeight
                wifi: receiver
                preferences: appPreferences
                onResetView: ++window.resetSequence
            }
            contentHeight: settingsContent.height + 24
        }
    }
    GloveSplash {
        id: splash
        anchors.fill: parent
        z: 1
        onFinished: window.showPendingUpdate()
    }
    DeviceFeaturePopup {
        id: featurePopup
        wifi: receiver
        provision: provisioning
        onGloveAction: action => window.gloveAction(action)
        onClosed: {
            const action = window.queuedAction
            window.queuedAction = 0
            if (action) Qt.callLater(() => window.gloveAction(action))
            else window.showPendingUpdate()
        }
    }
    Popup {
        id: updatePopup
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(parent.width - 32, 380)
        modal: true
        padding: 18
        background: Rectangle { color: "white"; radius: 22 }
        enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 260 } }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 200 } }
        contentItem: ColumnLayout {
            Label { text: receiver.updateStatus; font.pixelSize: 21; font.bold: true }
            RowLayout {
                Layout.fillWidth: true
                MobileButton { Layout.fillWidth: true; text: qsTr("稍后"); onClicked: updatePopup.close() }
                MobileButton {
                    Layout.fillWidth: true
                    primary: true
                    text: qsTr("下载")
                    onClicked: { Qt.openUrlExternally(receiver.updateUrl); updatePopup.close() }
                }
            }
        }
    }
}
