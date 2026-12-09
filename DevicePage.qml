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
    required property string cardOrder
    required property int modelMode
    property int section: 0
    property int viewMode: modelMode
    readonly property bool manipulating: cards.draggedCard !== null || !!preview.item?.manipulating
    readonly property bool blocksPageSwipe: manipulating || photoTouch.active
        || sectionMode.interacting || !!preview.item?.scrubbing
    property Item expandedTile: null
    property bool preparePreview: false
    signal cardOrderCommitted(string order)
    signal openImuDetails()
    signal openFeature(Item tile, int index, string title, string status)
    spacing: 14

    function ownsOverviewSwipe(source, position) {
        return deviceOverview.visible && deviceOverview.contains(deviceOverview.mapFromItem(source, position))
    }

    MobileSegments {
        id: sectionMode
        Layout.fillWidth: true
        swipeEnabled: true
        labels: [qsTr("设备状态"), qsTr("3D 显示")]
        currentIndex: page.section
        onActivated: index => page.selectSection(index)
    }
    function selectSection(index) {
        if (index === 1)
            preparePreview = true
        section = index
    }

    Timer {
        interval: 400
        running: page.visible && !page.preparePreview
        onTriggered: page.preparePreview = true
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
        spacing: 14
        RowLayout {
            id: deviceOverview
            visible: page.section === 0
            Layout.fillWidth: true
            Layout.bottomMargin: 12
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
                                implicitWidth: 24
                                implicitHeight: 24
                                radius: 12
                                color: "transparent"
                                border.width: 2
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
            PointHandler {
                id: photoTouch
                property point start
                property point displacement

                onActiveChanged: {
                    if (active) {
                        start = point.scenePosition
                        displacement = Qt.point(0, 0)
                    } else if (displacement.x < -48
                               && -displacement.x > 1.5 * Math.abs(displacement.y)) {
                        page.selectSection(1)
                    }
                }
                onPointChanged: if (active) {
                    displacement = Qt.point(point.scenePosition.x - start.x,
                                            point.scenePosition.y - start.y)
                }
            }
        }
        Loader {
            id: preview
            Layout.fillWidth: true
            Layout.preferredHeight: item ? item.implicitHeight : 0
            active: page.preparePreview
            asynchronous: true
            visible: page.section === 1 && status === Loader.Ready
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
            Layout.alignment: Qt.AlignHCenter
            visible: page.section === 1 && preview.status === Loader.Loading
            running: visible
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
                        ? qsTr("通过蓝牙连接 Wi-Fi")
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
        DeviceCard {
            id: dataTile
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
