import QtQuick
import QtQuick.Controls.Basic

Button {
    id: action
    implicitHeight: 44
    horizontalPadding: 17
    opacity: enabled ? 1 : 0.5
    scale: down ? 0.97 : 1
    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    background: Rectangle {
        radius: height / 2
        color: action.down ? "#dfe3f4" : "#eff1fa"
        Behavior on color { ColorAnimation { duration: 130 } }
    }
    contentItem: Label {
        text: action.text
        color: "#4456aa"
        font.pixelSize: 14
        font.weight: Font.DemiBold
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
}
