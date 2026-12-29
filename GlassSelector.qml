pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic

Rectangle {
    id: bar
    required property list<string> labels
    required property int currentIndex
    property real indicatorPosition: currentIndex
    property bool followGesture: false
    property color accent: AppTheme.positive
    readonly property bool interacting: drag.pressed
    readonly property real cell: (width - 8) / Math.max(1, labels.length)
    signal selected(int index)

    implicitHeight: 48
    radius: height / 2
    color: AppTheme.track
    border.color: AppTheme.glassEdge

    Item {
        id: lens
        property real position: drag.sliding
            ? Math.max(0, Math.min(bar.labels.length - 1, (drag.mouseX - 4) / bar.cell - 0.5))
            : bar.indicatorPosition
        Behavior on position {
            enabled: !drag.sliding && !bar.followGesture
            SpringAnimation { spring: 4; damping: 0.36; epsilon: 0.002 }
        }
        y: 4
        x: 4 + (position + 0.5) * bar.cell - width / 2
        width: bar.cell * (1 + Math.abs(Math.sin(position * Math.PI)) * 0.08)
        height: bar.height - 8
        scale: bar.interacting ? 0.96 : 1
        Behavior on scale { NumberAnimation { duration: 165; easing.type: Easing.OutCubic } }
        Rectangle {
            anchors.fill: parent
            anchors.topMargin: 2
            anchors.bottomMargin: -2
            radius: height / 2
            color: "#10204347"
        }
        Rectangle {
            anchors.fill: parent
            radius: height / 2
            border.color: AppTheme.glassEdge
            gradient: Gradient {
                GradientStop { position: 0; color: AppTheme.selected }
                GradientStop { position: 1; color: AppTheme.dark ? "#323c4c" : "#ddf8ffff" }
            }
        }
    }
    Row {
        x: 4
        Repeater {
            model: bar.labels
            delegate: Button {
                id: tab
                required property int index
                required property string modelData
                width: bar.cell
                height: bar.height
                text: modelData
                background: null
                Accessible.checkable: true
                Accessible.checked: bar.currentIndex === index
                onClicked: bar.selected(index)
                contentItem: Text {
                    text: tab.text
                    color: Math.round(lens.position) === tab.index ? bar.accent : AppTheme.muted
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }
    }
    MouseArea {
        id: drag
        anchors.fill: parent
        property real start
        property bool sliding: false
        preventStealing: sliding
        onPressed: mouse => start = mouse.x
        onPositionChanged: mouse => {
            if (pressed && Math.abs(mouse.x - start) > 5) sliding = true
        }
        onReleased: mouse => {
            bar.selected(Math.max(0, Math.min(bar.labels.length - 1, Math.floor((mouse.x - 4) / bar.cell))))
            sliding = false
        }
        onCanceled: sliding = false
    }
}
