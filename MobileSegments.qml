import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: bar
    required property var labels
    property int currentIndex: 0
    property real indicatorPosition: currentIndex
    property bool animateIndicator: true
    property bool swipeEnabled: false
    readonly property bool interacting: scrubber.pressed
    readonly property bool scrubbing: scrubber.pressed && scrubber.moved
    signal activated(int index)
    implicitHeight: 44
    radius: 22
    color: AppTheme.track
    Rectangle {
        x: 3 + bar.indicatorPosition * width
        y: 3
        width: (bar.width - 6) / bar.labels.length
        height: bar.height - 6
        radius: height / 2
        color: AppTheme.selected
        Behavior on x {
            enabled: bar.animateIndicator
            NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
        }
    }
    RowLayout {
        anchors.fill: parent
        anchors.margins: 3
        spacing: 0
        Repeater {
            model: bar.labels
            delegate: Button {
                id: button
                required property int index
                required property string modelData
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                text: modelData
                background: null
                contentItem: Text {
                    text: button.text
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    color: bar.currentIndex === button.index ? AppTheme.heading : AppTheme.muted
                    font.weight: Font.DemiBold
                }
                onClicked: bar.activated(index)
            }
        }
    }
    MouseArea {
        id: scrubber
        anchors.fill: parent
        enabled: bar.swipeEnabled
        preventStealing: true
        property real startX: 0
        property bool moved: false

        function selectAt(x) {
            const index = Math.floor((x - 3) * bar.labels.length / (width - 6))
            const next = Math.max(0, Math.min(bar.labels.length - 1, index))
            if (next !== bar.currentIndex)
                bar.activated(next)
        }
        onPressed: mouse => {
            startX = mouse.x
            moved = false
        }
        onPositionChanged: mouse => {
            if (pressed && (moved || Math.abs(mouse.x - startX) > 8)) {
                moved = true
                selectAt(mouse.x)
            }
        }
        onReleased: mouse => selectAt(mouse.x)
    }
}
