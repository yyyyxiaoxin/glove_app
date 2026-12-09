pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ColumnLayout {
    id: page
    required property GloveWifi wifi
    readonly property var cloud: wifi.cloud
    readonly property var result: cloud.result || ({})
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
        case "idle": return qsTr("等待采集")
        default: return phase || qsTr("等待上报")
        }
    }

    function openHistory(kind) {
        historyPanel.linkMode = kind === 1
        historyPanel.open()
        historyList.positionViewAtBeginning()
    }

    GloveCard {
        title: qsTr("云端模型与链路")
        accent: page.accent
        Layout.fillWidth: true
        RowLayout {
            Layout.fillWidth: true
            spacing: 15
            Item {
                Layout.preferredWidth: 84
                Layout.preferredHeight: 84
                TapHandler { onTapped: page.openHistory(1) }
                Canvas {
                    id: ring
                    anchors.fill: parent
                    property real fraction: page.records.length ? page.timing.count / page.records.length : 0
                    onFractionChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        const radius = (width - 12) / 2
                        ctx.lineWidth = 7
                        ctx.strokeStyle = "#e9e3f4"
                        ctx.beginPath()
                        ctx.arc(width / 2, height / 2, radius, 0, Math.PI * 2)
                        ctx.stroke()
                        if (fraction > 0) {
                            ctx.strokeStyle = page.accent
                            ctx.lineCap = "round"
                            ctx.beginPath()
                            ctx.arc(width / 2, height / 2, radius, -Math.PI / 2, (2 * fraction - 0.5) * Math.PI)
                            ctx.stroke()
                        }
                    }
                }
                Column {
                    anchors.centerIn: parent
                    spacing: 1
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: page.timing.count + "/" + page.records.length
                        color: page.ink
                        font.pixelSize: 17
                        font.bold: true
                    }
                    Label {
                        text: qsTr("有时延")
                        anchors.horizontalCenter: parent.horizontalCenter
                        font.pixelSize: 10
                        color: page.muted
                    }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 5
                Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: !page.cloud.fresh ? qsTr("等待左手上报")
                          : page.cloud.ready ? qsTr("云端模型在线") : qsTr("云端模型未就绪")
                    color: page.cloud.fresh && page.cloud.ready ? "#167768" : "#926226"
                    font.pixelSize: 17
                    font.weight: Font.DemiBold
                }
                Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: page.cloud.fresh ? page.phaseLabel(page.cloud.phase) : qsTr("等待手套连接热点")
                    color: page.muted
                }
                Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: page.timing.count ? qsTr("平均时延 %1 ms").arg(page.timing.average) : qsTr("暂无时延数据")
                    color: page.muted
                }
            }
        }
        Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            visible: page.cloud.fresh && !!page.cloud.error
            text: page.cloud.error || ""
            color: "#a84234"
        }
        MobileButton {
            Layout.fillWidth: true
            text: qsTr("查看链路记录")
            onClicked: page.openHistory(1)
        }
    }

    GloveCard {
        title: qsTr("词语重组")
        accent: page.accent
        Layout.fillWidth: true
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: sentence.implicitHeight + 32
            radius: 16
            gradient: Gradient {
                GradientStop { position: 0; color: "#eee9fc" }
                GradientStop { position: 1; color: "#f5f0fc" }
            }
            Label {
                id: sentence
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 16
                wrapMode: Text.Wrap
                font.pixelSize: page.result.text ? 26 : 18
                font.weight: Font.DemiBold
                color: page.result.text ? "#332661" : page.muted
                text: page.result.text || qsTr("等待云端返回句子")
            }
        }
        Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            visible: Number.isFinite(page.result.latency_ms)
            text: visible ? qsTr("结束采集到收到句子  %1 ms").arg(page.result.latency_ms) : ""
            color: page.muted
            font.pixelSize: 12
        }
        Label {
            Layout.fillWidth: true
            text: qsTr("识别词语")
            color: page.ink
            font.weight: Font.DemiBold
        }
        Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            visible: !(page.result.selected_words || []).length
            text: page.result.text ? qsTr("本次只返回了句子")
                : page.cloud.phase === "recording"
                    ? (page.captureKeys ? qsTr("采集中，再按一次左手 %1 结束").arg(page.captureKeys) : qsTr("采集中，可在设备页终止"))
                : page.cloud.phase === "draining" ? qsTr("等待云端返回识别词语")
                : page.captureKeys ? qsTr("按左手 %1 开始采集").arg(page.captureKeys) : qsTr("可在设备页开始采集")
            color: page.muted
        }
        Flow {
            Layout.fillWidth: true
            spacing: 7
            Repeater {
                model: page.result.selected_words || []
                delegate: Rectangle {
                    required property int index
                    required property string modelData
                    width: Math.min(parent.width, word.implicitWidth + 18)
                    height: word.implicitHeight + 12
                    radius: 11
                    color: "#e8f3ee"
                    Label {
                        id: word
                        anchors.fill: parent
                        anchors.margins: 5
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        color: "#235746"
                        text: {
                            const score = (page.result.word_confidences || [])[parent.index]
                            return parent.modelData + (Number.isFinite(score) ? "  " + (score * 100).toFixed(1) + "%" : "")
                        }
                    }
                }
            }
        }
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
                    Label {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        visible: text.length > 0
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
