import QtQuick
import QtQuick.Controls.Basic

Button {
    id: control
    required property int iconIndex
    required property real selection
    readonly property color accent: ["#247c70", "#5d65a9", "#ad642b"][iconIndex]
    implicitHeight: 58
    padding: 0
    topPadding: 7
    background: Item {
        clip: true
        Rectangle {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: control.selection * parent.height
            radius: 16
            color: "#e3e7e9"
        }
    }
    contentItem: Column {
        spacing: 3
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 26; height: 26
            scale: control.down ? 0.83 : 1
            Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
            Canvas {
                id: glyph
                anchors.fill: parent
                property color neutral: "#767f87"
                property color ink: Qt.rgba(neutral.r + (control.accent.r - neutral.r) * control.selection,
                                            neutral.g + (control.accent.g - neutral.g) * control.selection,
                                            neutral.b + (control.accent.b - neutral.b) * control.selection, 1)
                onInkChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    ctx.strokeStyle = ink
                    ctx.lineWidth = 2
                    ctx.lineCap = "round"
                    ctx.lineJoin = "round"
                    ctx.beginPath()
                    if (control.iconIndex === 0) {
                        ctx.moveTo(4, 4); ctx.lineTo(4, 22); ctx.lineTo(22, 22)
                        ctx.moveTo(9, 17); ctx.lineTo(9, 12)
                        ctx.moveTo(15, 17); ctx.lineTo(15, 7)
                        ctx.moveTo(21, 17); ctx.lineTo(21, 4)
                    } else if (control.iconIndex === 1) {
                        ctx.roundedRect(6, 6, 14, 14, 4, 4)
                        ctx.moveTo(10, 6); ctx.lineTo(10, 2)
                        ctx.moveTo(16, 6); ctx.lineTo(16, 2)
                        ctx.moveTo(10, 20); ctx.lineTo(10, 24)
                        ctx.moveTo(16, 20); ctx.lineTo(16, 24)
                        ctx.moveTo(9, 13); ctx.lineTo(11, 13); ctx.lineTo(13, 10); ctx.lineTo(16, 15); ctx.lineTo(18, 13)
                    } else {
                        for (let i = 0; i < 3; ++i) {
                            const y = 6 + i * 7
                            const x = i === 1 ? 17 : 10
                            ctx.moveTo(4, y); ctx.lineTo(x - 3, y)
                            ctx.moveTo(x + 3, y); ctx.lineTo(22, y)
                            ctx.moveTo(x, y - 2.7); ctx.lineTo(x, y + 2.7)
                        }
                    }
                    ctx.stroke()
                }
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: control.text
            color: glyph.ink
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
    }
}
