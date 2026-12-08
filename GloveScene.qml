pragma ComponentBehavior: Bound
import QtQuick
import QtQuick3D

View3D {
    id: scene
    required property GlovePort glove
    required property bool leftHand
    property GlovePort rightGlove: null
    readonly property bool dualView: rightGlove !== null
    property real zoom: 1
    property real turn: 0
    property real pitch: 0
    property point pan: Qt.point(0, 0)
    property bool mobileLighting: false
    property real heading: 0
    property bool stableWrist: false
    property bool lockWrist: false
    property string testFinger: "Index"
    readonly property string testStatus: leftHand ? leftRig.testStatus : rightRig.testStatus
    readonly property real pixelsPerMeter: cameraNode.horizontalMagnification

    function palmCenter(rig) {
        return rig.wristBone
            ? rig.wristBone.sceneTransform.times(Qt.vector3d(0, 0.055, 0))
            : Qt.vector3d(rig.x, 0.055, 0)
    }

    camera: cameraNode
    environment: SceneEnvironment {
        backgroundMode: SceneEnvironment.Transparent
        antialiasingMode: scene.mobileLighting ? SceneEnvironment.NoAA : SceneEnvironment.MSAA
        antialiasingQuality: SceneEnvironment.Medium
    }

    GloveRig {
        id: leftRig
        x: scene.dualView ? -0.078 : 0
        glove: scene.leftHand ? scene.glove : null
        leftHand: true
        heading: scene.heading
        stableWrist: scene.stableWrist
        lockWrist: scene.lockWrist
        testFinger: scene.testFinger
    }
    GloveRig {
        id: rightRig
        x: scene.dualView ? 0.078 : 0
        glove: scene.dualView ? scene.rightGlove : scene.leftHand ? null : scene.glove
        leftHand: false
        heading: scene.heading
        stableWrist: scene.stableWrist
        lockWrist: scene.lockWrist
        testFinger: scene.testFinger
    }

    Node {
        readonly property vector3d center: scene.dualView
            ? scene.palmCenter(leftRig).plus(scene.palmCenter(rightRig)).times(0.5)
            : scene.palmCenter(scene.leftHand ? leftRig : rightRig)
        position: center.plus(Qt.vector3d(scene.pan.x, scene.pan.y, 0))
        eulerRotation.y: scene.turn
        eulerRotation.x: scene.pitch
        OrthographicCamera {
            id: cameraNode
            z: 0.35
            clipNear: 0.005
            clipFar: 2
            horizontalMagnification: Math.max(1, Math.min(scene.width / (scene.dualView ? 0.30 : 0.22),
                                                          scene.height / 0.25)) * scene.zoom
            verticalMagnification: horizontalMagnification
        }
        DirectionalLight {
            visible: scene.mobileLighting
            eulerRotation: Qt.vector3d(-20, -18, 0)
            brightness: 0.92
        }
        DirectionalLight {
            visible: scene.mobileLighting
            eulerRotation: Qt.vector3d(24, 150, 0)
            brightness: 0.44
        }
    }
    DirectionalLight {
        eulerRotation: Qt.vector3d(-35, -30, 0)
        ambientColor: scene.mobileLighting ? "#636363" : "#a6b8ba"
        brightness: scene.mobileLighting ? 0.38 : 1.35
    }
    DirectionalLight {
        visible: !scene.mobileLighting
        eulerRotation: Qt.vector3d(15, 145, 0)
        brightness: 0.9
    }
}
