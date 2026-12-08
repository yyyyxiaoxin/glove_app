import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: bar
    required property var labels
    property int currentIndex: 0
    signal activated(int index)
    implicitHeight: 44
    radius: 22
    color: "#e3e7e9"
    Rectangle {
        x: 3 + bar.currentIndex * width
        y: 3
        width: (bar.width - 6) / bar.labels.length
        height: bar.height - 6
        radius: height / 2
        color: "white"
        Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    }
    RowLayout {
        anchors.fill: parent
        anchors.margins: 3
        spacing: 0
        Repeater {
            model: bar.labels
            delegate: Button {
                id: button
                required property int index
                required property string modelData
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                text: modelData
                background: null
                contentItem: Text {
                    text: button.text
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    color: bar.currentIndex === button.index ? "#1e3734" : "#586369"
                    font.weight: Font.DemiBold
                }
                onClicked: bar.activated(index)
            }
        }
    }
}
