pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import "CaptureSessions.js" as Sessions

ColumnLayout {
    id: page
    required property GloveWifi wifi
    readonly property var cloud: wifi.cloud
    readonly property var result: {
        const live = cloud.result
        const latest = records[0]
        if (cloud.session && latest?.session === cloud.session) return latest
        if (live?.text && (!live.session || live.session === cloud.session)) return live
        if (!cloud.fresh || cloud.phase === "idle") return latest || ({})
        return ({})
    }
    readonly property var records: wifi.history
    property int viewIndex: 0
    readonly property bool inspecting: views.interacting || latencyPlot.scrubbing
    readonly property color ink: AppTheme.ink
    readonly property color muted: AppTheme.muted
    readonly property color accent: AppTheme.purple
    readonly property var timing: {
        let count = 0
        let total = 0
        for (const record of records) {
            if (Sessions.duration(record.timing?.start_ms)) {
                ++count
                total += record.timing.start_ms
            }
        }
        return { count, average: count ? Math.round(total / count) : 0 }
    }
    readonly property string captureKeys: cloud.buttons === undefined ? "GPIO4"
        : cloud.buttons.map((action, index) => action === 1 ? "GPIO" + (index + 4) : "")
                       .filter(key => key.length > 0).join(" / ")
    spacing: 14

    function phaseLabel(phase) {
        switch (phase) {
        case "connecting": return "正在连接眼镜"
        case "synth": return "正在合成语音"
        case "recording": return qsTr("正在采集")
        case "draining": return qsTr("上传并等待翻译")
        case "playing": return qsTr("翻译已返回 · 手套播报中")
        case "error": return qsTr("本次处理失败")
        case "done": return qsTr("识别完成")
        case "idle": return qsTr("等待采集")
        default: return phase || qsTr("等待上报")
        }
    }

    signal openHistory()
    property real progress: 0
    property real dragStart: 0
    property bool dragging: false
    function belowSelector(source, position) {
        return views.mapFromItem(source, position).y >= views.height
    }
    function selectView(index) {
        settle.stop()
        viewIndex = index
        settle.to = index
        settle.start()
    }
    function dragSection(dx) {
        if (!dragging) {
            settle.stop()
            dragStart = progress
            dragging = true
        }
        progress = Math.max(0, Math.min(1, dragStart - dx / Math.max(1, width)))
    }
    function finishSectionDrag(cancelled) {
        dragging = false
        const delta = progress - dragStart
        selectView(!cancelled && Math.abs(delta) > 0.23 ? (delta > 0 ? 1 : 0) : viewIndex)
    }
    NumberAnimation {
        id: settle
        target: page
        property: "progress"
        duration: 230
        easing.type: Easing.OutCubic
    }
    readonly property bool connected: !!cloud.fresh
    onConnectedChanged: {
        if (connected) bounce.restart()
        else {
            bounce.stop()
            heroCard.scale = 1
        }
    }
    readonly property bool ready: !!cloud.fresh && !!cloud.ready
    readonly property bool waiting: !!cloud.fresh && (cloud.phase === "recording" || cloud.phase === "draining")
    readonly property var shown: waiting ? ({}) : result
    Item {
        id: heroCard
        Layout.fillWidth: true
        SequentialAnimation {
            id: bounce
            NumberAnimation { target: heroCard; property: "scale"; to: 0.968; duration: 90; easing.type: Easing.OutQuad }
            NumberAnimation { target: heroCard; property: "scale"; to: 1.022; duration: 145; easing.type: Easing.OutCubic }
            NumberAnimation { target: heroCard; property: "scale"; to: 1; duration: 300; easing.type: Easing.OutBack }
        }
        implicitHeight: hero.implicitHeight + 18
        ColumnLayout {
            id: hero
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 7 }
            spacing: 12
            RowLayout {
                Layout.fillWidth: true
                spacing: 7
                Rectangle {
                    id: liveDot
                    implicitWidth: 9; implicitHeight: 9; radius: 5
                    color: page.connected ? "#07986c" : AppTheme.subtle
                    Behavior on color { ColorAnimation { duration: 280 } }
                    SequentialAnimation on opacity {
                        running: page.visible && page.waiting
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.35; duration: 510 }
                        NumberAnimation { to: 1; duration: 510 }
                        onStopped: liveDot.opacity = 1
                    }
                }
                Label {
                    Layout.fillWidth: true
                    text: !page.cloud.fresh ? "等待手套连接" : page.ready ? "云端模型在线" : "手套已连接 · 模型未就绪"
                    color: page.ready ? AppTheme.positive : AppTheme.ink
                    font.bold: true
                    font.pixelSize: 14
                    wrapMode: Text.Wrap
                }
                Button {
                    id: recordsButton
                    text: qsTr("翻译记录  ›")
                    implicitHeight: 40
                    horizontalPadding: 13
                    scale: down ? 0.95 : 1
                    Behavior on scale { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                    background: Rectangle { radius: height / 2; color: AppTheme.dark ? AppTheme.raised : "#AAFFFFFF"; border.color: AppTheme.glassEdge }
                    contentItem: Label {
                        text: recordsButton.text
                        color: AppTheme.accent
                        font.pixelSize: 13
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: page.openHistory()
                }
            }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: page.muted
                text: page.cloud.fresh ? page.phaseLabel(page.cloud.phase)
                    : page.shown.text ? "上次识别结果" : "请让左手连接本机热点"
            }
            Label {
                id: sentence
                Layout.fillWidth: true
                Layout.minimumHeight: 62
                textFormat: Text.PlainText
                wrapMode: Text.WrapAnywhere
                verticalAlignment: Text.AlignVCenter
                font.pixelSize: text.length <= 16 ? 34 : 26
                font.bold: true
                color: page.ink
                text: page.shown.text || (page.cloud.fresh && page.cloud.phase === "error" ? "未识别出译文" : !page.cloud.fresh ? "暂无结果" : page.cloud.phase === "recording" ? "正在采集…" : page.waiting ? "正在识别…" : "等待下一句")
                onTextChanged: appear.restart()
                ParallelAnimation {
                    id: appear
                    NumberAnimation { target: sentence; property: "opacity"; from: 0.35; to: 1; duration: 230 }
                    NumberAnimation { target: sentence; property: "scale"; from: 0.96; to: 1; duration: 310; easing.type: Easing.OutCubic }
                }
            }
            RowLayout {
                visible: !!page.shown.text
                Layout.fillWidth: true
                spacing: 12
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 5
                    Label { text: qsTr("词语置信度"); color: page.muted; font.pixelSize: 12 }
                    Flow {
                        id: scores
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 7
                        Repeater {
                            model: page.shown.selected_words || []
                            delegate: Label {
                                required property string modelData
                                required property int index
                                readonly property var confidence: page.shown.word_confidences?.[index]
                                width: Math.min(implicitWidth, scores.width)
                                textFormat: Text.PlainText
                                wrapMode: Text.Wrap
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                                color: AppTheme.accent
                                text: modelData + " " + (Number.isFinite(confidence) && confidence >= 0 && confidence <= 1
                                    ? (100 * confidence).toFixed(1) + "%" : "—")
                            }
                        }
                        Label { visible: !page.shown.selected_words?.length; text: "—"; color: page.muted }
                    }
                }
                ColumnLayout {
                    spacing: 3
                    Layout.alignment: Qt.AlignBottom
                    Label { text: qsTr("停录至开始播报"); color: page.muted; font.pixelSize: 12 }
                    Label {
                        Layout.alignment: Qt.AlignRight
                        text: Sessions.duration(page.shown.timing?.start_ms) ? page.shown.timing.start_ms + " ms" : "—"
                        color: page.ink
                        font.pixelSize: 21
                        font.bold: true
                    }
                }
            }
            Label {
                visible: !page.shown.text || !!page.cloud.error
                Layout.fillWidth: true
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: page.cloud.error ? AppTheme.warning : page.muted
                text: !page.cloud.fresh ? (page.shown.text ? "请让左手连接本机热点" : "连接后即可开始采集")
                    : page.cloud.error || (page.cloud.phase === "recording" ? "再次按下采集键结束"
                    : page.waiting ? "等待云端返回" : page.captureKeys ? "按左手 " + page.captureKeys + " 开始采集" : "在设备页设置采集键")
            }
        }
    }

    GlassSelector {
        id: views
        Layout.fillWidth: true
        labels: [qsTr("词语分析"), qsTr("时延趋势")]
        currentIndex: page.viewIndex
        accent: page.viewIndex ? page.accent : AppTheme.accent
        indicatorPosition: page.progress
        followGesture: page.dragging || settle.running
        onSelected: index => page.selectView(index)
    }
    component AnalysisCard: GloveCard {
        id: section
        showDot: false
        required property int view
        width: viewport.width
        height: implicitHeight
        x: (view - page.progress) * (width + 14)
        visible: view === 0 ? page.progress < 1 : page.progress > 0
    }
    Item {
        id: viewport
        Layout.fillWidth: true
        implicitHeight: wordsCard.implicitHeight * (1 - page.progress) + trendCard.implicitHeight * page.progress
        clip: true
        AnalysisCard {
            id: wordsCard
            view: 0
            title: qsTr("识别词语与置信度")
            Label {
                visible: !!page.shown.source
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                text: "原文  " + (page.shown.source || "")
            }
            RecognitionWords { visible: (page.shown.selected_words || []).length > 0; Layout.fillWidth: true; resultData: page.shown }
            Label {
                Layout.fillWidth: true
                visible: !(page.shown.selected_words || []).length
                wrapMode: Text.Wrap
                color: page.muted
                text: page.shown.text ? "本轮仅收到句子，暂无分词数据" : "识别完成后显示每个手语词及候选词"
            }
        }
        AnalysisCard {
            id: trendCard
            view: 1
            title: qsTr("播报时延")
            accent: page.accent
            Row {
                id: metrics
                Layout.fillWidth: true
                spacing: 12
                Repeater {
                    model: [["停录至开始播报", page.shown.timing?.start_ms], ["历史平均", page.timing.count ? page.timing.average : null]]
                    delegate: Column {
                        id: metric
                        required property var modelData
                        width: (metrics.width - metrics.spacing) / 2
                        spacing: 5
                        Label { width: parent.width; text: metric.modelData[0]; color: page.muted; font.pixelSize: 12 }
                        Label {
                            width: parent.width
                            text: Sessions.duration(metric.modelData[1]) ? metric.modelData[1] + " ms" : "—"
                            font.pixelSize: 22
                            font.bold: true
                            fontSizeMode: Text.HorizontalFit
                            minimumPixelSize: 12
                        }
                    }
                }
            }
            Label {
                visible: !latencyPlot.count
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: page.muted
                text: qsTr("手套上报开始播报时间后，这里会显示最近 30 次的时延。")
            }
            LatencyChart {
                id: latencyPlot
                Layout.fillWidth: true
                records: page.records
                playback: true
            }
        }
    }
}
