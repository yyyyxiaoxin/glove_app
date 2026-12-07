pragma ComponentBehavior: Bound
import QtQuick
import QtQuick3D
import "GloveBindings.js" as Bindings

View3D {
    id: scene
    required property GlovePort glove
    required property bool leftHand
    property real zoom: 1
    property real turn: 0
    property real pitch: 0
    property point pan: Qt.point(0, 0)
    property bool mobileLighting: false
    property color surfaceColor: "#42bfae"
    property real heading: 0
    property bool stableWrist: false
    property bool lockWrist: false
    property string testFinger: "Index"
    property string testStatus: ""
    readonly property var bindings: Bindings.bonesFor(leftHand)
    readonly property var ratios: ({ Little: 0.80, Ring: 0.52, Middle: 0.75, Index: 0.52 })
    property var bones: ({})
    property var restLocal: ({})
    property var restScene: ({})
    property Node wristBone
    property bool rigReady: false

    function collect(node, found) {
        if (!(node instanceof Node))
            return
        const name = node.objectName
        if (name === "Wrist" || /^(Thumb|Index|Middle|Ring|Little)[123]$/.test(name))
            found[name] = node
        for (let i = 0; i < node.children.length; ++i)
            collect(node.children[i], found)
    }

    function prepareRig(root) {
        const found = {}
        collect(root, found)
        const names = Object.keys(found)
        if (names.length !== 16)
            return
        const local = {}
        const world = {}
        for (const name of names) {
            local[name] = snapshotRotation(found[name].rotation)
            world[name] = snapshotRotation(found[name].sceneRotation)
        }
        bones = found
        restLocal = local
        restScene = world
        wristBone = found.Wrist
        rigReady = true
        updatePose()
    }

    function axisAngle(x, y, z, degrees) {
        const angle = degrees * Math.PI / 360
        return Qt.quaternion(Math.cos(angle), x * Math.sin(angle), y * Math.sin(angle), z * Math.sin(angle))
    }

    function snapshotRotation(rotation) {
        // QML value-type wrappers can keep a reference to the node property.
        return Qt.quaternion(rotation.scalar, rotation.x, rotation.y, rotation.z)
    }

    function measured(name, rotations, frame, inverseHeading) {
        const bone = bones[name]
        const pose = rotations[bindings.indexOf(name)]
        if (pose === undefined || pose === null) {
            bone.rotation = restLocal[name]
            return
        }
        const global = frame.times(pose).times(inverseHeading).times(restScene[name])
        bone.rotation = bone.parent.sceneRotation.conjugated().times(global).normalized()
    }

    function gravityFlexion(name, parentGravity, childGravity, limit) {
        if (!parentGravity || !childGravity)
            return 0
        const axis = restScene[name].times(Qt.vector3d(1, 0, 0)).normalized()
        const p = parentGravity
        const c = childGravity
        const from = c.minus(axis.times(c.dotProduct(axis)))
        const to = p.minus(axis.times(p.dotProduct(axis)))
        if (from.length() < 0.35 || to.length() < 0.35)
            return 0
        const angle = Math.atan2(axis.dotProduct(from.crossProduct(to)), from.dotProduct(to))
                      * 180 / Math.PI
        return angle < -3 ? Math.max(-limit, angle) : 0
    }

    function setFlexion(name, angle) {
        bones[name].rotation = restLocal[name].times(axisAngle(1, 0, 0, angle))
    }

    function updateFingerTest() {
        const gravity = glove.alignedGravity
        const palm = gravity[10]
        bones.Wrist.rotation = restLocal.Wrist
        const isThumb = testFinger === "Thumb"
        const proximal = testFinger + (isThumb ? "2" : "1")
        const distal = testFinger + (isThumb ? "3" : "2")
        const nearChannel = bindings.indexOf(proximal)
        const farChannel = bindings.indexOf(distal)
        const near = gravity[nearChannel]
        const far = gravity[farChannel]
        for (const finger of ["Thumb", "Index", "Middle", "Ring", "Little"]) {
            if (finger !== testFinger) {
                for (let segment = 1; segment <= 3; ++segment)
                    setFlexion(finger + segment, 0)
            }
        }
        if (!palm || !near || !far) {
            setFlexion(proximal, 0)
            setFlexion(distal, 0)
            if (!isThumb)
                setFlexion(testFinger + "3", 0)
            testStatus = qsTr("等待 IMU10、IMU%1、IMU%2 的有效轴向数据")
                .arg(nearChannel).arg(farChannel)
            return
        }
        const palmTilt = Math.acos(Math.max(-1, Math.min(1, palm.z))) * 180 / Math.PI
        if (palmTilt > 25) {
            testStatus = qsTr("手背倾斜 %1°，已暂停更新。请放平手背。").arg(palmTilt.toFixed(0))
            return
        }
        const nearAngle = gravityFlexion(proximal, palm, near, isThumb ? 80 : 90)
        const farAngle = gravityFlexion(distal, near, far, isThumb ? 90 : 120)
        setFlexion(proximal, nearAngle)
        setFlexion(distal, farAngle)
        if (!isThumb)
            setFlexion(testFinger + "3", Math.max(-90, farAngle * ratios[testFinger]))
        testStatus = qsTr("手背倾角 %1°  ·  IMU%2 对应屈曲 %3°  ·  IMU%4 对应屈曲 %5°")
            .arg(palmTilt.toFixed(0)).arg(nearChannel).arg(Math.abs(nearAngle).toFixed(0))
            .arg(farChannel).arg(Math.abs(farAngle).toFixed(0))
    }

    function updatePose() {
        if (!rigReady)
            return
        if (lockWrist) {
            updateFingerTest()
            return
        }
        const yaw = axisAngle(0, 0, 1, heading)
        const rotations = glove.rotations
        const wrist = rotations[bindings.indexOf("Wrist")]
        const displayed = stableWrist ? glove.wristTilt : wrist
        const frame = wrist && displayed
            ? yaw.times(displayed).times(wrist.conjugated()) : yaw
        const inverseHeading = yaw.conjugated()
        measured("Wrist", rotations, frame, inverseHeading)
        measured("Thumb2", rotations, frame, inverseHeading)
        measured("Thumb3", rotations, frame, inverseHeading)
        for (const finger of ["Index", "Middle", "Ring", "Little"]) {
            measured(finger + "1", rotations, frame, inverseHeading)
            measured(finger + "2", rotations, frame, inverseHeading)
            const joint = bones[finger + "2"].rotation
            const relative = restLocal[finger + "2"].conjugated().times(joint).normalized()
            const sign = relative.scalar < 0 ? -1 : 1
            const angle = 2 * Math.atan2(sign * relative.x, sign * relative.scalar) * 180 / Math.PI
            const flexion = Math.max(-120, Math.min(0, angle))
            bones[finger + "2"].rotation = restLocal[finger + "2"].times(axisAngle(1, 0, 0, flexion))
            bones[finger + "3"].rotation = restLocal[finger + "3"].times(
                axisAngle(1, 0, 0, Math.max(-90, flexion * ratios[finger])))
        }
    }

    onHeadingChanged: updatePose()
    onStableWristChanged: updatePose()
    onLockWristChanged: updatePose()
    onTestFingerChanged: {
        if (rigReady && lockWrist) {
            for (let segment = 1; segment <= 3; ++segment)
                setFlexion(testFinger + segment, 0)
            updatePose()
        }
    }

    Connections {
        target: scene.glove
        function onChanged() { scene.updatePose() }
    }

    camera: cameraNode
    environment: SceneEnvironment {
        backgroundMode: SceneEnvironment.Transparent
        antialiasingMode: scene.mobileLighting ? SceneEnvironment.NoAA : SceneEnvironment.MSAA
        antialiasingQuality: SceneEnvironment.Medium
    }
    Node {
        position: (scene.wristBone
            ? scene.wristBone.sceneTransform.times(Qt.vector3d(0, 0.055, 0))
            : Qt.vector3d(0, 0.055, 0)).plus(Qt.vector3d(scene.pan.x, scene.pan.y, 0))
        eulerRotation.y: scene.turn
        eulerRotation.x: scene.pitch
        OrthographicCamera {
            id: cameraNode
            z: 0.35
            clipNear: 0.005
            clipFar: 2
            horizontalMagnification: Math.max(1, Math.min(scene.width / 0.22, scene.height / 0.23)) * scene.zoom
            verticalMagnification: horizontalMagnification
        }
        DirectionalLight {
            visible: scene.mobileLighting
            brightness: 1.25
            ambientColor: "#8a9395"
        }
    }
    DirectionalLight {
        eulerRotation: Qt.vector3d(-35, -30, 0)
        ambientColor: "#a6b8ba"
        brightness: 1.35
    }
    DirectionalLight {
        eulerRotation: Qt.vector3d(15, 145, 0)
        brightness: 0.9
    }
    Node {
        eulerRotation.x: 90
        Loader3D {
            sourceComponent: scene.leftHand ? leftAsset : rightAsset
            onLoaded: scene.prepareRig(item)
        }
    }
    Component { id: leftAsset; LeftHand { mobileLighting: scene.mobileLighting; surfaceColor: scene.surfaceColor } }
    Component { id: rightAsset; RightHand { mobileLighting: scene.mobileLighting; surfaceColor: scene.surfaceColor } }
}
