pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtCore

ApplicationWindow {
    id: window
    width: Math.min(1440, Screen.desktopAvailableWidth * 0.94)
    height: Math.min(990, Screen.desktopAvailableHeight * 0.9)
    minimumWidth: 880
    minimumHeight: 550
    visible: true
    title: qsTr("双手 IMU 数据看板")
    color: "#f1f3f5"
    font.family: "Microsoft YaHei UI"
    font.pixelSize: 13
    palette.windowText: "#162025"
    palette.text: "#162025"
    palette.buttonText: "#173234"
    palette.button: "#e6efef"
    palette.base: "#f6f8f9"
    palette.highlight: "#168984"
    palette.highlightedText: "white"

    readonly property color muted: "#56656d"
    readonly property color leftAccent: "#087c78"
    readonly property color rightAccent: "#6557b9"
    GloveWifi {
        id: wifi
        left: leftGlove
        right: rightGlove
        Component.onCompleted: { setListening(true); watchGlass(true) }
        onModelReport: report => window.receive("wifi", report)
    }
    Shortcut { sequence: "Ctrl+1"; onActivated: window.section = "overview" }
    Shortcut { sequence: "Ctrl+2"; onActivated: window.section = "readings" }
    Shortcut { sequence: "Ctrl+3"; onActivated: window.section = "history" }
    Shortcut { sequence: "Ctrl+4"; onActivated: window.section = "settings" }
    onSectionChanged: scroll.contentItem.contentY = 0
    function captureNow() {
        if (!captureEnabled) return
        if (wifi.receptionEnabled) wifi.controlCapture(!recording)
        else leftGlove.capture()
    }
    property string section: "overview"
    property string leftFingerTestStatus: ""
    property var cycles: ({})
    property var current: ({})
    property var selectedRecord: null
    readonly property bool recording: wifi.receptionEnabled ? wifi.cloud.phase === "recording" : leftGlove.status.capture === qsTr("采集中")
    readonly property bool captureEnabled: wifi.receptionEnabled ? wifi.cloud.fresh && !wifi.buttonPending && (recording || !!wifi.cloud.ready) : leftGlove.connected
        && ![qsTr("停录 · 等待结果"), qsTr("已提交 · 等待文字"), qsTr("识别完成")].includes(leftGlove.status.capture)

    Settings {
        id: preferences
        category: "GloveDashboard"
        property string leftPort: "COM24"
        property string rightPort: "COM15"
        property bool shortcuts: true
        property bool confirmRecording: false
        property int recordKey: 0
        property real zoom: 1
        property real viewAngle: 0
        property real headingAngle: 0
        property string results: "[]"
        property string uploads: "[]"
    }

    GlovePort {
        id: leftGlove
        role: "left"
        portName: preferences.leftPort
        onEventReceived: (type, data) => window.receive(type, data)
    }
    GlovePort {
        id: rightGlove
        role: "right"
        portName: preferences.rightPort
    }

    function receive(type, data) {
        const session = data.session || ""
        if (session === "")
            return
        const recordingNow = type === "wifi" && data.phase === "recording"
        const reset = type === "start" || (recordingNow && cycles[session]?.phase !== "recording")
        const record = (!reset && cycles[session]) || {session: session, time: Qt.formatDateTime(new Date(), "MM-dd HH:mm:ss")}
        // Recording beacons can still carry the previous recognition result.
        if (recordingNow)
            data = {phase: data.phase, frames_left: data.frames_left, frames_right: data.frames_right}
        Object.assign(record, data)
        if (record.latency_ms !== undefined && record.stop_to_text_ms === undefined)
            record.stop_to_text_ms = record.latency_ms
        cycles[session] = record
        if (type !== "upload")
            current = Object.assign({}, record)
        if ((type === "wifi" && (record.text || record.error)) || type === "testDone" || type === "text" || type === "error" || type === "done" || (type === "audio" && record.text))
            preferences.results = saveRecord(preferences.results, record)
        if (type === "done" || (type === "upload" && data.http === undefined))
            preferences.uploads = saveRecord(preferences.uploads, record)
        const keys = Object.keys(cycles)
        if (keys.length > 100)
            delete cycles[keys[0]]
    }

    function saveRecord(serialized, record) {
        const records = JSON.parse(serialized).filter(item => item.session !== record.session)
        records.unshift(record)
        return JSON.stringify(records.slice(0, 60))
    }

    function requestCapture() {
        if (!captureEnabled)
            return
        if (preferences.confirmRecording && !recording)
            confirm.open()
        else
            captureNow()
    }

    Shortcut {
        sequence: preferences.recordKey === 0 ? "F2" : "Ctrl+R"
        enabled: preferences.shortcuts && window.active && !confirm.visible
        onActivated: window.requestCapture()
    }
    Dialog {
        id: confirm
        anchors.centerIn: parent
        title: qsTr("开始双手采集")
        standardButtons: Dialog.Ok | Dialog.Cancel
        modal: true
        onAccepted: if (!window.recording) window.captureNow()
        Label { text: qsTr("左手固件将启动双手采集，并执行已有的识别流程。") }
    }

    header: Rectangle {
        implicitHeight: 78
        color: "#ffffff"
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 30
            anchors.rightMargin: 30
            spacing: 14
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                Label {
                    text: qsTr("双手 IMU 数据看板")
                    font.pixelSize: 26
                    font.bold: true
                }
                Label {
                    text: "v" + wifi.appVersion + "    ·    Ctrl + 1–4 切换页面"
                    color: window.muted
                }
            }
            Repeater {
                model: [
                    { key: "overview", label: qsTr("总览") },
                    { key: "readings", label: qsTr("实时读数") },
                    { key: "history", label: qsTr("记录与分析") },
                    { key: "settings", label: qsTr("设置") }
                ]
                delegate: Button {
                    required property var modelData
                    text: modelData.label
                    checkable: true
                    checked: window.section === modelData.key
                    onClicked: window.section = modelData.key
                }
            }
        }
    }

    ScrollView {
        id: scroll
        anchors.fill: parent
        contentWidth: availableWidth
        clip: true
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

        ColumnLayout {
            width: scroll.availableWidth - 56
            x: 28
            y: 24
            spacing: 16

            GloveCard {
                visible: window.section === "overview" || window.section === "readings"
                Layout.fillWidth: true
                title: qsTr("设备连接")
                RowLayout {
                    Layout.fillWidth: true
                    Button {
                        text: wifi.receptionEnabled ? "切换到串口" : "切换到 Wi-Fi"
                        enabled: !window.recording && (wifi.receptionEnabled || (!leftGlove.connected && !rightGlove.connected))
                        onClicked: wifi.toggle()
                    }
                    Label {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        color: window.muted
                        text: wifi.receptionEnabled ? wifi.status.error || "Wi-Fi   ·   UDP 48150   ·   请将设备和电脑接入同一局域网"
                            : "USB   ·   921600 波特   ·   断开双手串口后可切换 Wi-Fi"
                    }
                    Button {
                        visible: !!wifi.glassState.locked
                        text: wifi.glassState.pairing ? "等待绑定" : "绑定眼镜"
                        onClicked: wifi.pairGlass()
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    visible: wifi.receptionEnabled
                    spacing: 12
                    Repeater {
                        model: ["左手", "右手", "眼镜"]
                        delegate: Rectangle {
                            id: power
                            required property int index
                            required property string modelData
                            readonly property var dataMap: index === 0 ? wifi.status.leftBattery : index === 1 ? wifi.status.rightBattery : wifi.glassState
                            readonly property bool online: index === 0 ? wifi.status.leftSeen : index === 1 ? wifi.status.rightSeen : !!dataMap.online
                            readonly property int pct: dataMap.percent ?? dataMap.battery ?? -1
                            readonly property bool charging: !!dataMap.estimatedCharging
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            implicitHeight: 84
                            radius: 14
                            color: index === 1 ? "#f2effb" : "#edf7f4"
                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 14
                                Column {
                                    Layout.fillWidth: true
                                    spacing: 5
                                    Label { text: power.modelData + (power.online ? "  ·  已连接" : "  ·  等待连接"); font.bold: true }
                                    Label { color: window.muted; text: power.online && power.dataMap.mv > 0 ? (power.dataMap.mv / 1000).toFixed(3) + " V" + (power.charging ? " · 推测" : power.pct >= 0 ? " · 估算" : "") : "暂无电压" }
                                }
                                Label {
                                    font.pixelSize: window.width < 1060 ? 21 : 29
                                    font.bold: true
                                    text: !power.online ? "—" : power.charging ? "充电中" : power.pct >= 0 ? power.pct + "%" : power.dataMap.mv > 4400 ? "异常" : "—"
                                    color: !power.online ? window.muted : power.charging ? "#137558" : power.dataMap.mv > 4400 || (power.pct >= 0 && power.pct <= 10) ? "#ba3939" : "#193631"
                                }
                            }
                        }
                    }
                }
                RowLayout {
                    visible: !wifi.receptionEnabled
                    Layout.fillWidth: true
                    spacing: 14
                    Repeater {
                        model: [leftGlove, rightGlove]
                        delegate: RowLayout {
                            required property int index
                            required property GlovePort modelData
                            Layout.fillWidth: true
                            Label { text: parent.index === 0 ? qsTr("左手") : qsTr("右手") }
                            TextField {
                                Layout.fillWidth: true
                                text: parent.modelData.portName
                                enabled: !parent.modelData.connected
                                onTextEdited: {
                                    if (parent.index === 0)
                                        preferences.leftPort = text
                                    else
                                        preferences.rightPort = text
                                }
                            }
                            Button {
                                text: parent.modelData.connected ? qsTr("断开") : qsTr("连接")
                                onClicked: parent.modelData.toggle()
                            }
                        }
                    }
                    Button {
                        text: qsTr("连接双手")
                    enabled: !leftGlove.connected || !rightGlove.connected
                        onClicked: {
                            if (!leftGlove.connected) leftGlove.toggle()
                            if (!rightGlove.connected) rightGlove.toggle()
                        }
                    }
                }
            }

            RowLayout {
                visible: window.section === "overview"
                Layout.fillWidth: true
                spacing: 14
                GloveHandStatus {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    title: qsTr("左手 · IMU 状态")
                    accent: window.leftAccent
                    showSerialDetails: !wifi.receptionEnabled
                    glove: leftGlove
                }
                GloveHandStatus {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    title: qsTr("右手 · IMU 状态")
                    accent: window.rightAccent
                    tint: "#eeebfb"
                    showSerialDetails: !wifi.receptionEnabled
                    glove: rightGlove
                }
            }

            GloveCard {
                visible: window.section === "overview"
                Layout.fillWidth: true
                title: qsTr("双手 3D")
                RowLayout {
                    CheckBox {
                        id: stableLeftWrist
                        text: qsTr("左腕稳定（重力倾斜）")
                        checked: true
                    }
                    CheckBox {
                        id: lockLeftWrist
                        text: qsTr("固定左腕，单独测手指")
                    }
                    ComboBox {
                        id: testFingerPicker
                        visible: lockLeftWrist.checked
                        Accessible.name: qsTr("选择要测试的左手手指")
                        model: [qsTr("食指"), qsTr("中指"), qsTr("无名指"), qsTr("小指"), qsTr("拇指")]
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    Repeater {
                        model: [leftGlove, rightGlove]
                        delegate: Rectangle {
                            id: stage
                            required property int index
                            required property GlovePort modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.max(250, Math.min(520, window.height * 0.39))
                            radius: 18
                            color: index === 0 ? "#eaf6f3" : "#f1eff9"
                            GloveScene {
                                anchors.fill: parent
                                glove: stage.modelData
                                leftHand: stage.index === 0
                                zoom: preferences.zoom
                                turn: preferences.viewAngle
                                heading: preferences.headingAngle
                                stableWrist: leftHand && stableLeftWrist.checked
                                lockWrist: leftHand && lockLeftWrist.checked
                                testFinger: ["Index", "Middle", "Ring", "Little", "Thumb"][testFingerPicker.currentIndex]
                                onTestStatusChanged: {
                                    if (leftHand)
                                        window.leftFingerTestStatus = testStatus
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                property real startX
                                property real startY
                                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                onPressed: mouse => { startX = mouse.x; startY = mouse.y }
                                onPositionChanged: mouse => {
                                    preferences.headingAngle = Math.max(-180, Math.min(180, preferences.headingAngle + (mouse.x-startX)*0.5))
                                    preferences.viewAngle = Math.max(-65, Math.min(65, preferences.viewAngle + (mouse.y-startY)*0.5))
                                    startX = mouse.x; startY = mouse.y
                                }
                                onWheel: wheel => preferences.zoom = Math.max(0.6, Math.min(1.25, preferences.zoom + wheel.angleDelta.y/2400))
                                onDoubleClicked: { preferences.zoom = 1; preferences.viewAngle = 0; preferences.headingAngle = 0 }
                            }
                            Label {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.margins: 12
                                color: stage.index === 0 ? window.leftAccent : window.rightAccent
                                text: stage.index === 0 ? qsTr("左手") : qsTr("右手")
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                }
                Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: lockLeftWrist.checked
                        ? window.leftFingerTestStatus
                        : qsTr("拖动旋转 · 滚轮缩放 · 双击复位　　① 手背朝上、手指朝屏幕平放，点「张手归零」。② 手指和手掌保持伸直，绕手腕抬起指尖约 45°，点「抬指对齐」。每步静止约 3 秒。")
                    color: window.muted
                }
            }

            GloveCard {
                visible: window.section === "overview"
                Layout.fillWidth: true
                title: qsTr("采集控制")
                accent: "#d47b2a"
                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        text: !wifi.receptionEnabled ? leftGlove.status.capture
                            : !wifi.cloud.fresh ? "等待左手上报" : window.recording ? "正在采集"
                            : wifi.buttonStatus || (wifi.cloud.ready ? "模型就绪" : "等待模型就绪")
                        font.pixelSize: 21
                        font.weight: Font.DemiBold
                    }
                    Button {
                        text: window.recording ? qsTr("结束采集") : qsTr("开始采集")
                        enabled: window.captureEnabled
                        onClicked: window.requestCapture()
                    }
                }
                Label { color: window.muted; text: qsTr("固件以左手协调双手，返回一条合并识别的句子。") }
            }

            ModelTiming {
                visible: window.section === "overview" || window.section === "history"
                Layout.fillWidth: true
                record: window.section === "history" && window.selectedRecord ? window.selectedRecord : window.current
            }

            GloveCard {
                visible: window.section === "readings"
                Layout.fillWidth: true
                title: qsTr("实时读数")
                CheckBox {
                    id: rawCounts
                    text: qsTr("同时显示原始计数")
                    checked: true
                }
                CheckBox {
                    id: correctedGyro
                    text: qsTr("显示零偏校正后的角速度")
                    checked: true
                }
                Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    color: window.muted
                    text: qsTr("把手套平放、伸直手指，分别点击「校准陀螺仪」，保持静止约 3 秒。校准也会重设 3D 基准。加速度含重力。")
                }
            }
            GridLayout {
                visible: window.section === "readings"
                Layout.fillWidth: true
                columns: window.width >= 1100 ? 2 : 1
                columnSpacing: 14
                rowSpacing: 14
                uniformCellWidths: true
                GloveReadings {
                    Layout.fillWidth: true
                    title: qsTr("左手")
                    glove: leftGlove
                    showRaw: rawCounts.checked
                    showCorrected: correctedGyro.checked
                    accent: window.leftAccent
                }
                GloveReadings {
                    Layout.fillWidth: true
                    title: qsTr("右手")
                    glove: rightGlove
                    showRaw: rawCounts.checked
                    showCorrected: correctedGyro.checked
                    accent: window.rightAccent
                }
            }
            GloveCard {
                visible: window.section === "history"
                Layout.fillWidth: true
                title: qsTr("数据识别记录与分析结果")
                Label {
                    visible: preferences.results === "[]"
                    text: qsTr("等待固件返回识别记录")
                    color: window.muted
                }
                Repeater {
                    model: window.section === "history" ? JSON.parse(preferences.results) : []
                    delegate: Button {
                        required property var modelData
                        Layout.fillWidth: true
                        flat: true
                        text: modelData.time + "    " + (modelData.text || modelData.code || modelData.error || "本轮已结束")
                              + "    ·    查看耗时  ↑"
                        onClicked: {
                            window.selectedRecord = modelData
                            scroll.contentItem.contentY = 0
                        }
                    }
                }
            }

            GloveCard {
                visible: window.section === "history"
                Layout.fillWidth: true
                title: qsTr("数据集上传记录")
                accent: "#d47b2a"
                Label {
                    visible: preferences.uploads === "[]"
                    text: qsTr("等待固件上报会话完成或上传确认")
                    color: window.muted
                }
                Repeater {
                    model: window.section === "history" ? JSON.parse(preferences.uploads) : []
                    delegate: Label {
                        required property var modelData
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        text: modelData.time + "    " + modelData.session + "    "
                              + (modelData.uploaded === undefined ? "—" : modelData.uploaded + qsTr(" 帧"))
                              + "    " + (modelData.status || "")
                    }
                }
            }

            GloveCard {
                visible: window.section === "overview" || window.section === "history"
                Layout.fillWidth: true
                title: qsTr("双手传输质量")
                accent: "#6557b9"
                Repeater {
                    model: [leftGlove, rightGlove]
                    delegate: Label {
                        required property int index
                        required property GlovePort modelData
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        text: (index === 0 ? qsTr("左手") : qsTr("右手")) + "  "
                              + modelData.status.frames + qsTr(" 帧") + " · "
                              + qsTr("序号缺口") + " " + modelData.status.missing + " · "
                              + qsTr("板端丢帧") + " " + modelData.status.dropped + " · "
                              + qsTr("到达抖动") + " " + (modelData.status.streaming ? modelData.status.jitter.toFixed(1) : "—") + " ms\n"
                              + modelData.latestAnalysis()
                        color: window.muted
                    }
                }
            }

            GloveCard {
                visible: window.section === "settings"
                Layout.fillWidth: true
                title: qsTr("按键映射设置")
                RowLayout {
                    Label { text: qsTr("开始 / 结束双手采集") }
                    ComboBox {
                        model: ["F2", "Ctrl+R"]
                        currentIndex: preferences.recordKey
                        onActivated: preferences.recordKey = currentIndex
                    }
                }
                Label { text: qsTr("手套实体按键由现有固件控制。"); color: window.muted }
            }

            GloveCard {
                visible: window.section === "settings"
                Layout.fillWidth: true
                title: qsTr("按键交互设置")
                Switch {
                    text: qsTr("启用软件快捷键")
                    checked: preferences.shortcuts
                    onToggled: preferences.shortcuts = checked
                }
                Switch {
                    text: qsTr("开始采集前确认")
                    checked: preferences.confirmRecording
                    onToggled: preferences.confirmRecording = checked
                }
            }

            GloveCard {
                visible: window.section === "settings"
                Layout.fillWidth: true
                title: qsTr("3D 显示设置")
                Repeater {
                    model: [
                        { label: qsTr("缩放"), from: 0.6, to: 1.25 },
                        { label: qsTr("观察角度"), from: -65, to: 65 },
                        { label: qsTr("姿态参考航向"), from: -180, to: 180 }
                    ]
                    delegate: RowLayout {
                        id: settingRow
                        required property int index
                        required property var modelData
                        readonly property real settingValue: index === 0 ? preferences.zoom
                            : index === 1 ? preferences.viewAngle : preferences.headingAngle
                        Layout.fillWidth: true
                        Label { Layout.preferredWidth: 108; text: settingRow.modelData.label }
                        Slider {
                            Layout.fillWidth: true
                            from: parent.modelData.from
                            to: parent.modelData.to
                            value: settingRow.settingValue
                            onMoved: {
                                if (parent.index === 0) preferences.zoom = value
                                else if (parent.index === 1) preferences.viewAngle = value
                                else preferences.headingAngle = value
                            }
                        }
                        Label {
                            Layout.preferredWidth: 65
                            text: settingRow.index === 0 ? settingRow.settingValue.toFixed(2) + "×"
                                : settingRow.settingValue.toFixed(0) + "°"
                        }
                    }
                }
            }
            Item { Layout.preferredHeight: 10 }
        }
    }
}
