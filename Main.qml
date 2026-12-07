import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick3D
import QtMultimedia

ApplicationWindow {
    id: window
    width: 1120
    height: 720
    minimumWidth: mobile ? 300 : 480
    minimumHeight: mobile ? 260 : 540
    visible: true
    title: qsTr("手部姿态捕捉")
    color: "#101a1b"
    font.family: "Microsoft YaHei UI"
    font.pixelSize: 14
    palette.windowText: "#f0f6f3"
    palette.text: "#f0f6f3"
    palette.buttonText: "#f0f6f3"
    palette.button: "#28403c"
    palette.highlight: "#79e9bd"
    palette.highlightedText: "#102922"
    palette.accent: "#79e9bd"

    readonly property color muted: "#a5b9b3"
    readonly property color accent: "#79e9bd"
    readonly property bool compact: mobile ? height >= width : width < 850
    readonly property bool mobile: Qt.platform.os === "android"
    readonly property bool hasCamera: devices.videoInputs.length > 0
    readonly property cameraDevice frontCamera: cameraFor(CameraDevice.FrontFace)
    readonly property cameraDevice backCamera: cameraFor(CameraDevice.BackFace)
    property bool preferFrontCamera: true

    function cameraFor(position) {
        for (const device of devices.videoInputs) {
            if (device.position === position)
                return device
        }
        return devices.defaultVideoInput
    }

    HandTracking {
        id: tracker
        videoSink: preview.videoSink
        mirrored: preview.mirrored
    }

    MediaDevices { id: devices }

    CaptureSession {
        camera: Camera {
            id: camera
            cameraDevice: window.mobile ? (window.preferFrontCamera ? window.frontCamera
                                                                     : window.backCamera)
                                        : devices.defaultVideoInput
            active: tracker.ready && window.hasCamera
                    && (!window.mobile || Application.state === Qt.ApplicationActive)
            onErrorOccurred: (error, errorString) => tracker.cameraError(errorString)
        }
        videoOutput: preview
    }

    onHasCameraChanged: {
        if (!hasCamera)
            tracker.cameraError(qsTr("摄像头已断开。"))
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: window.compact ? 18 : 28
        spacing: 18

        RowLayout {
            Layout.fillWidth: true
            spacing: 16

            Label {
                Layout.fillWidth: true
                text: qsTr("手部姿态捕捉")
                font.pixelSize: window.compact ? 24 : 30
                font.weight: Font.DemiBold
            }

            Button {
                id: captureButton
                Layout.preferredHeight: 40
                leftPadding: 16
                rightPadding: 16
                enabled: window.mobile || tracker.running || window.hasCamera
                text: tracker.running ? qsTr("关闭摄像头") : qsTr("启动摄像头")
                contentItem: Label {
                    text: captureButton.text
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    color: captureButton.enabled && !tracker.running ? "#102922" : window.palette.buttonText
                }
                background: Rectangle {
                    radius: 8
                    color: !captureButton.enabled ? "#263331"
                         : tracker.running ? (captureButton.down ? "#36564d" : "#28403c")
                         : (captureButton.down ? "#5bce9f" : window.accent)
                    border.width: captureButton.visualFocus ? 2 : 0
                    border.color: "white"
                }
                onClicked: {
                    if (tracker.running)
                        tracker.stop()
                    else
                        tracker.start()
                }
            }
        }

        GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: window.compact ? 1 : 2
            columnSpacing: 16
            rowSpacing: 14
            uniformCellWidths: true
            uniformCellHeights: true

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: "#182526"
                border.color: "#304341"
                radius: 14

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 4
                        Layout.rightMargin: 4
                        Label {
                            Layout.fillWidth: true
                            text: qsTr("摄像头预览")
                            font.weight: Font.DemiBold
                        }
                        Button {
                            visible: window.mobile && window.frontCamera.id !== window.backCamera.id
                            text: window.preferFrontCamera ? qsTr("前置") : qsTr("后置")
                            Accessible.name: qsTr("切换前后摄像头")
                            onClicked: {
                                window.preferFrontCamera = !window.preferFrontCamera
                                mirror.checked = window.preferFrontCamera
                            }
                        }
                        CheckBox {
                            id: mirror
                            checked: true
                            text: qsTr("镜像")
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        color: "#0c1516"
                        radius: 8
                        clip: true

                        VideoOutput {
                            id: preview
                            anchors.fill: parent
                            fillMode: VideoOutput.PreserveAspectFit
                            mirrored: mirror.checked !== (window.mobile
                                      && camera.cameraDevice.position === CameraDevice.FrontFace)
                            visible: camera.active
                        }

                        LandmarkOverlay {
                            anchors.fill: preview
                            visible: preview.visible
                            points: tracker.points
                            videoRect: preview.contentRect
                        }

                        Label {
                            anchors.centerIn: parent
                            width: parent.width - 36
                            visible: !camera.active
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            color: window.muted
                            text: !window.hasCamera && !tracker.running
                                ? qsTr("未检测到摄像头")
                                : tracker.status
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: "#182526"
                border.color: "#304341"
                radius: 14

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 4
                        Layout.rightMargin: 4
                        Layout.minimumHeight: mirror.implicitHeight

                        Label {
                            Layout.fillWidth: true
                            text: qsTr("3D 蒙皮模型")
                            font.weight: Font.DemiBold
                        }

                        Label {
                            color: tracker.handedness ? window.accent : window.muted
                            text: tracker.handedness === "Left" ? qsTr("左手")
                                : tracker.handedness === "Right" ? qsTr("右手")
                                : tracker.ready ? qsTr("等待手部")
                                : qsTr("演示")
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        color: "#101d1e"
                        radius: 8
                        clip: true

                        View3D {
                            id: viewport
                            anchors.fill: parent
                            camera: modelCamera
                            environment: SceneEnvironment {
                                backgroundMode: SceneEnvironment.Transparent
                                antialiasingMode: SceneEnvironment.MSAA
                                antialiasingQuality: SceneEnvironment.High
                            }

                            OrthographicCamera {
                                id: modelCamera
                                x: hand.focusPoint.x
                                y: hand.focusPoint.y
                                z: 260
                                clipFar: 600
                                horizontalMagnification: Math.max(0.1,
                                    Math.min(viewport.height / 158, viewport.width / 170))
                                verticalMagnification: horizontalMagnification
                            }

                            DirectionalLight {
                                eulerRotation: Qt.vector3d(-32, -28, 0)
                                color: "#dcfff3"
                                ambientColor: "#a4b7b1"
                                brightness: 1.55
                            }

                            DirectionalLight {
                                eulerRotation: Qt.vector3d(-18, 135, 0)
                                color: "#a2c7ff"
                                brightness: 1.25
                            }

                            HandRig {
                                id: hand
                                tracking: tracker
                                curl: curlSlider.value
                                turn: turnSlider.value
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 4
                        Layout.rightMargin: 4
                        enabled: tracker.handedness === ""

                        Label { text: qsTr("弯曲"); color: window.muted }
                        Slider {
                            id: curlSlider
                            Layout.fillWidth: true
                            Accessible.name: qsTr("手指弯曲")
                        }
                        Label { text: qsTr("旋转"); color: window.muted }
                        Slider {
                            id: turnSlider
                            Layout.fillWidth: true
                            from: -70
                            to: 70
                            value: -12
                            Accessible.name: qsTr("手掌旋转")
                        }
                    }
                }
            }
        }

        Label {
            Layout.fillWidth: true
            visible: camera.active
            color: window.muted
            text: tracker.handedness ? qsTr("跟踪中 · 21 个关键点 · 16 根驱动骨") : tracker.status
        }
    }
}
