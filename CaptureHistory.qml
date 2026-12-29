pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import "CaptureSessions.js" as Sessions

Page {
    id: page
    required property GloveWifi wifi
    required property color surfaceColor
    signal back()
    signal inspect(var record)
    property int period: 3
    property bool translationsOnly: false
    readonly property var sessions: Sessions.group(wifi.history, wifi.linkHistory)
    readonly property var rows: Sessions.filter(sessions, translationsOnly, [1, 7, 30, 0][period], Date.now())
    readonly property var measured: rows.filter(item => Sessions.duration(item.latency_ms))
    readonly property int average: measured.length
        ? Math.round(measured.reduce((total, item) => total + item.latency_ms, 0) / measured.length) : 0
    background: Rectangle { color: page.surfaceColor }
    header: DetailHeader {
        surfaceColor: page.surfaceColor
        title: qsTr("翻译记录")
        onBack: page.back()
    }
    GlassSelector {
        id: range
        anchors.top: parent.top
        anchors.topMargin: 6
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(680, parent.width - 28)
        labels: [qsTr("今天"), qsTr("近7天"), qsTr("近30天"), qsTr("全部")]
        currentIndex: page.period
        accent: AppTheme.accent
        onSelected: index => {
            page.period = index
            Qt.callLater(list.positionViewAtBeginning)
        }
    }
    ListView {
        id: list
        anchors.top: range.bottom
        anchors.topMargin: 12
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: range.width
        clip: true
        spacing: 9
        bottomMargin: 22
        model: page.rows
        // The summary grows after its chart and metrics have been laid out.
        Component.onCompleted: Qt.callLater(positionViewAtBeginning)
        ScrollBar.vertical: ScrollBar {}
        header: ColumnLayout {
            width: list.width
            spacing: 8
            Rectangle {
                Layout.fillWidth: true
                radius: 23
                color: AppTheme.surface
                implicitHeight: summary.implicitHeight + 34
                ColumnLayout {
                    id: summary
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 17 }
                    spacing: 12
                    Row {
                        id: stats
                        Layout.fillWidth: true
                        Repeater {
                            model: [[page.translationsOnly ? "翻译次数" : "采集次数", page.rows.length, "次"],
                                    ["平均识别时延", page.measured.length ? page.average : "—", "ms"]]
                            delegate: Column {
                                id: stat
                                required property var modelData
                                width: stats.width / 2
                                spacing: 4
                                Label { text: stat.modelData[0]; color: AppTheme.muted; font.pixelSize: 13 }
                                Row {
                                    spacing: 5
                                    Label {
                                        id: amount
                                        text: stat.modelData[1]
                                        font.pixelSize: list.width < 330 ? 23 : 28
                                        font.bold: true
                                        color: AppTheme.ink
                                    }
                                    Label { anchors.baseline: amount.baseline; text: stat.modelData[2]; color: AppTheme.muted; font.pixelSize: 13 }
                                }
                            }
                        }
                    }
                    LatencyChart { Layout.fillWidth: true; records: page.measured }
                    Label {
                        Layout.fillWidth: true
                        visible: !page.measured.length
                        text: page.rows.length ? qsTr("这段时间没有上报识别时延") : qsTr("当前范围暂无记录")
                        color: AppTheme.muted
                    }
                }
            }
            GlassSelector {
                Layout.fillWidth: true
                Layout.bottomMargin: 6
                labels: [qsTr("全部采集"), qsTr("全部翻译")]
                currentIndex: page.translationsOnly ? 1 : 0
                accent: AppTheme.accent
                onSelected: index => {
                    page.translationsOnly = index === 1
                    Qt.callLater(list.positionViewAtBeginning)
                }
            }
        }
        delegate: Button {
            id: entry
            required property var modelData
            width: list.width
            implicitHeight: body.implicitHeight + 28
            horizontalPadding: 16
            verticalPadding: 14
            scale: down ? 0.985 : 1
            Behavior on scale { NumberAnimation { duration: 120 } }
            background: Rectangle { color: entry.down ? AppTheme.pressed : AppTheme.surface; radius: 19 }
            onClicked: page.inspect(modelData)
            contentItem: ColumnLayout {
                id: body
                spacing: 7
                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        Layout.fillWidth: true
                        text: entry.modelData.received || qsTr("时间未知")
                        color: AppTheme.muted
                        font.pixelSize: 12
                    }
                    Label {
                        text: Sessions.duration(entry.modelData.latency_ms) ? entry.modelData.latency_ms + " ms" : "—"
                        color: AppTheme.purple
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        textFormat: Text.PlainText
                        wrapMode: Text.WrapAnywhere
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        text: entry.modelData.text || qsTr("未识别出译文")
                        color: AppTheme.ink
                        font.weight: Font.DemiBold
                        font.pixelSize: 18
                    }
                    Label { text: "›"; color: AppTheme.subtle; font.pixelSize: 22 }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: !entry.modelData.text
                            ? Sessions.phaseName(entry.modelData.phase)
                              + (entry.modelData.steps.length ? qsTr(" · %1 个阶段").arg(entry.modelData.steps.length) : "")
                            : entry.modelData.source || entry.modelData.selected_words?.join(" / ")
                              || entry.modelData.voice_name || qsTr("查看译文详情")
                        font.pixelSize: 12
                        color: entry.modelData.phase === "error" ? AppTheme.error : AppTheme.muted
                    }
                    Label {
                        visible: Sessions.duration(entry.modelData.timing?.start_ms)
                        text: qsTr("开始播报 %1 ms").arg(entry.modelData.timing?.start_ms ?? "—")
                        color: entry.modelData.hasTiming ? AppTheme.purple : AppTheme.subtle
                        font.pixelSize: 12
                    }
                }
            }
        }
    }
}
