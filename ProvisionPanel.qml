pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

GloveCard {
    showDot: false
    id: panel
    required property GloveProvisioning provision
    property bool glass: false
    property string hand: "left"
    onGlassChanged: hand = glass ? "glass" : "left"
    title: qsTr("蓝牙配网")
    function selectNetwork(name) {
        ssid.text = name
        const saved = provision.savedPassword(name)
        password.text = saved
        remember.checked = saved.length > 0
        credentials.open()
    }
    RowLayout {
        Layout.fillWidth: true
        MobileButton {
            Layout.fillWidth: true
            text: panel.glass ? qsTr("眼镜扫描 Wi-Fi") : qsTr("左手扫描")
            enabled: !panel.provision.busy
            onClicked: { panel.hand = panel.glass ? "glass" : "left"; panel.provision.scan(panel.hand) }
        }
        MobileButton {
            Layout.fillWidth: true
            visible: !panel.glass
            text: qsTr("右手扫描")
            enabled: !panel.provision.busy
            onClicked: { panel.hand = "right"; panel.provision.scan(panel.hand) }
        }
    }
    Label {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: panel.glass ? qsTr("眼镜 · %1").arg(panel.provision.glassStatus) : qsTr("左手 · %1\n右手 · %2").arg(panel.provision.leftStatus).arg(panel.provision.rightStatus)
              + (!panel.provision.glassTarget && panel.provision.message && panel.provision.message !== panel.provision.leftStatus
                 && panel.provision.message !== panel.provision.rightStatus ? "\n" + panel.provision.message : "")
    }
    Repeater {
        model: panel.glass === panel.provision.glassTarget ? panel.provision.networks : []
        delegate: MobileButton {
            required property var modelData
            Layout.fillWidth: true
            enabled: !panel.provision.busy
            text: modelData.ssid + "   ·   " + modelData.rssi + " dBm"
            onClicked: panel.selectNetwork(modelData.ssid)
        }
    }
    RowLayout {
        Layout.fillWidth: true
        MobileButton {
            text: qsTr("手动输入")
            enabled: !panel.provision.busy
            onClicked: panel.selectNetwork("")
        }
        MobileButton {
            text: qsTr("打开权限设置")
            visible: panel.provision.permissionSettingsAvailable && !panel.provision.busy
            onClicked: panel.provision.openPermissionSettings()
        }
        MobileButton {
            text: qsTr("取消")
            visible: panel.provision.busy
            onClicked: panel.provision.cancel()
        }
    }
    Popup {
        id: credentials
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(parent.width - 30, 420)
        padding: 18
        modal: true
        background: Rectangle { color: AppTheme.surface; radius: 22 }
        enter: Transition {
            ParallelAnimation {
                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 240 }
                NumberAnimation { property: "scale"; from: 0.93; to: 1; duration: 280; easing.type: Easing.OutCubic }
            }
        }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 200 } }
        onClosed: password.clear()
        contentItem: ColumnLayout {
            spacing: 10
            Label { text: panel.glass ? qsTr("给眼镜配网") : panel.hand === "left" ? qsTr("给左手配网") : qsTr("给右手配网"); font.pixelSize: 21; font.bold: true }
            RowLayout {
                visible: !panel.glass
                MobileButton { text: qsTr("左手"); primary: panel.hand === "left"; onClicked: panel.hand = "left" }
                MobileButton { text: qsTr("右手"); primary: panel.hand === "right"; onClicked: panel.hand = "right" }
            }
            TextField {
                id: ssid
                Layout.fillWidth: true
                implicitHeight: 46
                placeholderText: qsTr("热点名称")
                color: AppTheme.heading
                placeholderTextColor: AppTheme.muted
                background: Rectangle { color: AppTheme.raised; radius: 12 }
                onEditingFinished: {
                    if (activeFocus)
                        return
                    const saved = panel.provision.savedPassword(text)
                    if (saved && password.text.length === 0) {
                        password.text = saved
                        remember.checked = true
                    }
                }
            }
            TextField {
                id: password
                Layout.fillWidth: true
                implicitHeight: 46
                placeholderText: qsTr("密码（开放网络留空）")
                echoMode: TextInput.Password
                inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                color: AppTheme.heading
                placeholderTextColor: AppTheme.muted
                background: Rectangle { color: AppTheme.raised; radius: 12 }
            }
            CheckBox { id: remember; text: qsTr("记住此 Wi-Fi 密码") }
            MobileButton {
                text: qsTr("清除已保存密码")
                visible: remember.checked && ssid.text.length > 0
                onClicked: { panel.provision.forgetPassword(ssid.text); password.clear(); remember.checked = false }
            }
            Label {
                Layout.fillWidth: true
                visible: text !== ""
                text: panel.provision.message !== panel.provision.leftStatus
                      && panel.provision.message !== panel.provision.rightStatus ? panel.provision.message : ""
                wrapMode: Text.Wrap
            }
            MobileButton {
                Layout.fillWidth: true
                text: qsTr("连接 Wi-Fi")
                primary: true
                onClicked: {
                    if (panel.provision.start(panel.glass ? "glass" : panel.hand, ssid.text, password.text, remember.checked))
                        credentials.close()
                }
            }
        }
    }
}
