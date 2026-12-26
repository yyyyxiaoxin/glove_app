pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

GloveCard {
    id: panel
    required property var record
    property bool expanded: true
    title: "识别结果与分段耗时"
    readonly property var times: Object.assign({}, record.timings || {}, record.timing || {}, record)
    function duration(keys) {
        for (const key of keys.split("|")) {
            const value = times[key]
            if (typeof value !== "number" && typeof value !== "string") continue
            if (String(value).trim() && Number.isFinite(Number(value)) && Number(value) >= 0)
                return Number(value)
        }
        return null
    }
    function fmt(n) { return n === null ? "—" : String(Math.round(n * 100) / 100) }
    function display(value) {
        if (Array.isArray(value)) return value.join("  ") || "—"
        if (value && typeof value === "object") return JSON.stringify(value)
        return value === undefined || value === null || value === "" ? "—" : String(value)
    }
    readonly property real textTime: duration("return_to_board_ms|stop_to_text_ms|latency_ms") ?? -1
    readonly property var submitTime: duration("stop_to_submit_ms")
    readonly property var pcmTime: duration("stop_to_pcm_ms|stop_to_first_pcm_ms")
    readonly property var stages: [
        ["停录至提交", submitTime],
        ["提交请求往返", duration("response_ms")],
        ["CSV 打包", duration("pack_ms")],
        ["WSL 请求往返", duration("request_ms")],
        ["CSV 解析", duration("csv_ms")],
        ["双手对齐", duration("align_ms")],
        ["录制质检", duration("quality_ms")],
        ["推理排队", duration("queue_ms")],
        ["输入量程适配", duration("range_ms")],
        ["降采样和归一化", duration("preprocess_ms")],
        ["TCN 推理", duration("tcn_ms")],
        ["词序列解码", duration("decode_ms")],
        ["Qwen 候选重排", duration("rerank_ms")],
        ["Qwen 组句", duration("llm_generation_ms")],
        ["提交至收到文字（差值）", submitTime !== null && textTime >= submitTime ? textTime - submitTime : null],
        ["停录至左手收到文字", textTime < 0 ? null : textTime],
        ["板端首块 PCM", duration("tts_first_pcm_ms")],
        ["收到文字至首次写入 I²S", duration("text_to_first_i2s_ms")],
        ["停录至首次写入 I²S", duration("stop_to_first_i2s_ms")],
        ["板端合成", duration("tts_synthesis_ms")],
        ["板端整段播放（含合成）", duration("tts_playback_ms")]
    ]
    RowLayout {
        Layout.fillWidth: true
        spacing: 24
        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 400
            Layout.alignment: Qt.AlignTop
            spacing: 9
            Label { text: panel.record.session ? "会话  " + panel.record.session : "等待采集"; color: "#60727a" }
            Repeater {
                model: [["最终句子", panel.record.text], ["TCN 原始词序列", panel.record.words],
                        ["Qwen 重排词序列", panel.record.selected], ["录制质检", panel.record.quality]]
                delegate: ColumnLayout {
                    id: field
                    required property int index
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.topMargin: 8
                    Label { text: field.modelData[0]; color: "#60727a" }
                    Label {
                        Layout.fillWidth: true
                        text: panel.display(field.modelData[1])
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        font.pixelSize: field.index === 0 ? 23 : 15
                        font.bold: field.index === 0
                    }
                }
            }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                color: "#a64727"
                text: panel.display(panel.record.issues || panel.record.code || panel.record.error)
                visible: text !== "—" && text !== "-"
            }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                visible: panel.record.frames_left !== undefined || panel.record.frames_right !== undefined
                text: "本次录制    左手 " + (panel.record.frames_left ?? "—") + " 帧    右手 " + (panel.record.frames_right ?? "—") + " 帧"
            }
            Item { implicitHeight: 10 }
            Label { text: "停录至收到文字"; color: "#60727a" }
            Label { text: (panel.textTime < 0 ? "—" : panel.fmt(panel.textTime)) + " ms"; font.pixelSize: 25; font.bold: true; color: "#087c78" }
            Label { text: "停录至首块 PCM"; color: "#60727a" }
            Label { text: panel.fmt(panel.pcmTime) + " ms"; font.pixelSize: 25; font.bold: true; color: "#5547ad" }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: "— 表示本轮未上报。部分阶段包含其他步骤，不能直接相加。"
                color: "#60727a"
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 510
            Layout.alignment: Qt.AlignTop
            spacing: 0
            Button {
                Layout.fillWidth: true
                text: (panel.expanded ? "▾  " : "▸  ") + "分段耗时    " + panel.stages.filter(row => row[1] !== null).length + " / " + panel.stages.length
                onClicked: panel.expanded = !panel.expanded
            }
            Repeater {
                model: panel.expanded ? [["步骤", "ms"]].concat(panel.stages) : []
                delegate: Rectangle {
                    id: row
                    required property int index
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: 27
                    color: index === 0 ? "#e1eeec" : index % 2 ? "#ffffff" : "#f3f7f8"
                    Label { anchors.left: parent.left; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: row.modelData[0]; font.bold: !row.index }
                    Label {
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.index ? panel.fmt(row.modelData[1]) : "ms"
                        color: row.modelData[1] === null ? "#819198" : "#165c55"
                        font.bold: row.modelData[1] !== null
                    }
                }
            }
        }
    }
}
