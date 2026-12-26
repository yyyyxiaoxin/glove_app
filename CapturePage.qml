pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ColumnLayout {
    id: page
    required property GloveWifi wifi
    readonly property var cloud: wifi.cloud
    readonly property var result: cloud.result || (!cloud.fresh && records.length ? records[0] : ({}))
    readonly property var records: wifi.history
    readonly property color ink: "#22352f"
    readonly property color muted: "#536862"
    readonly property color accent: "#6959a7"
    readonly property var timing: {
        let count = 0
        let total = 0
        for (const record of records) {
            if (Number.isFinite(record.latency_ms) && record.latency_ms >= 0) {
                ++count
                total += record.latency_ms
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
        case "recording": return qsTr("正在采集")
        case "draining": return qsTr("上传并等待翻译")
        case "playing": return qsTr("翻译已返回 · 手套播报中")
        case "error": return qsTr("本次处理失败")
        case "done": return qsTr("识别完成")
        case "idle": return qsTr("等待采集")
        default: return phase || qsTr("等待上报")
        }
    }

    function openHistory(kind) {
        historyPanel.linkMode = kind === 1
        historyPanel.open()
        historyList.positionViewAtBeginning()
    }

    component Words: ColumnLayout {
        id: words
        required property var resultData
        spacing: 8
        function score(v) {
            return Number.isFinite(v) && v >= 0 && v <= 1 ? (v * 100).toFixed(1) + "%" : "未返回"
        }
        Repeater {
            model: words.resultData.selected_words || []
            delegate: Rectangle {
                id: token
                required property string modelData
                required property int index
                readonly property var confidence: (words.resultData.word_confidences || [])[index]
                readonly property var related: (words.resultData.word_alternatives || [])[index] || []
                Layout.fillWidth: true
                implicitHeight: wordBody.implicitHeight + 22
                radius: 15
                color: "#f3f6f7"
                ColumnLayout {
                    id: wordBody
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 13 }
                    spacing: 7
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: String(token.index + 1).padStart(2,"0"); color: "#647b77"; font.pixelSize: 12 }
                        Label { Layout.fillWidth: true; text: token.modelData; textFormat: Text.PlainText; wrapMode: Text.WrapAnywhere; font.pixelSize: 19; font.bold: true }
                        Label { text: words.score(token.confidence); color: "#137558"; font.bold: true }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 5
                        radius: 3
                        color: "#dfe8e6"
                        Rectangle {
                            height: parent.height; radius: 3
                            color: "#26a488"
                            width: parent.width * (words.score(token.confidence) === "未返回" ? 0 : token.confidence)
                            Behavior on width { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
                        }
                    }
                    Label {
                        Layout.fillWidth: true
                        color: "#665a8e"
                        font.pixelSize: 12
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        text: token.related.length ? "候选词    " + token.related.map(item => item.word + "  " + words.score(item.score)).join("    ")
                            : words.resultData.word_alternatives ? "无其他候选词" : "未返回候选词"
                    }
                }
            }
        }
    }

    readonly property bool ready: !!cloud.fresh && !!cloud.ready
    readonly property bool waiting: !!cloud.fresh && (cloud.phase === "recording" || cloud.phase === "draining")
    readonly property var shown: waiting ? ({}) : result
    Rectangle {
        Layout.fillWidth: true
        radius: 26
        implicitHeight: hero.implicitHeight + 40
        gradient: Gradient {
            GradientStop { position: 0; color: page.ready ? "#daf4eb" : "#e5e9f7"; Behavior on color { ColorAnimation { duration: 280 } } }
            GradientStop { position: 1; color: "white" }
        }
        ColumnLayout {
            id: hero
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
            spacing: 8
            RowLayout {
                Rectangle {
                    id: liveDot
                    implicitWidth: 12; implicitHeight: 12; radius: 6
                    color: page.ready ? "#07986c" : "#8b94af"
                    SequentialAnimation on opacity {
                        running: page.visible && page.waiting && !!page.cloud.fresh
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.38; duration: 560 }
                        NumberAnimation { to: 1; duration: 560 }
                        onStopped: liveDot.opacity = 1
                    }
                }
                Label {
                    Layout.fillWidth: true
                    text: !page.cloud.fresh ? "等待手套连接" : page.ready ? "云端模型在线" : "云端模型未就绪"
                    font.pixelSize: 24
                    font.bold: true
                    color: page.ready ? "#11664f" : "#394761"
                }
            }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: page.muted
                text: page.cloud.fresh ? page.phaseLabel(page.cloud.phase) : "请让左手连接本机热点"
            }
            Label {
                Layout.topMargin: 18
                color: page.muted
                text: page.cloud.fresh ? "识别结果" : "上次识别结果"
            }
            Label {
                id: sentence
                Layout.fillWidth: true
                Layout.minimumHeight: 125
                textFormat: Text.PlainText
                wrapMode: Text.WrapAnywhere
                verticalAlignment: Text.AlignVCenter
                font.pixelSize: text.length <= 16 ? 35 : 27
                font.bold: true
                color: page.ink
                text: page.shown.text || (!page.cloud.fresh ? "暂无结果" : page.cloud.phase === "recording" ? "正在采集…" : page.waiting ? "正在识别…" : "等待下一句")
                onTextChanged: appear.restart()
                ParallelAnimation {
                    id: appear
                    NumberAnimation { target: sentence; property: "opacity"; from: 0.35; to: 1; duration: 280 }
                    NumberAnimation { target: sentence; property: "scale"; from: 0.96; to: 1; duration: 310; easing.type: Easing.OutCubic }
                }
            }
            Label {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: page.cloud.error ? "#a3552b" : page.muted
                text: !page.cloud.fresh ? "" : page.cloud.error || (page.cloud.phase === "recording" ? "再次按下采集键结束"
                    : page.waiting ? "等待云端返回" : page.captureKeys ? "按左手 " + page.captureKeys + " 开始采集" : "在设备页设置采集键")
            }
        }
    }
    GloveCard {
        Layout.fillWidth: true
        title: "识别词语与置信度"
        Words { Layout.fillWidth: true; resultData: page.shown }
        Label {
            Layout.fillWidth: true
            visible: !(page.shown.selected_words || []).length
            wrapMode: Text.Wrap
            color: page.muted
            text: page.shown.text ? "本轮仅收到句子，暂无分词数据" : "识别完成后显示每个手语词及候选词"
        }
    }
    GloveCard {
        Layout.fillWidth: true
        title: "数据时延链路"
        accent: page.accent
        RowLayout {
            Layout.fillWidth: true
            spacing: 18
            Repeater {
                model: [["停录至收到句子", page.shown.latency_ms], ["历史平均", page.timing.count ? page.timing.average : null]]
                delegate: ColumnLayout {
                    id: metric
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Label { text: metric.modelData[0]; color: page.muted; font.pixelSize: 12 }
                    Label { text: Number.isFinite(metric.modelData[1]) ? metric.modelData[1] + " ms" : "—"; font.pixelSize: 21; font.bold: true }
                }
            }
        }
        Repeater {
            model: [["感知模型","perception_ms"],["候选重排","rerank_ms"],["组句","llm_generation_ms"],["模型全流程","model_pipeline_ms"]]
            delegate: Label {
                required property var modelData
                readonly property var elapsed: (page.shown.timing || ({}))[modelData[1]]
                visible: Number.isFinite(elapsed)
                text: modelData[0] + "    " + elapsed + " ms"
                color: page.muted
            }
        }
        MobileButton { Layout.fillWidth: true; text: "查看链路记录"; onClicked: page.openHistory(1) }
    }

    GloveCard {
        title: qsTr("翻译记录")
        accent: page.accent
        Layout.fillWidth: true
        Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: page.records.length ? page.records[0].text : qsTr("暂无已完成的翻译")
            color: page.ink
        }
        MobileButton {
            Layout.fillWidth: true
            text: qsTr("查看全部 %1 条翻译").arg(page.records.length)
            onClicked: page.openHistory(0)
        }
    }

    property Popup historyPopup: Popup {
        id: historyPanel
        property bool linkMode: false
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(parent.width - 28, 560)
        height: parent.height * 0.83
        modal: true
        focus: true
        padding: 16
        background: Rectangle { radius: 22; color: "#f7f7fa" }
        contentItem: ColumnLayout {
            spacing: 10
            RowLayout {
                Layout.fillWidth: true
                Label {
                    Layout.fillWidth: true
                    text: historyPanel.linkMode ? qsTr("链路记录") : qsTr("全部翻译记录")
                    font.pixelSize: 21
                    font.weight: Font.DemiBold
                    color: page.ink
                }
                MobileButton { text: qsTr("关闭"); onClicked: historyPanel.close() }
            }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: historyPanel.linkMode
                    ? qsTr("共 %1 条 · 时延为结束采集到收到句子的总耗时").arg(historyList.count)
                    : qsTr("共 %1 条 · 按接收时间倒序").arg(historyList.count)
                color: page.muted
                font.pixelSize: 12
            }
            ListView {
                id: historyList
                Layout.fillWidth: true
                Layout.fillHeight: true
                model: historyPanel.linkMode ? (page.wifi.linkHistory || []) : page.records
                spacing: 8
                clip: true
                ScrollBar.vertical: ScrollBar {}
                Label {
                    anchors.centerIn: parent
                    visible: historyList.count === 0
                    text: qsTr("暂无记录")
                    color: page.muted
                }
                delegate: GloveCard {
                    id: entry
                    required property var modelData
                    width: historyList.width
                    title: historyPanel.linkMode ? page.phaseLabel(modelData.phase) : modelData.received
                    accent: page.accent
                    Label {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        text: historyPanel.linkMode ? entry.modelData.received : entry.modelData.text
                        color: historyPanel.linkMode ? page.muted : page.ink
                    }
                    Label {
                        Layout.fillWidth: true
                        visible: Number.isFinite(entry.modelData.latency_ms)
                        text: visible ? qsTr("时延 %1 ms").arg(entry.modelData.latency_ms) : ""
                        color: page.muted
                    }
                    Words {
                        Layout.fillWidth: true
                        visible: !historyPanel.linkMode
                        resultData: entry.modelData
                    }
                    Label {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        visible: historyPanel.linkMode && text.length > 0
                        text: historyPanel.linkMode
                            ? (entry.modelData.ready ? qsTr("模型在线") : qsTr("模型未就绪"))
                              + (entry.modelData.error ? "\n" + entry.modelData.error : "")
                            : (entry.modelData.selected_words || []).join("  /  ")
                        color: page.ink
                    }
                }
            }
        }
    }
}
