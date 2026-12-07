import QtQuick

Canvas {
    id: overlay
    required property var points
    required property rect videoRect
    readonly property var chains: [
        [0, 1, 2, 3, 4], [0, 5, 6, 7, 8], [5, 9, 10, 11, 12],
        [9, 13, 14, 15, 16], [13, 17, 18, 19, 20], [17, 0]
    ]

    onPointsChanged: requestPaint()
    onVideoRectChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        ctx.clearRect(0, 0, width, height)
        if (points.length !== 21)
            return

        function px(i) { return videoRect.x + points[i].x * videoRect.width }
        function py(i) { return videoRect.y + points[i].y * videoRect.height }
        ctx.strokeStyle = "#72f2ba"
        ctx.lineWidth = 2
        ctx.lineCap = "round"
        ctx.lineJoin = "round"
        for (const chain of chains) {
            ctx.beginPath()
            ctx.moveTo(px(chain[0]), py(chain[0]))
            for (let i = 1; i < chain.length; ++i)
                ctx.lineTo(px(chain[i]), py(chain[i]))
            ctx.stroke()
        }

        ctx.fillStyle = "#e4fff2"
        for (let i = 0; i < points.length; ++i) {
            ctx.beginPath()
            ctx.arc(px(i), py(i), 2.7, 0, 2 * Math.PI)
            ctx.fill()
        }
    }
}
