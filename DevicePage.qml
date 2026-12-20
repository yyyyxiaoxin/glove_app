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
    property bool glass: false
    readonly property var board: wifi.glassState
    readonly property bool live: !!board.online
    readonly property bool watching: visible && glass && Qt.application.state === Qt.ApplicationActive
    onWatchingChanged: if (wifi) wifi.watchGlass(watching)
    Component.onDestruction: if (glass && wifi) wifi.watchGlass(false)
    function axes(offset) {
        const a = board.imu
        if (!live || !a || a.length !== 6) return "—"
        return ["X", "Y", "Z"].map((s,i) => s+" "+Number(a[i+offset]).toFixed(2)).join("    ")
    }
    required property color tint
    required property string cardOrder
    required property int modelMode
    property int section: 0
    property real sectionProgress: 0
    property real sectionDragStart: 0
    property bool sectionDragging: false
    property int viewMode: modelMode
    readonly property bool manipulating: deviceSwipe.active || cards.draggedCard !== null || !!preview.item?.manipulating
    readonly property bool blocksPageSwipe: manipulating || sectionDragging
        || sectionMode.interacting || !!preview.item?.scrubbing
    property Item expandedTile: null
    property bool preparePreview: false
    signal cardOrderCommitted(string order)
    signal openImuDetails()
    signal openFeature(Item tile, int index, string title, string status)
    spacing: 14

    function ownsOverviewSwipe(source, position) {
        return overviewViewport.contains(overviewViewport.mapFromItem(source, position))
    }

    MobileSegments {
        id: sectionMode
        Layout.fillWidth: true
        swipeEnabled: true
        labels: [qsTr("设备状态"), qsTr("3D 显示")]
        currentIndex: page.section
        indicatorPosition: page.sectionProgress
        animateIndicator: false
        onActivated: index => page.selectSection(index)
    }
    function selectSection(index) {
        if (index === 1)
            preparePreview = true
        sectionSnap.stop()
        section = index
        sectionSnap.to = index
        sectionSnap.start()
    }

    function dragSection(delta) {
        if (!sectionDragging) {
            sectionSnap.stop()
            preparePreview = true
            sectionDragStart = sectionProgress
            sectionDragging = true
        }
        sectionProgress = Math.max(0, Math.min(1, sectionDragStart - delta / overviewViewport.width))
    }

    function finishSectionDrag(cancelled) {
        if (!sectionDragging)
            return
        sectionDragging = false
        const delta = sectionProgress - sectionDragStart
        selectSection(!cancelled && Math.abs(delta) > 0.23 ? (delta > 0 ? 1 : 0) : section)
    }

    NumberAnimation {
        id: sectionSnap
        target: page
        property: "sectionProgress"
        duration: 230
        easing.type: Easing.OutCubic
    }

    Timer {
        interval: 400
        running: page.visible && !page.preparePreview
        onTriggered: page.preparePreview = true
    }
    Label {
        Layout.fillWidth: true
        text: page.glass ? "glass_controller 1" : "Sign Language Translation Glove 1"
        wrapMode: Text.Wrap
        font.pixelSize: 22
        font.bold: true
        color: "#183331"
    }
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 14
        Item {
            id: overviewViewport
            Layout.fillWidth: true
            Layout.bottomMargin: 12 * (1 - page.sectionProgress)
            clip: true
            readonly property real previewHeight: preview.item ? preview.item.implicitHeight : 408
            implicitHeight: deviceOverview.implicitHeight
                + (previewHeight - deviceOverview.implicitHeight) * page.sectionProgress

            RowLayout {
                id: deviceOverview
                y: -overviewViewport.slide * height
                x: -page.sectionProgress * overviewViewport.width
                width: overviewViewport.width
                height: implicitHeight
                visible: page.sectionProgress < 1 && overviewViewport.slide < 1
                spacing: 8
                ColumnLayout {
                    Layout.preferredWidth: 116
                    Layout.maximumWidth: 116
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 20

                    Repeater {
                        model: [qsTr("左手"), qsTr("右手")]
                        delegate: ColumnLayout {
                            id: gloveRow
                            required property int index
                            required property string modelData
                            readonly property bool online: index === 0 ? page.wifi.status.leftSeen : page.wifi.status.rightSeen
                            readonly property var battery: index === 0 ? page.wifi.status.leftBattery : page.wifi.status.rightBattery
                            readonly property int level: battery.percent
                            readonly property color tone: battery.mv > 4200 ? "#ba3939" : level < 0 ? "#586961" : level <= 10 ? "#ba3939" : level <= 20 ? "#ad5800" : "#137558"
                            Layout.fillWidth: true
                            spacing: 5

                            Label {
                                text: gloveRow.modelData
                                font.pixelSize: 18
                                font.weight: Font.Medium
                            }
                            RowLayout {
                                spacing: 7
                                Rectangle {
                                    implicitWidth: 19
                                    implicitHeight: 11
                                    radius: 3
                                    color: "transparent"
                                    border.color: gloveRow.tone
                                    Rectangle {
                                        x: 2; y: 2; height: 7; radius: 1
                                        width: 15 * Math.max(0, gloveRow.level) / 100
                                        color: gloveRow.tone
                                    }
                                    Rectangle {
                                        x: 19; y: 3; width: 2; height: 5; radius: 1
                                        color: gloveRow.tone
                                    }
                                }
                                Label {
                                    text: gloveRow.level >= 0 ? qsTr("约 %1%").arg(gloveRow.level)
                                          : gloveRow.battery.mv > 4200 ? qsTr("电压偏高")
                                          : gloveRow.battery.mv >= 0 ? qsTr("电压异常")
                                          : gloveRow.online ? qsTr("等待电量") : "—"
                                    color: gloveRow.tone
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                }
                            }
                            Label {
                                visible: gloveRow.battery.mv > 0
                                text: (gloveRow.battery.mv / 1000).toFixed(3) + " V"
                                color: "#586961"
                                font.pixelSize: 12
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
                    }
                }

                Image {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 200
                    Layout.preferredHeight: 177
                    Layout.alignment: Qt.AlignVCenter
                    source: "assets/device/glove-pair.png"
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }
            }
            property real slide: page.glass ? 1 : 0
            Behavior on slide { NumberAnimation { duration: 210; easing.type: Easing.OutCubic } }
            RowLayout {
                x: deviceOverview.x
                y: (1 - overviewViewport.slide) * height
                visible: page.sectionProgress < 1 && overviewViewport.slide > 0
                width: deviceOverview.width
                height: deviceOverview.height
                spacing: 8
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 130
                    spacing: 8
                    Label {
                        text: page.live ? qsTr("已连接") : page.board.locked ? qsTr("待绑定") : qsTr("等待连接")
                        color: page.live ? "#137558" : "#586961"
                        font.pixelSize: 16
                    }
                    Label {
                        text: page.live && page.board.battery >= 0 ? page.board.battery + "%" : "—"
                        font.pixelSize: 30
                        font.bold: true
                    }
                    Label {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        text: page.live ? (page.board.mv ? (page.board.mv/1000).toFixed(3) + " V" : qsTr("未读到电压"))
                            + (page.board.battery < 0 ? qsTr(" · 待核对") : qsTr(" · 估算电量"))
                            : page.provision.glassStatus
                        color: "#586961"
                        font.pixelSize: 12
                    }
                }
                Image {
                    Layout.preferredWidth: Math.min(155, overviewViewport.width * 0.4)
                    Layout.preferredHeight: 163
                    source: "assets/device/glass-controller.png"
                    fillMode: Image.PreserveAspectFit
                    mipmap: true
                }
            }
            DragHandler {
                id: deviceSwipe
                enabled: page.section === 0 && !page.sectionDragging && !page.provision.busy
                target: null
                xAxis.enabled: false
                property bool swapped: false
                onActiveChanged: if (!active) swapped = false
                onActiveTranslationChanged: {
                    if (active && !swapped && Math.abs(activeTranslation.y) > 34) {
                        swapped = true
                        page.glass = !page.glass
                    }
                }
            }
            Column {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: page.sectionProgress === 0
                spacing: 5
                Repeater {
                    model: 2
                    Rectangle {
                        required property int index
                        width: 5
                        height: 5
                        radius: 3
                        color: page.glass === (index === 1) ? page.tint : "#cbd8d3"
                    }
                }
            }
            Loader {
                id: preview
                x: (1 - page.sectionProgress) * overviewViewport.width
                width: overviewViewport.width
                height: overviewViewport.previewHeight
                active: page.preparePreview
                asynchronous: true
                visible: page.sectionProgress > 0 && status === Loader.Ready
                sourceComponent: ColumnLayout {
                    spacing: 4
                    readonly property bool manipulating: handView.manipulating || handMode.scrubbing
                    readonly property bool scrubbing: handMode.interacting
                    Hand3DView {
                        id: handView
                        Layout.fillWidth: true
                        Layout.preferredHeight: 360
                        leftGlove: page.leftGlove
                        rightGlove: page.rightGlove
                        viewMode: page.viewMode
                        onOverviewSwipeMoved: delta => page.dragSection(delta)
                        onOverviewSwipeFinished: cancelled => page.finishSectionDrag(cancelled)
                        tint: page.viewMode === 2 ? "#eae3fa" : page.tint
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        MobileButton {
                            text: qsTr("重置视角")
                            onClicked: handView.reset()
                        }
                        Item { Layout.fillWidth: true }
                        MobileSegments {
                            id: handMode
                            Layout.preferredWidth: 190
                            Layout.minimumWidth: 135
                            Layout.maximumWidth: 190
                            Layout.fillWidth: true
                            implicitHeight: 38
                            swipeEnabled: true
                            labels: [qsTr("双手"), qsTr("左手"), qsTr("右手")]
                            currentIndex: page.viewMode
                            onActivated: index => page.viewMode = index
                        }
                    }
                }
            }
            BusyIndicator {
                x: preview.x + (preview.width - width) / 2
                y: (overviewViewport.height - height) / 2
                visible: page.sectionProgress > 0 && preview.status === Loader.Loading
                running: visible
            }
        }
        Item {
            id: cards
            Layout.fillWidth: true
            implicitHeight: side
            z: 1
            readonly property int gap: 10
            readonly property real side: (width - gap) / 2
            readonly property var order: {
                // Ignore the wide card ID in layouts saved by earlier versions.
                const squares = page.cardOrder.split(",").filter(id => id === "0" || id === "1")
                return squares.length === 2 && squares[0] !== squares[1] ? squares : ["0", "1"]
            }
            property Item draggedCard: null
            property int dropSlot: -1
            Timer {
                id: settling
                interval: 190
            }

            function slotAt(point) {
                // The gap above the full-width card still belongs to the square row.
                if (point.y < -page.spacing || point.y >= side + page.spacing)
                    return -1
                return point.x < width / 2 ? 0 : 1
            }

            function commit() {
                if (dropSlot >= 0 && dropSlot !== draggedCard.slot)
                    page.cardOrderCommitted(order.slice().reverse().join(","))
            }

            Rectangle {
                visible: cards.draggedCard !== null && cards.dropSlot >= 0
                x: cards.dropSlot === 1 ? cards.side + cards.gap : 0
                width: cards.side
                height: width
                color: "#162c4039"
                radius: 22
            }

            Repeater {
                model: [qsTr("蓝牙配网"), qsTr("按键操作与映射")]
                delegate: ReorderCard {
                    id: featureTile
                    required property int index
                    required property string modelData
                    readonly property string statusText: index === 0
                        ? (page.glass ? qsTr("眼镜 · 上电 3 分钟内配网") : qsTr("通过蓝牙连接 Wi-Fi"))
                        : page.glass ? (page.live ? ["短按转写", "短按切页", "短按回主页", "短按已关闭"][page.board.key] : qsTr("IO7 · 等待连接"))
                        : page.wifi.cloud.fresh && page.wifi.cloud.buttons !== undefined
                            ? qsTr("已收到按键状态") : qsTr("等待左手上报")
                    text: modelData
                    cardId: index
                    padding: 13
                    opacity: page.expandedTile === featureTile ? 0 : 1
                    onConfirmed: page.openFeature(featureTile, index, text, statusText)
                    contentItem: ColumnLayout {
                        spacing: 5
                        DeviceFeatureIcon { feature: featureTile.index }
                        Item { Layout.fillHeight: true }
                        Label {
                            Layout.fillWidth: true
                            text: featureTile.text
                            wrapMode: Text.Wrap
                            font.pixelSize: 16
                            font.weight: Font.Medium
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
        GloveCard {
            visible: page.glass
            Layout.fillWidth: true
            title: qsTr("眼镜状态")
            Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: page.live ? (page.board.imuPage ? qsTr("姿态页") : qsTr("主页"))
                      + (page.board.recording ? qsTr("  ·  正在转写") : qsTr("  ·  未录音"))
                      : page.board.locked ? (page.board.pairing ? qsTr("请在 15 秒内长按 IO7 三秒确认") : qsTr("首次查看需在眼镜上确认绑定"))
                      : qsTr("等待眼镜上线，请确认两台设备已接入同一局域网")
                color: "#147358"
                font.weight: Font.Medium
            }
            MobileButton {
                visible: !!page.board.locked
                enabled: !page.board.pairing
                text: qsTr("绑定此手机")
                onClicked: page.wifi.pairGlass()
            }
            Label { text: qsTr("最近转写"); color: "#586961"; font.pixelSize: 13 }
            Label {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                wrapMode: Text.WrapAnywhere
                text: page.live ? (page.board.text || qsTr("暂无转写")) : "—"
                font.pixelSize: 16
            }
            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: "#e5ece9" }
            Label {
                text: page.live && !page.board.imu ? qsTr("IMU 未检测到") : qsTr("IMU")
                font.weight: Font.DemiBold
            }
            Repeater {
                model: [qsTr("加速度 · m/s^2"), qsTr("角速度 · °/s")]
                delegate: ColumnLayout {
                    id: sensorRow
                    required property string modelData
                    required property int index
                    Layout.fillWidth: true
                    Label { text: sensorRow.modelData; color: sensorRow.index ? "#7250a4" : "#137558"; font.pixelSize: 13 }
                    Label { Layout.fillWidth: true; wrapMode: Text.Wrap; text: page.axes(sensorRow.index*3) }
                }
            }
        }
        DeviceCard {
            id: dataTile
            visible: !page.glass
            text: qsTr("双手数据")
            Layout.fillWidth: true
            implicitHeight: 208
            padding: 16
            onConfirmed: page.openImuDetails()
            contentItem: ColumnLayout {
                spacing: 9
                RowLayout {
                    Label { Layout.fillWidth: true; text: dataTile.text; font.pixelSize: 17; font.weight: Font.Medium }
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
    component DeviceCard: Button {
        id: surface
        property bool pointerPressed: false
        property bool lifted: false
        signal confirmed()
        readonly property bool showingPress: !lifted && (down || pointerPressed || pressFeedback.running)
        scale: lifted ? 1.055 : showingPress ? 0.96 : 1
        Behavior on scale {
            NumberAnimation {
                duration: surface.lifted || surface.showingPress ? 105 : 210
                easing.type: surface.lifted || surface.showingPress ? Easing.OutCubic : Easing.OutBack
            }
        }
        background: Rectangle {
            radius: 22
            color: surface.showingPress ? "#e2e5e8" : "white"
            Behavior on color { ColorAnimation { duration: 85 } }
        }
        onClicked: if (!pressFeedback.running) {
            pressFeedback.start()
            surface.confirmed()
        }
        Timer {
            id: pressFeedback
            interval: 75
        }
    }

    component ReorderCard: DeviceCard {
        id: card
        required property int cardId
        readonly property int slot: cards.order.indexOf(String(cardId))
        lifted: cards.draggedCard === card
        pointerPressed: reorder.pressed && !reorder.held
        readonly property int previewSlot: cards.draggedCard && cards.dropSlot >= 0 && !lifted
            ? 1 - cards.dropSlot : slot
        x: lifted ? reorder.dragPosition.x : previewSlot * (cards.side + cards.gap)
        y: lifted ? reorder.dragPosition.y : 0
        width: cards.side
        height: width
        z: lifted ? 2 : 1
        Behavior on x {
            enabled: !card.lifted && (cards.draggedCard !== null || settling.running)
            NumberAnimation { duration: 190; easing.type: Easing.OutCubic }
        }
        Behavior on y {
            enabled: !card.lifted && settling.running
            NumberAnimation { duration: 190; easing.type: Easing.OutCubic }
        }
        MouseArea {
            id: reorder
            anchors.fill: parent
            property point grabOffset
            property point dragPosition
            property bool held: false
            preventStealing: card.lifted
            onPressed: mouse => {
                const point = mapToItem(cards, mouse.x, mouse.y)
                grabOffset = Qt.point(point.x - card.x, point.y - card.y)
                dragPosition = Qt.point(card.x, card.y)
                held = false
            }
            onPressAndHold: {
                held = true
                cards.dropSlot = card.slot
                cards.draggedCard = card
                page.wifi.cardDragFeedback()
            }
            onPositionChanged: mouse => {
                if (card.lifted) {
                    const point = mapToItem(cards, mouse.x, mouse.y)
                    dragPosition = Qt.point(point.x - grabOffset.x, point.y - grabOffset.y)
                    cards.dropSlot = cards.slotAt(point)
                }
            }
            onReleased: mouse => {
                if (card.lifted) {
                    cards.dropSlot = cards.slotAt(mapToItem(cards, mouse.x, mouse.y))
                    settling.restart()
                    cards.commit()
                    cards.draggedCard = null
                }
            }
            onCanceled: if (card.lifted) {
                settling.restart()
                cards.draggedCard = null
            }
            onClicked: if (!held && !cards.draggedCard) card.click()
        }
    }

}
