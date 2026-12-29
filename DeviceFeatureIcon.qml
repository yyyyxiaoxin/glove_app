import QtQuick

Rectangle {
    id: icon
    required property int feature
    implicitWidth: 42
    implicitHeight: 42
    radius: 14
    color: feature === 0 ? (AppTheme.dark ? "#283955" : "#e5eefb")
                         : (AppTheme.dark ? "#352f50" : "#eceafb")

    Canvas {
        anchors.centerIn: parent
        width: 22
        height: 22
        readonly property color ink: icon.feature === 0 ? (AppTheme.dark ? "#9dc5ff" : "#375f9a")
                                                       : (AppTheme.dark ? AppTheme.purple : "#584da2")
        onInkChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            ctx.strokeStyle = ink
            ctx.lineWidth = 1.6
            ctx.lineCap = "round"
            ctx.lineJoin = "round"
            ctx.beginPath()
            if (icon.feature === 0) {
                ctx.moveTo(5, 5)
                ctx.lineTo(16, 16)
                ctx.lineTo(11, 20)
                ctx.lineTo(11, 2)
                ctx.lineTo(16, 6)
                ctx.lineTo(5, 17)
            } else {
                for (let i = 0; i < 3; ++i) {
                    const y = 5 + 6 * i
                    const x = i === 1 ? 14 : 8
                    ctx.moveTo(3, y)
                    ctx.lineTo(x - 2, y)
                    ctx.moveTo(x + 2, y)
                    ctx.lineTo(19, y)
                    ctx.moveTo(x + 2, y)
                    ctx.arc(x, y, 2, 0, 2 * Math.PI)
                }
            }
            ctx.stroke()
        }
        Connections {
            target: icon
            function onFeatureChanged() { iconCanvas.requestPaint() }
        }
        id: iconCanvas
    }
}
