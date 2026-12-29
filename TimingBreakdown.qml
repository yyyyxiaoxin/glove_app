pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import "CaptureSessions.js" as Sessions

ColumnLayout {
    id: details
    required property var result
    property bool compact: false
    readonly property var values: result.timing || ({})
    spacing: 0
    Label {
        Layout.fillWidth: true
        visible: !!details.result.voice_name
        text: qsTr("播报音色  %1").arg(details.result.voice_name || "")
        textFormat: Text.PlainText
        color: AppTheme.purple
        font.weight: Font.DemiBold
        Layout.bottomMargin: 6
    }
    Repeater {
        model: details.compact ? [["停录至识别结果", "latency_ms"]].concat(Sessions.fields.filter(pair => pair[1] !== "start_ms")) : Sessions.fields
        delegate: RowLayout {
            id: line
            required property var modelData
            readonly property var elapsed: modelData[1] === "latency_ms" ? details.result.latency_ms : details.values[modelData[1]]
            visible: Sessions.duration(elapsed)
            Layout.fillWidth: true
            Layout.minimumHeight: details.compact ? 27 : 34
            spacing: 10
            Label {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                wrapMode: Text.Wrap
                text: line.modelData[0]
                color: AppTheme.muted
                font.pixelSize: 14
            }
            Label {
                Layout.alignment: Qt.AlignRight
                text: line.elapsed + " ms"
                color: AppTheme.ink
                font.pixelSize: 14
                font.weight: Font.DemiBold
                horizontalAlignment: Text.AlignRight
            }
        }
    }
    Label {
        Layout.fillWidth: true
        Layout.topMargin: 6
        wrapMode: Text.Wrap
        font.pixelSize: 12
        color: AppTheme.muted
        visible: Sessions.duration(details.values.request_ms)
        text: qsTr("请求各项从同一时刻开始计时，耗时不能相加。千夏首包从服务端开始计时。")
    }
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 10
        visible: Sessions.duration(details.values.gaps)
        Label { Layout.fillWidth: true; wrapMode: Text.Wrap; text: qsTr("供数间隔超过 40 ms"); color: AppTheme.muted }
        Label { text: (details.values.gaps ?? 0) + " 次"; color: details.values.gaps > 0 ? AppTheme.warning : AppTheme.purple }
    }
}
