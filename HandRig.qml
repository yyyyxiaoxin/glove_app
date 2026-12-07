import QtQuick
import QtQuick3D

DemoHand {
    id: rig

    required property HandTracking tracking
    property real curl: 0
    property real turn: 0
    readonly property var segments: [
        "Thumb1", "Thumb2", "Thumb3", "Index1", "Index2", "Index3",
        "Middle1", "Middle2", "Middle3", "Ring1", "Ring2", "Ring3",
        "Little1", "Little2", "Little3"
    ]
    property var bones: []
    property var restDirections: []
    readonly property vector3d focusPoint: bones.length === 16
        ? bones[0].sceneTransform.times(Qt.vector3d(0, 53, 0))
        : Qt.vector3d(0, 53, 0)

    function findBones(node, found) {
        if (node.objectName)
            found[node.objectName] = node
        for (let i = 0; i < node.children.length; ++i)
            findBones(node.children[i], found)
    }

    function updatePose() {
        if (bones.length !== 16)
            return

        const rotations = tracking.rotations
        const live = rotations.length === bones.length
        const side = live ? tracking.handScaleX : 1
        rig.scale = Qt.vector3d(side, 1, 1)
        if (live) {
            const wrist = rotations[0]
            // A reflection on the rig's parent axis must be conjugated by the wrist.
            bones[0].rotation = Qt.quaternion(wrist.scalar, wrist.x, side * wrist.y, side * wrist.z)
            for (let i = 1; i < bones.length; ++i)
                bones[i].rotation = rotations[i]
        } else {
            bones[0].eulerRotation = Qt.vector3d(-12, turn, 0)
            for (let i = 0; i < restDirections.length; ++i) {
                const direction = restDirections[i]
                const amount = i < 3 ? 0.52 : 1
                const angle = [57, 86, 58][i % 3] * curl * amount * Math.PI / 360
                const sine = Math.sin(angle)
                bones[i + 1].rotation = Qt.quaternion(Math.cos(angle),
                    direction.y * sine, -direction.x * sine, 0)
            }
        }
    }

    Component.onCompleted: {
        const nodes = {}
        findBones(rig, nodes)
        nodes.HandMesh.materials[0].cullMode = Material.NoCulling
        const resolved = [nodes.Wrist]
        const directions = []
        for (let i = 0; i < segments.length; ++i) {
            const next = i % 3 === 2 ? i : i + 1
            resolved.push(nodes[segments[i]])
            directions.push(nodes[segments[next]].position.normalized())
        }
        restDirections = directions
        bones = resolved
        tracking.setRestDirections(directions)
        updatePose()
    }

    onCurlChanged: updatePose()
    onTurnChanged: updatePose()

    Connections {
        target: rig.tracking
        function onPoseChanged() { rig.updatePose() }
    }
}
