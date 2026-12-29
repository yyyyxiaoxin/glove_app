pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Page {
    id: page
    FontMetrics { id: axisFont; font.pixelSize: 11 }
    required property GlovePort leftGlove
    required property GlovePort rightGlove
    required property color surfaceColor
    signal back()
    property int selectedChannel: 0
    property int viewIndex: 0
    property real viewPosition: 0

    function clamp(value) { return Math.max(0, Math.min(1, value)) }

    function showView(index) {
        viewIndex = index
        viewSlide.stop()
        viewSlide.to = index
        viewSlide.start()
    }

    NumberAnimation {
        id: viewSlide
        target: page
        property: "viewPosition"
        duration: 240
        easing.type: Easing.OutCubic
    }
    readonly property bool magneticExpanded: selectedChannel === 10
    property real magneticReveal: magneticExpanded ? 1 : 0
    readonly property int channelCount: 11
    readonly property color ink: AppTheme.heading
    readonly property color muted: AppTheme.muted
    readonly property var seriesColors: [AppTheme.positive, AppTheme.purple]
    readonly property var seriesSoftColors: AppTheme.dark ? ["#37675e", "#635785"] : ["#a8d8b9", "#cabbe8"]
    readonly property color accent: AppTheme.accent
    readonly property var handNames: [qsTr("左手"), qsTr("右手")]
    property var frames: [[], []]
    readonly property var statuses: [leftGlove.status, rightGlove.status]
    readonly property var groups: [
        {name: qsTr("加速度"), unit: "m/s^2", field: "values", offset: 0, limit: 20},
        {name: qsTr("角速度"), unit: "°/s", field: "values", offset: 3, limit: 180},
        {name: qsTr("磁场"), unit: "µT", field: "magneticField", offset: 0}
    ]

    function axes(hand, channel, group) {
        const reading = frames[hand][channel]
        return reading && reading[group.field] ? reading[group.field].slice(group.offset, group.offset + 3) : []
    }

    function magnitude(hand, channel, mode) {
        const values = axes(hand, channel, groups[mode])
        return values.length === 3 ? Math.hypot(values[0], values[1], values[2]) : -1
    }

    function formatAxis(value) {
        return Number.isFinite(value) ? value.toFixed(2) : "—"
    }

    function selectChannel(index) {
        selectedChannel = Math.max(0, Math.min(channelCount - 1, index))
    }

    Behavior on magneticReveal {
        NumberAnimation {
            duration: page.magneticExpanded ? 300 : 220
            easing.type: page.magneticExpanded ? Easing.OutBack : Easing.InOutCubic
            easing.overshoot: 1.1
        }
    }

    Timer {
        interval: 120
        repeat: true
        running: page.visible
        triggeredOnStart: true
        onTriggered: {
            page.frames = [page.leftGlove.readings, page.rightGlove.readings]
        }
    }

    background: Rectangle { color: page.surfaceColor }
    header: DetailHeader {
        surfaceColor: page.surfaceColor
        title: qsTr("双手数据")
        onBack: page.back()
    }

    Item {
        id: viewport
        anchors.fill: parent
        clip: true
        readonly property real cardHeight: Math.max(height - 24, chartCard.implicitHeight)

        ScrollView {
            id: scroll
            x: -page.viewPosition * viewport.width
            width: viewport.width
            height: viewport.height
            clip: true
            contentWidth: availableWidth
            contentHeight: content.height + 24
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

            ColumnLayout {
                id: content
                x: Math.round((scroll.availableWidth - width) / 2)
                y: 4
                width: Math.min(640, scroll.availableWidth - 24)
                height: implicitHeight
                spacing: 10

                Rectangle {
                    id: chartCard
                    Layout.fillWidth: true
                    implicitHeight: chartContent.implicitHeight + 30
                    Layout.preferredHeight: viewport.cardHeight
                    radius: 22
                    color: AppTheme.surface

                    ColumnLayout {
                        id: chartContent
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 13
                        spacing: 7

                        Label {
                            Layout.fillWidth: true
                            text: "IMU" + page.selectedChannel
                            color: page.ink
                            font.pixelSize: 21
                            font.bold: true
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12
                            Repeater {
                                model: page.handNames
                                delegate: ColumnLayout {
                                    id: readout
                                    required property int index
                                    required property string modelData
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    spacing: 0

                                    Label {
                                        Layout.fillWidth: true
                                        text: readout.modelData
                                        color: page.accent
                                        font.bold: true
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.topMargin: 7
                                        spacing: 5
                                        Repeater {
                                            model: 2
                                            delegate: ColumnLayout {
                                                id: measure
                                                required property int index
                                                readonly property real value: page.magnitude(readout.index, page.selectedChannel, index)
                                                Layout.fillWidth: true
                                                Layout.preferredWidth: 1
                                                spacing: 2
                                                Label {
                                                    Layout.fillWidth: true
                                                    text: page.groups[measure.index].name
                                                    color: page.seriesColors[measure.index]
                                                    font.pixelSize: 11
                                                }
                                                Label {
                                                    Layout.fillWidth: true
                                                    text: measure.value < 0 ? "—" : measure.value.toFixed(2)
                                                    color: AppTheme.ink
                                                    font.pixelSize: 25
                                                    font.bold: true
                                                    fontSizeMode: Text.HorizontalFit
                                                    minimumPixelSize: 12
                                                }
                                                Label {
                                                    text: page.groups[measure.index].unit
                                                    color: page.muted
                                                    font.pixelSize: 11
                                                }
                                            }
                                        }
                                    }
                                    Repeater {
                                        model: page.groups
                                        delegate: Item {
                                            id: axisGroupSlot
                                            required property int index
                                            required property var modelData
                                            readonly property bool magnetic: index === 2
                                            readonly property real reveal: magnetic ? page.magneticReveal : 1
                                            Layout.fillWidth: true
                                            implicitHeight: (axisGroup.implicitHeight + 4) * Math.max(0, reveal)
                                            visible: !magnetic || reveal > 0
                                            clip: magnetic
                                            opacity: Math.min(1, Math.max(0, reveal))

                                            ColumnLayout {
                                                id: axisGroup
                                                readonly property var values: page.axes(
                                                    readout.index, axisGroupSlot.magnetic ? 10 : page.selectedChannel,
                                                    axisGroupSlot.modelData)
                                                width: parent.width
                                                y: 4
                                                spacing: 1

                                                Label {
                                                    text: axisGroupSlot.modelData.name + " · " + axisGroupSlot.modelData.unit
                                                    color: page.muted
                                                    font.pixelSize: 11
                                                }
                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 2
                                                    Repeater {
                                                        model: ["X", "Y", "Z"]
                                                        delegate: ColumnLayout {
                                                            id: axis
                                                            required property int index
                                                            required property string modelData
                                                            Layout.fillWidth: true
                                                            Layout.preferredWidth: 1
                                                            spacing: 0
                                                            Label {
                                                                text: axis.modelData
                                                                color: page.muted
                                                                font.pixelSize: 10
                                                            }
                                                            Label {
                                                                Layout.fillWidth: true
                                                                text: page.formatAxis(axisGroup.values[axis.index])
                                                                color: page.ink
                                                                font.pixelSize: 12
                                                                fontSizeMode: Text.HorizontalFit
                                                                minimumPixelSize: 9
                                                                font.weight: Font.DemiBold
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: AppTheme.line }

                        ColumnLayout {
                            id: plotArea
                            Layout.fillWidth: true
                            spacing: 7
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 4
                                Label {
                                    text: qsTr("左手")
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignRight
                                    color: page.muted
                                    font.pixelSize: 11
                                }
                                Label {
                                    Layout.preferredWidth: plot.axisWidth
                                    text: "IMU"
                                    horizontalAlignment: Text.AlignHCenter
                                    color: page.muted
                                    font.pixelSize: 11
                                }
                                Label {
                                    text: qsTr("右手")
                                    Layout.fillWidth: true
                                    color: page.muted
                                    font.pixelSize: 11
                                }
                            }

                            Item {
                                id: plot
                                readonly property real rowHeight: Math.max(22, (viewport.height - 350) / page.channelCount)
                                readonly property int axisWidth: 72
                                readonly property real halfWidth: (width - axisWidth) / 2
                                Layout.fillWidth: true
                                implicitHeight: rowHeight * page.channelCount
                                activeFocusOnTab: true
                                Accessible.name: qsTr("IMU 通道选择")
                                Keys.onUpPressed: page.selectChannel(page.selectedChannel - 1)
                                Keys.onDownPressed: page.selectChannel(page.selectedChannel + 1)

                                Rectangle {
                                    width: parent.width
                                    height: plot.rowHeight
                                    y: page.selectedChannel * height
                                    color: AppTheme.raised
                                    radius: 7
                                    Behavior on y { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                }

                                Rectangle {
                                    x: plot.halfWidth + 11
                                    y: plot.rowHeight / 2
                                    width: 2
                                    height: plot.height - plot.rowHeight
                                    radius: 1
                                    color: AppTheme.line
                                }

                                Repeater {
                                    model: page.channelCount
                                    delegate: Item {
                                        id: channel
                                        required property int index
                                        readonly property bool selected: index === page.selectedChannel
                                        width: plot.width
                                        height: plot.rowHeight
                                        y: index * height

                                        Repeater {
                                            model: 2
                                            delegate: Item {
                                                id: bar
                                                required property int index
                                                readonly property var status: page.statuses[index]
                                                x: index === 0 ? 0 : plot.halfWidth + plot.axisWidth
                                                width: plot.halfWidth
                                                height: channel.height

                                                Column {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    x: 2
                                                    width: parent.width - 4
                                                    spacing: 2
                                                    Repeater {
                                                        model: 2
                                                        delegate: Rectangle {
                                                            id: track
                                                            required property int index
                                                            readonly property real value: page.magnitude(bar.index, channel.index, index)
                                                            width: parent.width
                                                            height: Math.max(4, Math.min(12, plot.rowHeight * 0.24))
                                                            radius: height / 2
                                                            color: bar.status.channels[channel.index] === 0 ? (AppTheme.dark ? "#623e45" : "#ebd7d1") : AppTheme.line

                                                            Rectangle {
                                                                x: bar.index === 0 ? track.width - width : 0
                                                                width: track.value < 0 ? 0 : Math.min(track.width,
                                                                    Math.max(2, track.width * track.value / page.groups[track.index].limit))
                                                                height: track.height
                                                                radius: 2
                                                                color: channel.selected ? page.seriesColors[track.index] : page.seriesSoftColors[track.index]
                                                                Behavior on width { NumberAnimation { duration: 105 } }
                                                                Behavior on color { ColorAnimation { duration: 120 } }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                        Label {
                                            x: plot.halfWidth + 24
                                            y: (parent.height - height) / 2 - (channel.selected ? 3 : 0)
                                            text: "IMU" + channel.index
                                            color: channel.selected ? AppTheme.ink : page.muted
                                            font.pixelSize: channel.selected ? 13 : 11
                                            font.bold: channel.selected
                                            Behavior on y { NumberAnimation { duration: 120 } }
                                        }
                                        TapHandler {
                                            onTapped: page.selectChannel(channel.index)
                                        }
                                    }
                                }

                                Item {
                                    x: plot.halfWidth + 3
                                    y: page.selectedChannel * plot.rowHeight + (plot.rowHeight - height) / 2
                                    width: 18
                                    height: 18
                                    Behavior on y { NumberAnimation { duration: 115; easing.type: Easing.OutCubic } }
                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.topMargin: 2
                                        color: AppTheme.action
                                        radius: 9
                                    }
                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.bottomMargin: 2
                                        radius: 9
                                        color: AppTheme.surface
                                        border.color: AppTheme.dark ? "#4a5877" : "#c0c9e8"
                                    }
                                }

                                MouseArea {
                                    id: scrubber
                                    property real trackStart: 0
                                    property point start
                                    property int direction: 0
                                    x: plot.halfWidth
                                    width: plot.axisWidth
                                    height: plot.height
                                    preventStealing: true
                                    onPressed: mouse => {
                                        plot.forceActiveFocus(Qt.MouseFocusReason)
                                        // Use the original track position for this gesture while the readout animates.
                                        trackStart = mapToItem(page, 0, 0).y
                                        start = mapToItem(page, mouse.x, mouse.y)
                                        direction = 0
                                    }
                                    onPositionChanged: mouse => {
                                        if (!pressed)
                                            return
                                        const point = mapToItem(page, mouse.x, mouse.y)
                                        const dx = point.x - start.x
                                        const dy = point.y - start.y
                                        if (direction === 0 && Math.max(Math.abs(dx), Math.abs(dy)) > 9)
                                            direction = Math.abs(dx) > Math.abs(dy) ? 1 : 2
                                        if (direction === 1)
                                            page.viewPosition = page.clamp(-dx / viewport.width)
                                        else if (direction === 2)
                                            page.selectChannel(Math.floor((point.y - trackStart) / plot.rowHeight))
                                    }
                                    onReleased: mouse => {
                                        if (direction === 1)
                                            page.showView(mapToItem(page, mouse.x, mouse.y).x - start.x < -48 ? 1 : 0)
                                        else if (direction === 0)
                                            page.selectChannel(Math.floor(mouse.y / plot.rowHeight))
                                    }
                                    onCanceled: if (direction === 1) page.showView(0)
                                }
                            }
                            Flow {
                                Layout.fillWidth: true
                                spacing: 9
                                Repeater {
                                    model: 2
                                    delegate: Label {
                                        required property int index
                                        text: "● " + page.groups[index].name + "  0–" + page.groups[index].limit + " " + page.groups[index].unit
                                        color: page.seriesColors[index]
                                        font.pixelSize: 11
                                    }
                                }
                            }
                            Label {
                                Layout.fillWidth: true
                                wrapMode: Text.Wrap
                                text: {
                                    const labels = page.statuses.map(status => {
                                        const state = status.channels[page.selectedChannel]
                                        return state === 0 ? qsTr("通道无效")
                                            : state === 1 && status.streaming ? qsTr("实时") : qsTr("等待数据")
                                    })
                                    return qsTr("左手 %1  ·  右手 %2").arg(labels[0]).arg(labels[1])
                                }
                                color: page.muted
                                font.pixelSize: 11
                            }
                            HorizontalSwipe {
                                enabled: !scrubber.pressed
                                onMoved: dx => page.viewPosition = page.clamp(-dx / viewport.width)
                                onFinished: dx => page.showView(dx < -48 ? 1 : 0)
                                onCancelled: page.showView(0)
                            }
                        }
                    }
                    ViewButtons {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 10
                    }
                }
            }
        }

        ScrollView {
            id: axisScroll
            x: (1 - page.viewPosition) * viewport.width
            width: viewport.width
            height: viewport.height
            clip: true
            contentWidth: availableWidth
            contentHeight: axisCard.height + 24
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            GloveCard {
                showDot: false
                title: qsTr("全部轴数据")
                id: axisCard
                x: (axisScroll.availableWidth - width) / 2
                y: 4
                width: Math.min(640, axisScroll.availableWidth - 24)
                height: Math.max(implicitHeight, viewport.cardHeight)

                Repeater {
                    model: page.handNames
                    delegate: ColumnLayout {
                        id: readings
                        required property int index
                        required property string modelData
                        Layout.fillWidth: true
                        spacing: 5

                        Label {
                            text: readings.modelData
                            color: page.ink
                            font.bold: true
                        }
                        Label {
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            text: qsTr("AX–AZ 加速度（m/s^2） · GX–GZ 角速度（°/s）")
                            color: page.muted
                            font.pixelSize: 11
                        }
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 7
                            rowSpacing: Math.max(3, (viewport.cardHeight - 242) / 22 - axisFont.height)
                            columnSpacing: 3
                            Repeater {
                                model: ["IMU", "AX", "AY", "AZ", "GX", "GY", "GZ"]
                                delegate: Label {
                                    required property int index
                                    required property string modelData
                                    Layout.fillWidth: index > 0
                                    Layout.preferredWidth: index > 0 ? 1 : 40
                                    horizontalAlignment: index > 0 ? Text.AlignRight : Text.AlignLeft
                                    text: modelData
                                    color: page.muted
                                    font.pixelSize: 11
                                }
                            }
                            Repeater {
                                model: page.channelCount * 7
                                delegate: Label {
                                    id: dataCell
                                    required property int index
                                    readonly property int channel: Math.floor(index / 7)
                                    readonly property int axis: index % 7 - 1
                                    readonly property var reading: page.frames[readings.index][channel]
                                    Layout.fillWidth: axis >= 0
                                    Layout.preferredWidth: axis >= 0 ? 1 : 40
                                    horizontalAlignment: axis >= 0 ? Text.AlignRight : Text.AlignLeft
                                    text: axis < 0 ? "IMU" + channel : page.formatAxis(reading?.values[axis])
                                    color: axis < 0 ? page.accent : page.ink
                                    font.weight: axis < 0 ? Font.DemiBold : Font.Normal
                                    font.pixelSize: 11
                                    fontSizeMode: Text.HorizontalFit
                                    minimumPixelSize: 8
                                }
                            }
                        }
                        Label {
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            text: {
                                const axes = page.axes(readings.index, 10, page.groups[2])
                                return qsTr("IMU10 磁场（µT）  X %1  Y %2  Z %3")
                                    .arg(page.formatAxis(axes[0])).arg(page.formatAxis(axes[1])).arg(page.formatAxis(axes[2]))
                            }
                            color: page.muted
                            font.pixelSize: 11
                        }
                    }
                }
            }
            ViewButtons {
                parent: axisCard
                anchors.right: axisCard.right
                anchors.top: axisCard.top
                anchors.margins: 13
            }
            HorizontalSwipe {
                onMoved: dx => page.viewPosition = page.clamp(1 - dx / viewport.width)
                onFinished: dx => page.showView(dx > 48 ? 0 : 1)
                onCancelled: page.showView(1)
            }
        }
    }

    component HorizontalSwipe: DragHandler {
        id: swipe
        target: null
        xAxis.enabled: true
        yAxis.enabled: false
        maximumPointCount: 1
        property real distance: 0
        signal moved(real dx)
        signal finished(real dx)
        signal cancelled()
        onActiveChanged: {
            if (!active) {
                finished(distance)
                distance = 0
            }
        }
        onActiveTranslationChanged: if (active) {
            distance = activeTranslation.x
            moved(distance)
        }
        onCanceled: {
            distance = 0
            cancelled()
        }
    }

    component ViewButtons: RowLayout {
        spacing: 4
        Repeater {
            model: [qsTr("IMU 柱状图"), qsTr("全部轴数据")]
            delegate: ToolButton {
                id: viewButton
                required property int index
                required property string modelData
                implicitWidth: 38
                implicitHeight: 34
                text: modelData
                checkable: true
                checked: page.viewIndex === index
                onClicked: page.showView(index)
                background: Rectangle {
                    radius: 10
                    color: viewButton.checked || viewButton.down ? AppTheme.action : "transparent"
                }
                contentItem: Item {
                    Row {
                        anchors.centerIn: parent
                        spacing: 3
                        visible: viewButton.index === 0
                        Repeater {
                            model: [6, 12, 17]
                            delegate: Rectangle {
                                required property int modelData
                                y: 17 - modelData
                                width: 3
                                height: modelData
                                radius: 1.5
                                color: page.accent
                            }
                        }
                    }
                    Column {
                        anchors.centerIn: parent
                        spacing: 3
                        visible: viewButton.index === 1
                        Repeater {
                            model: 3
                            delegate: Rectangle { width: 16; height: 2; radius: 1; color: page.accent }
                        }
                    }
                }
            }
        }
    }
}
