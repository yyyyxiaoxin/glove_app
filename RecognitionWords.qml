pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ColumnLayout {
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
            color: AppTheme.raised
            ColumnLayout {
                id: wordBody
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 13 }
                spacing: 7
                RowLayout {
                    Layout.fillWidth: true
                    Label { text: String(token.index + 1).padStart(2,"0"); color: AppTheme.muted; font.pixelSize: 12 }
                    Label { Layout.fillWidth: true; text: token.modelData; textFormat: Text.PlainText; wrapMode: Text.WrapAnywhere; font.pixelSize: 19; font.bold: true }
                    Label { text: words.score(token.confidence); color: AppTheme.positive; font.bold: true }
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 5
                    radius: 3
                    color: AppTheme.line
                    Rectangle {
                        height: parent.height; radius: 3
                        color: "#26a488"
                        width: parent.width * (words.score(token.confidence) === "未返回" ? 0 : token.confidence)
                        Behavior on width { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
                    }
                }
                Label {
                    Layout.fillWidth: true
                    color: AppTheme.purple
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
