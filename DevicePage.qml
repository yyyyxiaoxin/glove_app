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
    property Item expandedTile: null
    signal cardOrderCommitted(string order)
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
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Repeater {
                model: [qsTr("左手"), qsTr("右手")]
                delegate: ColumnLayout {
                    id: gloveRow
                    required property int index
                    required property string modelData
                    readonly property bool online: index === 0 ? page.wifi.status.leftSeen : page.wifi.status.rightSeen
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: 4

                    Image {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 112
                        source: gloveRow.index === 0 ? "assets/device/glove-left.png" : "assets/device/glove-right.png"
                        fillMode: Image.PreserveAspectFit
                    }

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
        }
        Item {
            id: cards
            Layout.fillWidth: true
            Layout.maximumWidth: 390
            Layout.alignment: Qt.AlignHCenter
            implicitHeight: rowHeight + gap + wideHeight
            readonly property int gap: 10
            readonly property real halfWidth: (width - gap) / 2
            readonly property real rowHeight: halfWidth
            readonly property int wideHeight: 138
            readonly property var order: {
                const values = page.cardOrder.split(",")
                return values.length === 3 && ["0", "1", "2"].every(id => values.includes(id))
                    ? values : ["0", "1", "2"]
            }
            property Item draggedCard: null
            property int dropSlot: -1

            function slotAt(point) {
                if (point.y >= rowHeight + gap / 2)
                    return 2
                return point.x < width / 2 ? 0 : 1
            }

            function commit(card) {
                if (dropSlot !== card.slot) {
                    const next = order.slice()
                    next.splice(card.slot, 1)
                    next.splice(dropSlot, 0, String(card.cardId))
                    page.cardOrderCommitted(next.join(","))
                }
            }

            Rectangle {
                visible: cards.draggedCard !== null
                z: 1
                x: cards.dropSlot === 1 ? cards.halfWidth + cards.gap : 0
                y: cards.dropSlot === 2 ? cards.rowHeight + cards.gap : 0
                width: cards.dropSlot === 2 ? cards.width : cards.halfWidth
                height: cards.dropSlot === 2 ? cards.wideHeight : cards.rowHeight
                color: "#19267b66"
                radius: 22
                border.color: "#26816a"
                border.width: 2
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
                    onClicked: page.openFeature(featureTile, index, text, statusText)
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
            ReorderCard {
                id: dataTile
                text: qsTr("双手数据")
                cardId: 2
                padding: 13
                onClicked: page.openImuDetails()
                contentItem: ColumnLayout {
                    spacing: 9
                    RowLayout {
                        Label { Layout.fillWidth: true; text: dataTile.text; font.pixelSize: 16; font.bold: true }
                        Label { text: "›"; color: "#63717a"; font.pixelSize: 18 }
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
                                    font.pixelSize: 17
                                    font.bold: true
                                }
                                Label {
                                    Layout.fillWidth: true
                                    wrapMode: Text.Wrap
                                    text: qsTr("归零 %1/11\n对齐 %2/11")
                                        .arg(summary.metrics.calibrated).arg(summary.metrics.aligned)
                                    color: "#566569"
                                    font.pixelSize: 10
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
                    Label { Layout.fillWidth: true; wrapMode: Text.Wrap; visible: dataTile.width > 200; text: qsTr("查看 22 路 IMU 实时数据"); color: "#48665f"; font.pixelSize: 12 }
                }
            }
        }
    }
    component ReorderCard: Button {
        id: card
        required property int cardId
        readonly property int slot: cards.order.indexOf(String(cardId))
        readonly property bool lifted: cards.draggedCard === card
        x: slot === 1 ? cards.halfWidth + cards.gap : 0
        y: slot === 2 ? cards.rowHeight + cards.gap : 0
        width: slot === 2 ? cards.width : cards.halfWidth
        height: slot === 2 ? cards.wideHeight : cards.rowHeight
        z: lifted ? 2 : 0
        scale: lifted ? 1.045 : 1
        Behavior on scale { NumberAnimation { duration: 145; easing.type: Easing.OutCubic } }
        transform: Translate {
            x: card.lifted ? reorder.offset.x : 0
            y: card.lifted ? reorder.offset.y : 0
        }
        background: Rectangle {
            radius: 22
            color: card.lifted || reorder.pressed ? "#f2f8f5" : "white"
            border.width: card.lifted ? 1 : 0
            border.color: "#a5c9ba"
        }
        MouseArea {
            id: reorder
            anchors.fill: parent
            property point pressPoint
            property point offset
            property bool held: false
            preventStealing: card.lifted
            onPressed: mouse => {
                pressPoint = mapToItem(cards, mouse.x, mouse.y)
                offset = Qt.point(0, 0)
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
                    offset = Qt.point(point.x - pressPoint.x, point.y - pressPoint.y)
                    cards.dropSlot = cards.slotAt(point)
                }
            }
            onReleased: {
                if (card.lifted) {
                    cards.commit(card)
                    cards.draggedCard = null
                }
            }
            onCanceled: if (card.lifted) cards.draggedCard = null
            onClicked: if (!held && !cards.draggedCard) card.click()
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
