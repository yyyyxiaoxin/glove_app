pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects

Rectangle {
    id: splash
    signal finished()
    color: AppTheme.dark ? AppTheme.background : "#FFFFFF"
    property real lettering: 0

    Item {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -22
        width: 61
        height: 142
        Accessible.name: qsTr("让手语倾听心声")
        Repeater {
            model: [qsTr("让手语"), qsTr("倾听心声")]
            delegate: Column {
                id: letteringColumn
                required property int index
                required property string modelData
                x: index * 36
                y: index * 17
                spacing: 6
                Repeater {
                    model: Array.from(letteringColumn.modelData)
                    delegate: Item {
                        id: letter
                        required property int index
                        required property string modelData
                        readonly property real reveal: Math.max(0, Math.min(1,
                            splash.lettering - letteringColumn.index * 3.4 - index * 0.55))
                        width: 25
                        height: 25

                        Text {
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: 7 * (1 - letter.reveal)
                            text: letter.modelData
                            opacity: letter.reveal
                            color: AppTheme.subtle
                            font.family: "Noto Serif CJK SC"
                            font.weight: Font.Light
                            font.pixelSize: 22
                        }
                    }
                }
            }
        }
    }

    Image {
        id: logo
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Math.max(28, parent.height * 0.075) - 10 * (1 - opacity)
        width: 57
        height: 57
        fillMode: Image.PreserveAspectFit
        source: "android/res/mipmap-xxxhdpi/ic_launcher.png"
        opacity: 0
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: logoMask
        }
    }
    Rectangle {
        id: logoMask
        width: logo.width
        height: logo.height
        radius: 13
        visible: false
        layer.enabled: true
    }

    SequentialAnimation {
        running: true
        ParallelAnimation {
            NumberAnimation { target: logo; property: "opacity"; to: 1; duration: 400; easing.type: Easing.OutCubic }
            SequentialAnimation {
                PauseAnimation { duration: 260 }
                NumberAnimation {
                    target: splash; property: "lettering"; to: 6.05
                    duration: 1150
                    easing.type: Easing.OutSine
                }
            }
        }
        PauseAnimation { duration: 450 }
        NumberAnimation { target: splash; property: "opacity"; to: 0; duration: 370; easing.type: Easing.InOutSine }
        ScriptAction { script: { splash.visible = false; splash.finished() } }
    }
}
