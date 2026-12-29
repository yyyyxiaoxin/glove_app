pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    id: chart
    required property var records
    property bool playback: false
    property int pinned: -1
    readonly property bool scrubbing: probe.pressed
    readonly property bool inspecting: pinned >= 0
    // Stage updates rebuild the history list even when the plotted measurements are unchanged.
    readonly property string seriesKey: JSON.stringify(samples.map(r => [r.session, r.received, value(r)]))
    readonly property string latestSession: records[0]?.session || ""
    function value(record) { return playback ? record?.timing?.start_ms : record?.latency_ms }
    function dismiss() {
        detail.close()
        pinned = -1
    }
    onSeriesKeyChanged: if (inspecting) dismiss()
    onLatestSessionChanged: if (inspecting) dismiss()
    onVisibleChanged: if (!visible && pinned >= 0) dismiss()
    // The receiver prepends each completed session. Plot oldest first, without inventing gaps.
    readonly property var samples: {
        const result = []
        for (const record of records) {
            if (Number.isFinite(value(record)) && value(record) >= 0)
                result.unshift(record)
            if (result.length === 30) break
        }
        return result
    }
    readonly property int count: samples.length
    readonly property real ceiling: Math.max(100, Math.ceil(Math.max(...samples.map(r => value(r))) / 100) * 100)
    function indexAt(x) {
        return Math.max(0, Math.min(count - 1, Math.round((x - 6) / Math.max(1, width - 12) * (count - 1))))
    }
    readonly property int cursor: inspecting ? pinned : count - 1
    readonly property var current: samples[cursor]
    implicitHeight: 164
    visible: count > 0

    function pointX(i) { return count <= 1 ? width / 2 : 6 + (width - 12) * i / (count - 1) }
    function pointY(i) { return 96 - 88 * (value(samples[i]) ?? 0) / ceiling }

    Label {
        anchors.left: parent.left
        anchors.right: latency.left
        anchors.rightMargin: 6
        text: chart.inspecting ? (chart.current?.received || qsTr("第 %1 次").arg(chart.cursor + 1))
                               : (chart.playback ? qsTr("最近 %1 次播报") : qsTr("最近 %1 次识别")).arg(chart.count)
        font.pixelSize: 13
        color: AppTheme.muted
        elide: Text.ElideLeft
    }
    Label {
        id: latency
        anchors.right: parent.right
        font.bold: true
        color: AppTheme.purple
        text: (chart.value(chart.current) ?? "—") + " ms"
    }
    Canvas {
        id: plot
        y: 28
        width: chart.width; height: 106
        property var series: chart.samples
        readonly property color grid: AppTheme.dark ? AppTheme.line : "#e9ebf0"
        readonly property color curve: AppTheme.dark ? AppTheme.purple : "#8164cd"
        onGridChanged: requestPaint()
        onCurveChanged: requestPaint()
        onSeriesChanged: requestPaint()
        onWidthChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            if (!series.length) return
            ctx.lineWidth = 1
            ctx.strokeStyle = grid
            for (let y = 8; y <= 96; y += 44) {
                ctx.beginPath()
                ctx.moveTo(0, y)
                ctx.lineTo(width, y)
                ctx.stroke()
            }
            ctx.beginPath()
            ctx.moveTo(chart.pointX(0), chart.pointY(0))
            for (let i = 1; i < series.length; ++i)
                ctx.lineTo(chart.pointX(i), chart.pointY(i))
            ctx.lineJoin = "round"
            ctx.strokeStyle = curve
            ctx.lineWidth = 2.5
            ctx.stroke()
            ctx.lineTo(chart.pointX(series.length - 1), 96)
            ctx.lineTo(chart.pointX(0), 96)
            ctx.closePath()
            const gradient = ctx.createLinearGradient(0, 0, 0, 96)
            gradient.addColorStop(0, "#567955cf")
            gradient.addColorStop(1, "#037955cf")
            ctx.fillStyle = gradient
            ctx.fill()
        }
    }
    Rectangle {
        x: chart.pointX(chart.cursor)
        y: plot.y
        height: plot.height
        width: 1
        color: "#c5b9ea"
        visible: chart.inspecting
    }
    Rectangle {
        x: chart.pointX(chart.cursor) - width / 2
        y: plot.y + chart.pointY(chart.cursor) - height / 2
        width: 12; height: 12; radius: 6
        color: plot.curve
        border.width: 2; border.color: AppTheme.glassEdge
    }
    Label {
        anchors.bottom: parent.bottom
        width: parent.width
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font.pixelSize: 12
        color: AppTheme.muted
        text: chart.inspecting || chart.count === 1 ? (chart.current?.text || "")
              : qsTr("由早到晚 · 点击或拖动查看时延")
    }
    MouseArea {
        id: probe
        y: plot.y
        width: parent.width
        height: plot.height
        property real startX
        property real startY
        property int previous: -1
        property bool horizontal: false
        preventStealing: horizontal
        onPressed: mouse => {
            previous = chart.pinned
            startX = mouse.x
            startY = mouse.y
            horizontal = false
            chart.pinned = chart.indexAt(mouse.x)
        }
        onPositionChanged: mouse => {
            if (!pressed || !chart.inspecting) return
            const dx = Math.abs(mouse.x - startX)
            if (dx > 4 && dx > Math.abs(mouse.y - startY)) horizontal = true
            if (horizontal) chart.pinned = chart.indexAt(mouse.x)
        }
        onCanceled: {
            horizontal = false
            if (chart.inspecting) chart.pinned = previous
        }
        onReleased: mouse => {
            horizontal = false
            // A new acquisition may have reset the cursor while the finger was down.
            if (!chart.inspecting) return
            chart.pinned = chart.indexAt(mouse.x)
            if (!chart.playback) return
            const above = chart.mapToItem(null, 0, plot.y).y
            const below = chart.Window.height - above - plot.height
            const showAbove = above >= 248 || above > below
            detail.height = Math.min(240, Math.max(96, (showAbove ? above : below) - 16))
            detail.x = Math.max(0, Math.min(chart.width - detail.width, chart.pointX(chart.cursor) - detail.width / 2))
            detail.y = showAbove ? plot.y - detail.height - 6 : plot.y + plot.height + 6
            breakdown.contentItem.contentY = 0
            detail.open()
        }
    }
    Popup {
        id: detail
        width: Math.min(278, chart.width)
        padding: 14
        modal: false
        closePolicy: Popup.CloseOnPressOutside | Popup.CloseOnEscape
        onClosed: chart.pinned = -1
        background: Rectangle {
            radius: 18
            color: AppTheme.dark ? "#292a3c" : "#fcfafaff"
            border.color: AppTheme.dark ? "#595476" : "#cbc5eb"
        }
        contentItem: ColumnLayout {
            spacing: 6
            RowLayout {
                Layout.fillWidth: true
                Label { Layout.fillWidth: true; text: qsTr("停录至开始播报"); font.pixelSize: 13; color: AppTheme.purple }
                Label { text: (chart.value(chart.current) ?? "—") + " ms"; font.bold: true; font.pixelSize: 18; color: AppTheme.purple }
            }
            Label {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                textFormat: Text.PlainText
                text: (chart.current?.received || "").slice(11) + "   " + (chart.current?.text || "")
                elide: Text.ElideRight
                font.pixelSize: 13
            }
            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: AppTheme.line }
            ScrollView {
                id: breakdown
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 0
                clip: true
                contentWidth: availableWidth
                contentHeight: times.implicitHeight
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                TimingBreakdown {
                    id: times
                    width: breakdown.availableWidth - 6
                    result: detail.visible ? chart.current || ({}) : ({})
                    compact: true
                }
            }
        }
    }
}
