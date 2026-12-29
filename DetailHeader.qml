import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ToolBar {
    id: heading
    required property color surfaceColor
    required property string title
    signal back()
        implicitHeight: 54
        background: Rectangle { color: heading.surfaceColor }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            spacing: 3
            ToolButton {
                id: backButton
                readonly property bool feedbackActive: down || backFeedback.running
                implicitWidth: 46
                implicitHeight: 46
                padding: 0
                text: qsTr("返回")
                onClicked: if (!backFeedback.running) backFeedback.start()
                Timer {
                    id: backFeedback
                    interval: 100
                    onTriggered: heading.back()
                }
                background: Rectangle {
                    radius: 15
                    color: backButton.feedbackActive || backButton.visualFocus
                           ? AppTheme.pressed : heading.surfaceColor
                    Behavior on color { ColorAnimation { duration: 90 } }
                }
                contentItem: Item {
                    Item {
                        anchors.centerIn: parent
                        width: 18
                        height: 18
                        scale: backButton.feedbackActive ? 0.86 : 1
                        Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                        Rectangle { x: 2; y: 8; width: 15; height: 2; radius: 1; color: AppTheme.heading }
                        Rectangle {
                            x: 2; y: 8; width: 8; height: 2; radius: 1; color: AppTheme.heading
                            transformOrigin: Item.Left
                            rotation: -45
                        }
                        Rectangle {
                            x: 2; y: 8; width: 8; height: 2; radius: 1; color: AppTheme.heading
                            transformOrigin: Item.Left
                            rotation: 45
                        }
                    }
                }
            }
            Label {
                Layout.fillWidth: true
                text: heading.title
                color: AppTheme.heading
                font.pixelSize: 23
                font.bold: true
            }
        }
    }

