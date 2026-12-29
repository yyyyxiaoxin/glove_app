pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ColumnLayout {
    id: panel
    required property GloveWifi wifi
    readonly property bool interacting: listen.down
    readonly property var link: wifi.status
    spacing: 14

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: connection.implicitHeight + 36
        radius: 26
        border.color: AppTheme.glassEdge
        gradient: Gradient {
            GradientStop { position: 0; color: panel.wifi.listening
                    ? (AppTheme.dark ? "#27304b" : "#dfe6ff") : AppTheme.track; Behavior on color { ColorAnimation { duration: 230 } } }
            GradientStop { position: 1; color: AppTheme.surface }
        }
        ColumnLayout {
            id: connection
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 18 }
            spacing: 14
            RowLayout {
                Layout.fillWidth: true
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Label { text: qsTr("接收姿态数据"); font.bold: true; font.pixelSize: 19 }
                    Label { text: qsTr("UDP 48150  ·  GIM1  ·  50 Hz"); font.pixelSize: 12; color: AppTheme.muted }
                }
                Item { Layout.fillWidth: true }
                Switch {
                    id: listen
                    Accessible.name: qsTr("接收姿态数据")
                    checked: panel.wifi.receptionEnabled
                    onToggled: panel.wifi.setListening(checked)
                    indicator: Rectangle {
                        implicitWidth: 50; implicitHeight: 30; radius: 15
                        x: listen.leftPadding
                        y: (listen.height - height) / 2
                        color: listen.checked ? "#5669c4" : (AppTheme.dark ? "#566072" : "#99a9af")
                        Behavior on color { ColorAnimation { duration: 180 } }
                        Rectangle {
                            width: 24; height: 24; radius: 12; y: 3
                            x: 3 + 20 * listen.visualPosition
                            color: "#f8f9fd"
                            Behavior on x { enabled: !listen.down; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                        }
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                uniformCellSizes: true
                spacing: 10
                Repeater {
                    model: [qsTr("左手"), qsTr("右手")]
                    delegate: Rectangle {
                        id: side
                        required property int index
                        required property string modelData
                        readonly property bool seen: panel.wifi.listening && (index ? !!panel.link.rightSeen : !!panel.link.leftSeen)
                        Layout.fillWidth: true
                        implicitHeight: 50
                        radius: 16
                        border.color: AppTheme.glassEdge
                        color: AppTheme.dark ? "#88202735" : "#AAFFFFFF"
                        Row {
                            anchors.centerIn: parent
                            spacing: 6
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 7; height: 7; radius: 4
                                color: side.seen ? AppTheme.accent : AppTheme.subtle
                            }
                            Label { text: side.modelData; font.bold: true; font.pixelSize: 13 }
                            Label {
                                text: !panel.wifi.listening ? qsTr("已关闭") : side.seen ? qsTr("已连接") : qsTr("等待中")
                                color: side.seen ? AppTheme.accent : AppTheme.muted
                                font.pixelSize: 13
                            }
                        }
                    }
                }
            }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: panel.link.error ? AppTheme.error : AppTheme.muted
                text: panel.link.error || (!panel.wifi.listening ? qsTr("本机接收已关闭")
                    : panel.link.paired ? qsTr("正在接收双手同步帧")
                    : !panel.link.leftSeen && !panel.link.rightSeen ? qsTr("正在等待手套发送姿态数据")
                    : !panel.link.leftSeen || !panel.link.rightSeen ? qsTr("等待另一只手套连接")
                    : qsTr("已收到左右手帧，等待时钟配对"))
            }
        }
    }

    GloveCard {
        title: qsTr("应用更新")
        Layout.fillWidth: true
        showDot: false
        RowLayout {
            Layout.fillWidth: true
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                Label { text: qsTr("当前版本"); color: AppTheme.muted; font.pixelSize: 12 }
                Label { text: panel.wifi.appVersion; font.pixelSize: 21; font.bold: true }
            }
            Item { Layout.fillWidth: true }
            HistoryAction {
                text: panel.wifi.checkingUpdate ? qsTr("检查中…") : panel.wifi.updateUrl ? qsTr("下载新版") : qsTr("检查更新")
                enabled: !panel.wifi.checkingUpdate
                onClicked: panel.wifi.updateUrl ? Qt.openUrlExternally(panel.wifi.updateUrl) : panel.wifi.checkUpdate()
            }
        }
        Label { visible: text.length > 0; Layout.fillWidth: true; wrapMode: Text.Wrap; text: panel.wifi.updateStatus }
    }
}
