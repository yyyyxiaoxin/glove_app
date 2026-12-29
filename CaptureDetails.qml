pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import "CaptureSessions.js" as Sessions

Page {
    id: page
    required property var record
    required property color surfaceColor
    signal back()
    background: Rectangle { color: page.surfaceColor }
    header: DetailHeader {
        surfaceColor: page.surfaceColor
        title: qsTr("单次采集")
        onBack: page.back()
    }
    ScrollView {
        id: scroll
        anchors.fill: parent
        contentWidth: availableWidth
        contentHeight: content.implicitHeight + 36
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        ColumnLayout {
            id: content
            y: 10
            width: Math.min(680, scroll.availableWidth - 28)
            x: (scroll.availableWidth - width) / 2
            spacing: 12
            GloveCard {
                Layout.fillWidth: true
                title: qsTr("识别结果")
                showDot: false
                Label {
                    text: page.record.received || qsTr("时间未知")
                    color: AppTheme.muted
                    font.pixelSize: 13
                }
                Label {
                    Layout.fillWidth: true
                    text: page.record.text || qsTr("未识别出译文")
                    textFormat: Text.PlainText
                    wrapMode: Text.WrapAnywhere
                    font.pixelSize: 24
                    font.bold: true
                    color: AppTheme.ink
                }
                Label {
                    Layout.fillWidth: true
                    visible: !!page.record.source
                    text: qsTr("原文  %1").arg(page.record.source || "")
                    textFormat: Text.PlainText
                    wrapMode: Text.WrapAnywhere
                    color: AppTheme.muted
                }
                RowLayout {
                    Layout.fillWidth: true
                    Label { Layout.fillWidth: true; text: qsTr("停录至识别结果"); color: AppTheme.muted }
                    Label {
                        text: Sessions.duration(page.record.latency_ms) ? page.record.latency_ms + " ms" : "—"
                        color: AppTheme.purple
                        font.pixelSize: 20
                        font.bold: true
                    }
                }
            }
            GloveCard {
                Layout.fillWidth: true
                showDot: false
                title: qsTr("采集过程")
                visible: page.record.steps.length > 0
                Repeater {
                    model: page.record.steps
                    delegate: RowLayout {
                        id: step
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        spacing: 9
                        Rectangle {
                            implicitWidth: 4
                            implicitHeight: 21
                            radius: 2
                            color: step.modelData.error ? AppTheme.error : ["#7985db","#9e70d3","#558ecf","#4ba3b9"][step.index % 4]
                        }
                        Label {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            wrapMode: Text.WrapAnywhere
                            textFormat: Text.PlainText
                            text: Sessions.phaseName(step.modelData.phase) + (step.modelData.error ? "\n" + step.modelData.error : "")
                            color: AppTheme.ink
                        }
                        Label {
                            text: (step.modelData.received || "").slice(11)
                            color: AppTheme.muted
                            font.pixelSize: 13
                        }
                    }
                }
            }
            GloveCard {
                Layout.fillWidth: true
                title: qsTr("分项耗时")
                showDot: false
                TimingBreakdown { Layout.fillWidth: true; result: page.record }
                Label {
                    visible: !page.record.hasTiming
                    text: qsTr("本次采集未上报分项耗时")
                    color: AppTheme.muted
                }
            }
            GloveCard {
                Layout.fillWidth: true
                title: qsTr("识别词语与置信度")
                showDot: false
                visible: !!page.record.selected_words?.length
                RecognitionWords { Layout.fillWidth: true; resultData: page.record }
            }
        }
    }
}
