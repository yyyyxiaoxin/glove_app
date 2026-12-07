import QtQuick
import QtQuick.Controls.Basic

Button {
    id: control
    property bool primary: false
    property color accent: "#167768"
    implicitHeight: 44
    leftPadding: 12
    rightPadding: 12
    font.weight: Font.DemiBold
    opacity: enabled ? 1 : 0.46
    scale: down ? 0.95 : 1
    Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }
    contentItem: Text {
        text: control.text
        font: control.font
        color: control.primary ? "white" : control.accent
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    background: Rectangle {
        radius: 14
        color: control.primary ? control.accent : control.down ? "#cfebe5" : "#eaf4f1"
        Behavior on color { ColorAnimation { duration: 220 } }
    }
}
