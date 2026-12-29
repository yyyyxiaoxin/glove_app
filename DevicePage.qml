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
    component PowerReadout: ColumnLayout {
        id: power
        required property bool online
        required property var reading
        required property string heading
        required property string fallback
        property color handColor: "transparent"
        readonly property bool isHand: handColor.a > 0
        readonly property int mv: online ? (reading.mv ?? -1) : -1
        readonly property int level: online ? (reading.percent ?? reading.battery ?? -1) : -1
        readonly property bool charging: online && !!reading.estimatedCharging
        readonly property bool invalid: mv > 4400 || (mv > 0 && mv < 2500)
        spacing: 4
        Row {
            Layout.alignment: power.isHand ? Qt.AlignHCenter : Qt.AlignLeft
            spacing: 6
            Rectangle {
                visible: power.isHand
                anchors.verticalCenter: parent.verticalCenter
                width: 7; height: 7; radius: 4
                color: power.online ? power.handColor : AppTheme.subtle
            }
            Label {
                text: power.heading
                color: power.isHand ? AppTheme.ink : power.online ? AppTheme.positive : AppTheme.muted
                font.pixelSize: power.isHand ? 14 : 16
                font.weight: power.isHand ? Font.DemiBold : Font.Normal
            }
        }
        Label {
            Layout.fillWidth: true
            horizontalAlignment: power.isHand ? Text.AlignHCenter : Text.AlignLeft
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 19
            font.pixelSize: power.isHand ? 27 : 30
            font.bold: true
            text: !power.online ? "—" : power.invalid ? qsTr("电压异常")
                : power.charging ? qsTr("充电中") : power.level >= 0 ? power.level + "%"
                : power.mv > 4200 ? qsTr("检测中") : "—"
            color: power.invalid ? AppTheme.error : power.charging ? AppTheme.positive
                : power.level < 0 ? AppTheme.muted : power.level <= 10 ? AppTheme.error
                : power.level <= 20 ? AppTheme.warning : AppTheme.heading
        }
        Label {
            Layout.fillWidth: true
            horizontalAlignment: power.isHand ? Text.AlignHCenter : Text.AlignLeft
            wrapMode: Text.Wrap
            text: !power.online ? power.fallback : power.mv <= 0 ? qsTr("等待电量")
                : (power.mv / 1000).toFixed(3) + " V"
                  + (power.charging ? qsTr(" · 推测") : power.level >= 0 ? qsTr(" · 估算电量") : "")
            color: power.isHand ? AppTheme.muted : AppTheme.muted
            font.pixelSize: 12
        }
    }
    function axes(offset) {
        const a = board.imu
        if (!live || !a || a.length !== 6) return "—"
        return ["X", "Y", "Z"].map((s,i) => s+" "+Number(a[i+offset]).toFixed(2)).join("    ")
    }
    required property color tint
    required property string cardOrder
    required property int modelMode
    property Flickable viewport
    property string rowOrder
    signal rowOrderCommitted(string order)
    property int section: 0
    property real sectionProgress: 0
    property real sectionDragStart: 0
    property bool sectionDragging: false
    property int viewMode: modelMode
    readonly property bool manipulating: deviceSwipe.active || rows.dragged !== null || cards.draggedCard !== null || !!preview.item?.manipulating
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
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 16
        font.pixelSize: 22
        font.bold: true
        color: AppTheme.ink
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
            readonly property real overviewHeight: deviceOverview.implicitHeight
                + (glassOverview.implicitHeight - deviceOverview.implicitHeight) * slide
            implicitHeight: overviewHeight + (previewHeight - overviewHeight) * page.sectionProgress

            ColumnLayout {
                id: deviceOverview
                y: -overviewViewport.slide * height
                x: -page.sectionProgress * overviewViewport.width
                width: overviewViewport.width
                height: implicitHeight
                visible: page.sectionProgress < 1 && overviewViewport.slide < 1
                spacing: 8
                Image {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: Math.min(148, overviewViewport.width * 0.44)
                    source: "assets/device/glove-pair.png"
                    fillMode: Image.PreserveAspectFit
                    mipmap: true
                }
                RowLayout {
                    Layout.fillWidth: true
                    uniformCellSizes: true
                    spacing: 0
                    Repeater {
                        model: [qsTr("左手"), qsTr("右手")]
                        delegate: PowerReadout {
                            required property int index
                            required property string modelData
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignTop
                            handColor: index === 0 ? "#079e83" : "#7963cf"
                            online: index === 0 ? page.wifi.status.leftSeen : page.wifi.status.rightSeen
                            reading: index === 0 ? page.wifi.status.leftBattery : page.wifi.status.rightBattery
                            heading: modelData + (online ? qsTr(" · 已连接") : qsTr(" · 离线"))
                            fallback: page.wifi.listening ? qsTr("等待姿态帧") : qsTr("本机接收未开启")
                        }
                    }
                }
            }
            property real slide: page.glass ? 1 : 0
            Behavior on slide { NumberAnimation { duration: 210; easing.type: Easing.OutCubic } }
            RowLayout {
                id: glassOverview
                x: deviceOverview.x
                y: (1 - overviewViewport.slide) * deviceOverview.height
                visible: page.sectionProgress < 1 && overviewViewport.slide > 0
                width: deviceOverview.width
                height: implicitHeight
                spacing: 8
                PowerReadout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 130
                    spacing: 8
                    online: page.live
                    reading: page.board
                    heading: page.live ? qsTr("已连接") : page.board.locked ? qsTr("待绑定") : qsTr("等待连接")
                    fallback: page.provision.glassStatus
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
                        color: page.glass === (index === 1) ? page.tint : AppTheme.line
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
            id: rows
            Layout.fillWidth: true
            readonly property var tiles: ({status: modeCard, features: cards, data: dataTile, glass: glassTile})
            readonly property var saved: {
                const defaults = page.glass ? ["features", "glass"] : ["status", "features", "data"]
                const ids = page.rowOrder.split(",")
                return ids.length === defaults.length && defaults.every(k => ids.includes(k)) ? ids : defaults
            }
            property Item dragged: null
            property real dragY: 0
            property var previewOrder: []
            readonly property var order: dragged ? previewOrder : saved
            implicitHeight: topOf("") - page.spacing
            Timer { id: rowSettle; interval: 200 }

            function topOf(key) {
                let top = 0
                for (const id of order) {
                    if (id === key) break
                    top += tiles[id].implicitHeight + page.spacing
                }
                return top
            }

            function moveRow(y) {
                dragY = Math.max(0, Math.min(height - dragged.height, y))
                const key = dragged.rowKey
                const from = order.indexOf(key)
                let to = from
                // Compare the leading edge with each neighbor's target midpoint.
                // The two squares share a single slot, even during a vertical move.
                for (let i = 0; i < order.length; ++i) {
                    const id = order[i]
                    const middle = topOf(id) + tiles[id].implicitHeight / 2
                    if (i < from && dragY < middle) { to = i; break }
                    if (i > from && dragY + dragged.height > middle) to = i
                }
                if (from === to) return
                const next = order.slice()
                next.splice(from, 1)
                next.splice(to, 0, key)
                previewOrder = next
            }

            Rectangle {
                id: modeCard
                readonly property string rowKey: "status"
                height: implicitHeight
                y: rows.dragged === modeCard ? rows.dragY : rows.topOf(rowKey)
                Behavior on y {
                    enabled: rows.dragged !== modeCard && (rows.dragged !== null || rowSettle.running)
                    NumberAnimation { duration: 185; easing.type: Easing.OutCubic }
                }
                z: rows.dragged === modeCard ? 4 : 0
                RowHandle {}
                visible: !page.glass
                width: rows.width
                implicitHeight: statusHeader.implicitHeight + statusValues.implicitHeight + 42
                radius: 22
                color: AppTheme.surface
                readonly property var stateData: page.wifi.cloud
                readonly property bool live: !!stateData.fresh && stateData.voice !== undefined
                readonly property string phase: live ? stateData.phase || "idle" : "offline"
                readonly property color phaseColor: phase === "offline" ? AppTheme.muted
                    : phase === "error" ? AppTheme.error : phase === "recording" ? AppTheme.warning
                    : phase === "idle" || phase === "done" ? AppTheme.positive : AppTheme.accent

                RowLayout {
                    id: statusHeader
                    anchors { top: parent.top; topMargin: 14; left: parent.left; right: parent.right; leftMargin: 16; rightMargin: 16 }
                    spacing: 8
                    Row {
                        spacing: 2
                        Repeater {
                            model: [7, 14, 20, 12, 6]
                            delegate: Rectangle {
                                required property int modelData
                                width: 2.5; height: modelData; radius: 1.25
                                anchors.verticalCenter: parent.verticalCenter
                                color: "#6877d6"
                            }
                        }
                    }
                    Label {
                        Layout.fillWidth: true
                        text: qsTr("双手当前状态")
                        font.pixelSize: 17
                        font.weight: Font.DemiBold
                        color: AppTheme.ink
                        elide: Text.ElideRight
                    }
                    Rectangle {
                        implicitWidth: phaseText.implicitWidth + 28
                        implicitHeight: phaseText.implicitHeight + 10
                        radius: height / 2
                        color: Qt.alpha(modeCard.phaseColor, 0.09)
                        Behavior on color { ColorAnimation { duration: 180 } }
                        Rectangle {
                            x: 10; width: 6; height: 6; radius: 3
                            anchors.verticalCenter: parent.verticalCenter
                            color: modeCard.phaseColor
                        }
                        Label {
                            id: phaseText
                            x: 20
                            anchors.verticalCenter: parent.verticalCenter
                            color: modeCard.phaseColor
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            text: ({"offline":"等待左手上报", "recording":"录制中", "connecting":"连接眼镜",
                                    "draining":"识别中", "synth":"合成中", "playing":"播报中",
                                    "error":"处理失败"})[modeCard.phase] || qsTr("待机")
                        }
                    }
                }
                Row {
                    id: statusValues
                    anchors { left: parent.left; right: parent.right; top: statusHeader.bottom; topMargin: 12; margins: 6 }
                    Repeater {
                        model: [qsTr("工作模式"), qsTr("手语模式"), qsTr("播报音色")]
                        delegate: Item {
                            id: metric
                            required property int index
                            required property string modelData
                            width: statusValues.width / 3
                            implicitHeight: reading.implicitHeight
                            Rectangle {
                                visible: metric.index > 0
                                anchors.verticalCenter: parent.verticalCenter
                                width: 1; height: 30
                                color: AppTheme.line
                            }
                            Column {
                                id: reading
                                width: parent.width
                                spacing: 4
                                Label {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: metric.modelData
                                    color: AppTheme.muted
                                    font.pixelSize: 12
                                }
                                Label {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: parent.width - 8
                                    horizontalAlignment: Text.AlignHCenter
                                    font.pixelSize: 17
                                    minimumPixelSize: 13
                                    fontSizeMode: Text.HorizontalFit
                                    font.weight: Font.DemiBold
                                    color: modeCard.live ? AppTheme.ink : AppTheme.subtle
                                    text: !modeCard.live ? "—" : [modeCard.stateData.translate ? "中英翻译" : "手语识别",
                                        modeCard.stateData.sentence ? "长句" : "单词",
                                        modeCard.stateData.voice ? (modeCard.stateData.timbre === undefined ? "ESP 本地" : modeCard.stateData.timbre ? "本地小乐" : "本地小新") : "千夏"][metric.index]
                                }
                            }
                        }
                    }
                }
            }
            Item {
                id: cards
                readonly property string rowKey: "features"
                height: implicitHeight
                y: rows.dragged === cards ? rows.dragY : rows.topOf(rowKey)
                Behavior on y {
                    enabled: rows.dragged !== cards && (rows.dragged !== null || rowSettle.running)
                    NumberAnimation { duration: 185; easing.type: Easing.OutCubic }
                }
                width: rows.width
                implicitHeight: side
                z: cards.draggedCard ? 5 : 1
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
                    model: [qsTr("蓝牙配网"), qsTr("功能配置")]
                    delegate: ReorderCard {
                        id: featureTile
                        required property int index
                        required property string modelData
                        readonly property string statusText: index === 0
                            ? (page.glass ? qsTr("眼镜 · 上电 3 分钟内配网") : qsTr("通过蓝牙连接 Wi-Fi"))
                            : page.glass ? (page.live ? ["短按转写", "短按切页", "短按回主页", "短按已关闭"][page.board.key] ?? qsTr("IO7 · 等待上报") : qsTr("IO7 · 等待连接"))
                            : page.wifi.cloud.fresh && page.wifi.cloud.buttons !== undefined
                                ? qsTr("按键、音量与音色") : qsTr("等待左手上报")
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
                                color: AppTheme.muted
                                wrapMode: Text.Wrap
                                font.pixelSize: 12
                            }
                        }
                    }
                }
            }
            Rectangle {
                id: glassTile
                readonly property string rowKey: "glass"
                height: implicitHeight
                y: rows.dragged === glassTile ? rows.dragY : rows.topOf(rowKey)
                Behavior on y {
                    enabled: rows.dragged !== glassTile && (rows.dragged !== null || rowSettle.running)
                    NumberAnimation { duration: 185; easing.type: Easing.OutCubic }
                }
                z: rows.dragged === glassTile ? 4 : 0
                RowHandle {}
                visible: page.glass
                width: rows.width
                radius: 22
                color: AppTheme.surface
                implicitHeight: Math.max(208, glassBody.implicitHeight + 32)
                ColumnLayout {
                    id: glassBody
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
                    spacing: 10
                    Label { text: "眼镜状态"; font.pixelSize: 17; font.weight: Font.Medium }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Repeater {
                            model: ["主页", "姿态查看", "采集与转写"]
                            delegate: Rectangle {
                                id: stateChip
                                required property int index
                                required property string modelData
                                readonly property bool selected: page.live && index === (page.board.imuPage ? 1 : page.board.recording ? 2 : 0)
                                Layout.fillWidth: true
                                Layout.preferredWidth: index === 2 ? 115 : 88
                                implicitHeight: 36
                                radius: 12
                                color: selected ? AppTheme.primary : AppTheme.raised
                                Behavior on color { ColorAnimation { duration: 180 } }
                                Label {
                                    anchors.fill: parent
                                    text: stateChip.modelData
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    color: stateChip.selected ? AppTheme.primaryText : AppTheme.muted
                                    font.bold: stateChip.selected
                                    font.pixelSize: 13
                                }
                            }
                        }
                    }
                    MobileButton {
                        visible: !!page.board.locked
                        enabled: !page.board.pairing
                        Layout.fillWidth: true
                        text: page.board.pairing ? "15 秒内长按 IO7 三秒确认" : "绑定此手机"
                        onClicked: page.wifi.pairGlass()
                    }
                    Label {
                        Layout.fillWidth: true
                        wrapMode: Text.WrapAnywhere
                        textFormat: Text.PlainText
                        text: page.live ? (page.board.recording ? "正在转写    " : "最近转写    ") + (page.board.text || "暂无转写") : "等待眼镜连接"
                        font.pixelSize: 15
                    }
                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: AppTheme.line }
                    RowLayout {
                        Layout.fillWidth: true
                        Repeater {
                            model: ["加速度  m/s²", "角速度  °/s"]
                            delegate: ColumnLayout {
                                id: sensor
                                required property string modelData
                                required property int index
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                Label { text: sensor.modelData; color: sensor.index ? AppTheme.purple : AppTheme.positive; font.pixelSize: 12 }
                                Label {
                                    Layout.fillWidth: true
                                    text: page.axes(sensor.index*3).replace(/ +/g, " ")
                                    font.pixelSize: 12
                                    minimumPixelSize: 8
                                    fontSizeMode: Text.HorizontalFit
                                }
                            }
                        }
                    }
                }
            }
            DeviceCard {
                id: dataTile
                readonly property string rowKey: "data"
                height: implicitHeight
                y: rows.dragged === dataTile ? rows.dragY : rows.topOf(rowKey)
                Behavior on y {
                    enabled: rows.dragged !== dataTile && (rows.dragged !== null || rowSettle.running)
                    NumberAnimation { duration: 185; easing.type: Easing.OutCubic }
                }
                z: rows.dragged === dataTile ? 4 : 0
                RowHandle { onTapped: dataTile.click() }
                visible: !page.glass
                text: qsTr("双手数据")
                width: rows.width
                implicitHeight: 208
                padding: 16
                onConfirmed: page.openImuDetails()
                contentItem: ColumnLayout {
                    spacing: 9
                    RowLayout {
                        Label { Layout.fillWidth: true; text: dataTile.text; font.pixelSize: 17; font.weight: Font.Medium }
                        Label { text: "›"; color: AppTheme.muted; font.pixelSize: 20 }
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
                                    text: qsTr("归零 %1/11")
                                        .arg(summary.metrics.calibrated)
                                    color: AppTheme.muted
                                    font.pixelSize: 12
                                }
                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 7
                                    radius: 4
                                    color: AppTheme.line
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
                    Label { text: qsTr("查看 22 路 IMU 实时数据"); color: AppTheme.muted; font.pixelSize: 12 }
                }
            }
        }
    }
    component RowHandle: MouseArea {
        id: handle
        anchors.fill: parent
        pressAndHoldInterval: 300
        property real grabY
        property real pointerY
        property bool held: false
        signal tapped()
        preventStealing: rows.dragged === parent
        onPressed: mouse => {
            held = false
            grabY = mouse.y
        }
        onPressAndHold: mouse => {
            if (rows.dragged || cards.draggedCard) return
            held = true
            rows.previewOrder = rows.saved.slice()
            rows.dragY = parent.y
            rows.dragged = parent
            pointerY = mapToItem(page.viewport, mouse.x, mouse.y).y
            page.wifi.cardDragFeedback()
        }
        onPositionChanged: mouse => {
            if (rows.dragged !== parent) return
            pointerY = mapToItem(page.viewport, mouse.x, mouse.y).y
            rows.moveRow(mapToItem(rows, mouse.x, mouse.y).y - grabY)
        }
        Timer {
            interval: 16
            repeat: true
            running: handle.held && !!page.viewport && rows.dragged === handle.parent
            onTriggered: {
                const flick = page.viewport
                const delta = handle.pointerY < 48 ? -6 : handle.pointerY > flick.height - 86 ? 6 : 0
                if (!delta) return
                flick.contentY = flick.originY + Math.max(0, Math.min(flick.contentHeight - flick.height,
                    flick.contentY - flick.originY + delta))
                rows.moveRow(rows.mapFromItem(flick, 0, handle.pointerY).y - handle.grabY)
            }
        }
        function finish(commit) {
            if (rows.dragged !== parent) return
            rowSettle.restart()
            if (commit) page.rowOrderCommitted(rows.order.join(","))
            rows.dragged = null
        }
        onReleased: finish(true)
        onCanceled: finish(false)
        onClicked: if (!held) tapped()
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
            color: surface.showingPress ? AppTheme.pressed : AppTheme.surface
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
            pressAndHoldInterval: 300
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
