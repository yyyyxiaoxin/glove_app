import QtQuick
import QtQuick.Controls.Basic

Rectangle {
    id: root
    required property GlovePort leftGlove
    required property GlovePort rightGlove
    required property int viewMode
    property color tint: "#e0f4ee"
    property real magnification: 1
    property real yaw: -18
    property real pitch: -12
    property real panX: 0
    property real panY: 0
    readonly property bool manipulating: modelTouch.active || orbit.active || pinch.active
    signal overviewSwipeMoved(real delta)
    signal overviewSwipeFinished(bool cancelled)
    radius: 23
    gradient: Gradient {
        GradientStop { position: 0; color: "#f7fffd" }
        GradientStop { position: 1; color: root.tint; Behavior on color { ColorAnimation { duration: 320 } } }
    }
    function reset() {
        yaw = -18
        pitch = -12
        magnification = 1
        panX = 0
        panY = 0
    }
    Behavior on yaw { enabled: !root.manipulating; NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
    Behavior on pitch { enabled: !root.manipulating; NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
    Behavior on magnification { enabled: !root.manipulating; NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
    Behavior on panX { enabled: !root.manipulating; NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
    Behavior on panY { enabled: !root.manipulating; NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

    GloveScene {
        id: scene
        anchors.fill: parent
        anchors.margins: 6
        glove: root.viewMode === 2 ? root.rightGlove : root.leftGlove
        leftHand: root.viewMode !== 2
        rightGlove: root.viewMode === 0 ? root.rightGlove : null
        mobileLighting: true
        zoom: root.magnification
        turn: root.yaw
        pitch: root.pitch
        pan: Qt.point(root.panX, root.panY)
    }
    Label {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.margins: 13
        visible: root.viewMode !== 0
        text: root.viewMode === 1 ? qsTr("左手") : qsTr("右手")
        color: "#24544d"
        font.weight: Font.DemiBold
    }
    PointHandler { id: modelTouch }
    DragHandler {
        id: orbit
        target: null
        maximumPointCount: 1
        property int gesture: 0
        onActiveChanged: {
            if (active) {
                gesture = 0
            } else if (gesture === 1) {
                gesture = 0
                root.overviewSwipeFinished(false)
            }
        }
        onCanceled: {
            if (gesture === 1) {
                gesture = 0
                root.overviewSwipeFinished(true)
            }
        }
        onTranslationChanged: (delta) => {
            if (active && !pinch.active) {
                if (gesture === 0 && (activeTranslation.x !== 0 || activeTranslation.y !== 0))
                    gesture = activeTranslation.x > 1.35 * Math.abs(activeTranslation.y) ? 1 : 2
                if (gesture === 1) {
                    root.overviewSwipeMoved(activeTranslation.x)
                    return
                }
                root.yaw -= delta.x * 0.65
                root.pitch = Math.max(-85, Math.min(85, root.pitch + delta.y * 0.55))
            }
        }
    }
    PinchHandler {
        id: pinch
        target: null
        onScaleChanged: (delta) => {
            if (active)
                root.magnification = Math.max(0.65, Math.min(2.6, root.magnification * delta))
        }
        onTranslationChanged: (delta) => {
            if (active) {
                const unit = 1 / Math.max(1, scene.pixelsPerMeter)
                const limit = 0.09
                root.panX = Math.max(-limit, Math.min(limit, root.panX - delta.x * unit))
                root.panY = Math.max(-limit, Math.min(limit, root.panY + delta.y * unit))
            }
        }
    }
    WheelHandler {
        target: null
        onWheel: event => {
            root.magnification = Math.max(0.65, Math.min(2.6, root.magnification * Math.exp(event.angleDelta.y / 750)))
            event.accepted = true
        }
    }
}
