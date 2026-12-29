import QtQuick
import QtQuick.Controls.Basic

ToolButton {
    id: toggle
    implicitWidth: 46
    implicitHeight: 46
    padding: 0
    text: AppTheme.dark ? qsTr("切换到白天模式") : qsTr("切换到夜间模式")
    Accessible.name: text
    ToolTip.text: text
    ToolTip.visible: hovered && !down
    ToolTip.delay: 650
    background: Rectangle {
        radius: 14
        color: toggle.down || toggle.visualFocus ? AppTheme.pressed : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }
    }
    contentItem: Item {
        id: glyph
        property real phase: AppTheme.dark ? 1 : 0
        Behavior on phase { NumberAnimation { duration: 290; easing.type: Easing.InOutCubic } }
        scale: toggle.down ? 0.84 : 1
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        // The icon shows the mode available on the next tap.
        Canvas {
            anchors.centerIn: parent
            width: 24; height: 24
            opacity: 1 - glyph.phase
            rotation: -45 * glyph.phase
            onPaint: {
                const ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                ctx.strokeStyle = "#304461"
                ctx.lineWidth = 1.85
                ctx.lineJoin = "round"
                ctx.beginPath()
                ctx.moveTo(10, 3)
                ctx.bezierCurveTo(7, 11, 14, 17, 21, 14)
                ctx.bezierCurveTo(19, 23, 6, 24, 3.4, 14.4)
                ctx.bezierCurveTo(2, 9, 5.5, 4.2, 10, 3)
                ctx.closePath()
                ctx.stroke()
            }
        }
        Item {
            anchors.centerIn: parent
            width: 24; height: 24
            opacity: glyph.phase
            rotation: 60 * (glyph.phase - 1)
            Rectangle {
                anchors.centerIn: parent
                width: 11; height: width; radius: width / 2
                color: "transparent"
                border.width: 1.8
                border.color: "#f3cb85"
            }
            Repeater {
                model: 8
                delegate: Item {
                    required property int index
                    anchors.fill: parent
                    rotation: index * 45
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 1; width: 1.8; height: 3.5; radius: 1
                        color: "#f3cb85"
                    }
                }
            }
        }
    }
}
