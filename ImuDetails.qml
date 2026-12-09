pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Page {
    id: page
    required property GlovePort leftGlove
    required property GlovePort rightGlove
    required property color surfaceColor
    signal back()
    property int selectedChannel: 0
    property int metric: 0
    readonly property bool magneticExpanded: selectedChannel === 10
    property real magneticReveal: magneticExpanded ? 1 : 0
    readonly property int channelCount: 11
    readonly property color ink: "#18342d"
    readonly property color muted: "#526963"
    readonly property color green: "#147557"
    readonly property var hands: [leftGlove, rightGlove]
    readonly property var handNames: [qsTr("左手"), qsTr("右手")]
    property var frames: [[], []]
    readonly property var statuses: [leftGlove.status, rightGlove.status]
    readonly property var groups: [
        {name: qsTr("加速度"), unit: "m/s²", field: "values", offset: 0, limit: 20},
        {name: qsTr("角速度"), unit: "°/s", field: "values", offset: 3, limit: 180},
        {name: qsTr("磁场"), unit: "µT", field: "magneticField", offset: 0}
    ]

    function axes(hand, channel, group) {
        const reading = frames[hand][channel]
        return reading && reading[group.field] ? reading[group.field].slice(group.offset, group.offset + 3) : []
    }

    function magnitude(hand, channel) {
        const values = axes(hand, channel, groups[metric])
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
    header: ToolBar {
        implicitHeight: 54
        background: Rectangle { color: page.surfaceColor }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            spacing: 3
            ToolButton {
                id: backButton
                readonly property bool feedbackActive: down || backFeedback.running
                implicitWidth: 46
                implicitHeight: 46
                padding: 0
                text: qsTr("返回")
                onClicked: if (!backFeedback.running) backFeedback.start()
                Timer {
                    id: backFeedback
                    interval: 100
                    onTriggered: page.back()
                }
                background: Rectangle {
                    radius: 15
                    color: backButton.feedbackActive || backButton.visualFocus
                           ? "#dce0e3" : page.surfaceColor
                    Behavior on color { ColorAnimation { duration: 90 } }
                }
                contentItem: Item {
                    Item {
                        anchors.centerIn: parent
                        width: 18
                        height: 18
                        scale: backButton.feedbackActive ? 0.86 : 1
                        Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                        Rectangle { x: 2; y: 8; width: 15; height: 2; radius: 1; color: page.ink }
                        Rectangle {
                            x: 2; y: 8; width: 8; height: 2; radius: 1; color: page.ink
                            transformOrigin: Item.Left
                            rotation: -45
                        }
                        Rectangle {
                            x: 2; y: 8; width: 8; height: 2; radius: 1; color: page.ink
                            transformOrigin: Item.Left
                            rotation: 45
                        }
                    }
                }
            }
            Label {
                Layout.fillWidth: true
                text: qsTr("双手数据")
                color: page.ink
                font.pixelSize: 23
                font.bold: true
            }
        }
    }

    ScrollView {
        id: scroll
        anchors.fill: parent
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
                Layout.fillWidth: true
                implicitHeight: chartContent.implicitHeight + 26
                radius: 22
                color: "white"

                ColumnLayout {
                    id: chartContent
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: 13
                    spacing: 7

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Label {
                            Layout.fillWidth: true
                            text: "IMU" + page.selectedChannel
                            color: page.ink
                            font.pixelSize: 21
                            font.bold: true
                        }
                        MobileSegments {
                            Layout.preferredWidth: 144
                            implicitHeight: 32
                            labels: [page.groups[0].name, page.groups[1].name]
                            currentIndex: page.metric
                            onActivated: index => page.metric = index
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Repeater {
                            model: page.handNames
                            delegate: ColumnLayout {
                                id: readout
                                required property int index
                                required property string modelData
                                readonly property real total: page.magnitude(index, page.selectedChannel)
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                spacing: 0

                                Label {
                                    Layout.fillWidth: true
                                    text: readout.modelData
                                    color: page.green
                                    font.bold: true
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.topMargin: 4
                                    spacing: 4
                                    Label {
                                        text: readout.total < 0 ? "—" : readout.total.toFixed(2)
                                        color: page.ink
                                        font.pixelSize: 30
                                        font.bold: true
                                    }
                                    Label {
                                        Layout.alignment: Qt.AlignBaseline
                                        Layout.fillWidth: true
                                        text: page.groups[page.metric].unit
                                        color: page.muted
                                        font.pixelSize: 12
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
                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: "#e6eeea" }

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
                        readonly property int rowHeight: 21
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
                            color: "#edf7f0"
                            radius: 7
                            Behavior on y { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        }

                        Rectangle {
                            x: plot.halfWidth + 11
                            y: plot.rowHeight / 2
                            width: 2
                            height: plot.height - plot.rowHeight
                            radius: 1
                            color: "#d9e6de"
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
                                        readonly property real value: page.magnitude(index, channel.index)
                                        readonly property real fraction: Math.min(1, value / page.groups[page.metric].limit)
                                        readonly property var status: page.statuses[index]
                                        x: index === 0 ? 0 : plot.halfWidth + plot.axisWidth
                                        width: plot.halfWidth
                                        height: channel.height

                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width - 4
                                            x: 2
                                            height: 4
                                            radius: 2
                                            color: bar.status.channels[channel.index] === 0 ? "#ebd7d1" : "#e8eeeb"

                                            Rectangle {
                                                x: bar.index === 0 ? parent.width - width : 0
                                                width: bar.value < 0 ? 0 : Math.max(2, parent.width * bar.fraction)
                                                height: parent.height
                                                radius: 2
                                                color: channel.selected ? "#11704c" : "#a8d8b9"
                                                Behavior on width { NumberAnimation { duration: 105 } }
                                                Behavior on color { ColorAnimation { duration: 120 } }
                                            }
                                        }
                                    }
                                }
                                Label {
                                    x: plot.halfWidth + 24
                                    y: (parent.height - height) / 2 - (channel.selected ? 3 : 0)
                                    text: "IMU" + channel.index
                                    color: channel.selected ? "#121b16" : page.muted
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
                                color: "#d1e4d9"
                                radius: 9
                            }
                            Rectangle {
                                anchors.fill: parent
                                anchors.bottomMargin: 2
                                radius: 9
                                color: "white"
                                border.color: "#bed7ca"
                            }
                        }

                        MouseArea {
                            id: scrubber
                            property real trackStart: 0
                            x: plot.halfWidth
                            width: plot.axisWidth
                            height: plot.height
                            preventStealing: true
                            onPressed: mouse => {
                                plot.forceActiveFocus(Qt.MouseFocusReason)
                                // Use the original track position for this gesture while the readout animates.
                                trackStart = mapToItem(page, 0, 0).y
                                page.selectChannel(Math.floor(mouse.y / plot.rowHeight))
                            }
                            onPositionChanged: mouse => {
                                if (pressed) {
                                    const y = mapToItem(page, mouse.x, mouse.y).y - trackStart
                                    page.selectChannel(Math.floor(y / plot.rowHeight))
                                }
                            }
                        }
                    }
                    Label {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        text: qsTr("拖动白点选择通道 · 柱长表示合量（0–%1 %2）")
                            .arg(page.groups[page.metric].limit).arg(page.groups[page.metric].unit)
                        color: page.muted
                        font.pixelSize: 11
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
                }
            }

            GloveCard {
                title: qsTr("手套校准")
                Layout.fillWidth: true

                Repeater {
                    model: page.hands
                    delegate: ColumnLayout {
                        id: calibration
                        required property int index
                        required property GlovePort modelData
                        readonly property var metrics: page.statuses[index]
                        Layout.fillWidth: true
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            Label {
                                Layout.fillWidth: true
                                text: page.handNames[calibration.index]
                                color: page.ink
                                font.bold: true
                            }
                            Label {
                                text: calibration.metrics.calibrating ? qsTr("采样中…")
                                    : qsTr("归零 %1/11  ·  对齐 %2/11")
                                        .arg(calibration.metrics.calibrated).arg(calibration.metrics.aligned)
                                color: page.muted
                                font.pixelSize: 12
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            MobileButton {
                                Layout.fillWidth: true
                                implicitHeight: 40
                                text: qsTr("张手归零")
                                enabled: calibration.metrics.streaming && !calibration.metrics.calibrating
                                onClicked: calibration.modelData.calibrate()
                            }
                            MobileButton {
                                Layout.fillWidth: true
                                implicitHeight: 40
                                text: qsTr("抬指对齐")
                                enabled: calibration.metrics.streaming && !calibration.metrics.calibrating
                                         && calibration.metrics.calibrated > 0
                                onClicked: calibration.modelData.calibrateAxes()
                            }
                        }
                        Label {
                            Layout.fillWidth: true
                            visible: text.length > 0
                            text: calibration.metrics.error || ""
                            wrapMode: Text.Wrap
                            font.pixelSize: 12
                            color: "#9b451f"
                        }
                    }
                }
            }

            GloveCard {
                title: qsTr("全部轴数据")
                Layout.fillWidth: true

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
                            text: qsTr("AX–AZ 加速度（m/s²） · GX–GZ 角速度（°/s）")
                            color: page.muted
                            font.pixelSize: 11
                        }
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 7
                            rowSpacing: 5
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
                                    color: axis < 0 ? page.green : page.ink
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
        }
    }
}
