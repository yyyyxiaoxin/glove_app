import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: card
    required property string title
    property bool showDot: true
    property color accent: "#178681"
    property color tint: "#e6f5f3"
    default property alias content: body.data
    color: "#ffffff"
    radius: 22
    border.color: "#eceef0"
    implicitHeight: body.implicitHeight + 36

    ColumnLayout {
        id: body
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 18
        spacing: 12

        RowLayout {
            spacing: 9
            Rectangle {
                visible: card.showDot
                Layout.preferredWidth: 10
                Layout.preferredHeight: 10
                radius: 5
                color: card.accent
            }
            Label {
                text: card.title
                color: "#172126"
                font.pixelSize: 17
                font.weight: Font.DemiBold
            }
        }
    }
}
