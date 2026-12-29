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
    color: AppTheme.background
    palette.window: AppTheme.background
    palette.button: AppTheme.raised
    palette.buttonText: AppTheme.ink
    palette.light: AppTheme.selected
    palette.mid: AppTheme.line
    palette.dark: AppTheme.subtle
    palette.placeholderText: AppTheme.subtle
    font.pixelSize: 14
    palette.windowText: AppTheme.heading
    palette.text: AppTheme.heading
    palette.base: AppTheme.raised
    palette.highlight: AppTheme.primary
    palette.highlightedText: AppTheme.primaryText
    property int currentPage: 1
    readonly property int scrollClearance: 92 // Dock height, bottom inset and content margins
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
    property bool pendingUpdate: false
    readonly property var titles: [qsTr("采集分析"), qsTr("设备"), qsTr("设置")]

    function showPendingUpdate() {
        if (pendingUpdate && !splash.visible && !featurePopup.visible) {
            pendingUpdate = false
            updatePopup.open()
        }
    }

    Settings {
        id: appearance
        location: StandardPaths.writableLocation(StandardPaths.AppConfigLocation) + "/appearance.ini"
        Component.onCompleted: AppTheme.dark = String(value("darkMode", false)) === "true"
    }
    Settings {
        id: appPreferences
        category: "AndroidPreview"
        property string deviceCardOrder: "0,1"
        property string gloveRows: "status,features,data"
        property string glassRows: "features,glass"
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
                ThemeButton {
                    id: themeButton
                    objectName: "themeButton"
                    anchors.right: menuButton.left
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: {
                        AppTheme.dark = !AppTheme.dark
                        appearance.setValue("darkMode", AppTheme.dark)
                        appearance.sync()
                    }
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
                        color: menuButton.down || mainMenu.visible ? AppTheme.pressed : window.color
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }
                    contentItem: Item {
                        Grid {
                            anchors.centerIn: parent
                            columns: 2
                            spacing: 5
                            Repeater {
                                model: 4
                                delegate: Rectangle { width: 3; height: 3; radius: 1.5; color: AppTheme.heading }
                            }
                        }
                    }
                    Menu {
                        id: mainMenu
                        onAboutToShow: currentIndex = -1
                        onClosed: currentIndex = -1
                        exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 120 } }
                        enter: Transition { NumberAnimation { property: "opacity"; to: 1; duration: 120 } }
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
                            Rectangle { anchors.fill: parent; radius: 14; color: AppTheme.surface }
                        }
                        MenuItem {
                            id: calibrationEntry
                            implicitHeight: 45
                            leftPadding: 12
                            text: qsTr("设备校准")
                            contentItem: Label {
                                text: calibrationEntry.text
                                color: AppTheme.ink
                                verticalAlignment: Text.AlignVCenter
                                font.pixelSize: 15
                            }
                            background: Rectangle {
                                radius: 10
                                color: calibrationEntry.down || (calibrationEntry.visualFocus && mainMenu.currentIndex === 0)
                                    ? AppTheme.pressed : AppTheme.surface
                                Behavior on color { ColorAnimation { duration: 100 } }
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
                    id: strip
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
                    // 0 waits for direction, 1 swipes pages, 2 swipes the overview, 3 scrubs the dock.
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
                            const onDock = dock.contains(dock.mapFromItem(tabs, centroid.pressPosition))
                            overview = !onDock && screen?.ownsOverviewSwipe?.(tabs, centroid.pressPosition) ? screen : null
                            gesture = onDock ? 3 : overview ? 0 : 1
                            snap.stop()
                            tabs.dragStart = tabs.pagePosition
                        } else if (gesture === 3) {
                            gesture = 0
                            tabs.goTo(Math.round(tabs.pagePosition))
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
                        if (gesture === 3) {
                            tabs.pagePosition = dock.indexAt(dock.mapFromItem(tabs, centroid.position))
                            return
                        }
                        const dx = activeTranslation.x
                        if (gesture === 0 && dx !== 0)
                            gesture = overview.swipeToPage(dx) ? 1 : 2
                        if (gesture === 2) {
                            overview.moveOverviewSwipe(dx)
                            return
                        }
                        if (gesture !== 1)
                            return
                        const origin = Math.round(tabs.dragStart)
                        const offset = !overview ? dx : origin === 0 ? Math.min(0, dx) : Math.max(0, dx)
                        tabs.pagePosition = Math.max(Math.max(0, origin - 1),
                            Math.min(Math.min(2, origin + 1), tabs.dragStart - offset / tabs.width))
                    }
                }
                FloatingDock {
                    id: dock
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 12
                    width: Math.min(420, parent.width - 40)
                    backdrop: strip
                    position: tabs.pagePosition
                    labels: window.titles
                    onSelected: index => { if (!pageDrag.active) tabs.goTo(index) }
                }
            }
        }
    }
    Component {
        id: historyScreen
        CaptureHistory {
            wifi: receiver
            surfaceColor: window.color
            onBack: if (!pages.busy) pages.popCurrentItem()
            onInspect: record => {
                if (!pages.busy) pages.pushItem(sessionScreen, { record: record })
            }
        }
    }
    Component {
        id: sessionScreen
        CaptureDetails {
            surfaceColor: window.color
            onBack: if (!pages.busy) pages.popCurrentItem()
        }
    }
    Component {
        id: captureScreen
        ScrollView {
            id: scroll
            contentWidth: availableWidth
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            readonly property bool blocksPageSwipe: captureContent.inspecting
            function ownsOverviewSwipe(source, position) {
                return captureContent.belowSelector(source, position)
            }
            function swipeToPage(dx) { return captureContent.viewIndex === 1 && dx < 0 }
            function moveOverviewSwipe(delta) { captureContent.dragSection(delta) }
            function finishOverviewSwipe(cancelled) { captureContent.finishSectionDrag(cancelled) }
            CapturePage {
                id: captureContent
                x: 14; y: 12
                width: Math.min(760, scroll.availableWidth - 28)
                height: implicitHeight
                wifi: receiver
                onOpenHistory: {
                    if (!pages.busy && pages.depth === 1)
                        pages.pushItem(historyScreen)
                }
            }
            contentHeight: captureContent.height + window.scrollClearance
        }
    }
    Component {
        id: deviceScreen
        ScrollView {
            id: scroll
            readonly property bool blocksPageSwipe: deviceContent.blocksPageSwipe
            function swipeToPage(dx) { return deviceContent.section === 0 && dx > 0 }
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
                tint: "#89a0ce"
                modelMode: 0
                viewport: scroll.contentItem as Flickable
                rowOrder: glass ? appPreferences.glassRows : appPreferences.gloveRows
                onRowOrderCommitted: order => {
                    if (glass) appPreferences.glassRows = order
                    else appPreferences.gloveRows = order
                    appPreferences.sync()
                }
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
            contentHeight: deviceContent.height + window.scrollClearance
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
            readonly property bool blocksPageSwipe: settingsContent.interacting
            ControlPanel {
                id: settingsContent
                x: 14; y: 12
                width: Math.min(760, scroll.availableWidth - 28)
                height: implicitHeight
                wifi: receiver
            }
            contentHeight: settingsContent.height + window.scrollClearance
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
        background: Rectangle { color: AppTheme.surface; radius: 22 }
        enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 260 } }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 200 } }
        contentItem: ColumnLayout {
            Label { text: receiver.updateStatus; font.pixelSize: 21; font.bold: true }
            RowLayout {
                Layout.fillWidth: true
                HistoryAction { Layout.fillWidth: true; text: qsTr("稍后"); onClicked: updatePopup.close() }
                HistoryAction {
                    Layout.fillWidth: true
                    text: qsTr("下载")
                    onClicked: { Qt.openUrlExternally(receiver.updateUrl); updatePopup.close() }
                }
            }
        }
    }
}
