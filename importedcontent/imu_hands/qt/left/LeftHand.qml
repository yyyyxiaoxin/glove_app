import QtQuick
import QtQuick3D

Node {
    id: root
    objectName: "Root"

    // Resources
    property url textureData: "maps/base-color.png"
    property url textureData8: "maps/roughness.png"
    property url textureData10: "maps/normal.png"
    Texture {
        id: _0_texture
        generateMipmaps: true
        mipFilter: Texture.Linear
        source: root.textureData
    }
    Texture {
        id: _1_texture
        generateMipmaps: true
        mipFilter: Texture.Linear
        source: root.textureData8
    }
    Texture {
        id: _2_texture
        generateMipmaps: true
        mipFilter: Texture.Linear
        source: root.textureData10
    }
    PrincipledMaterial {
        id: skin_and_nails_material
        objectName: "Skin and nails"
        baseColorMap: _0_texture
        roughnessMap: _1_texture
        metalness: 0
        roughness: 1
        roughnessChannel: Material.G
        normalMap: _2_texture
        normalStrength: 0.5799999833106995
        alphaMode: PrincipledMaterial.Opaque
    }
    Skin {
        id: skin
        joints: [
            wrist,
            index1,
            index2,
            index3,
            little1,
            little2,
            little3,
            middle1,
            middle2,
            middle3,
            ring1,
            ring2,
            ring3,
            thumb1,
            thumb2,
            thumb3
        ]
        inverseBindPoses: [
            Qt.matrix4x4(0.997557, 0, 0.0698588, 0, 0.0698588, 0, -0.997557, 0, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.99523, 0, 0.0975525, -0.0225468, 0.0975525, 0, -0.99523, -0.0688557, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.99523, 0, 0.0975523, -0.0225468, 0.0975523, 0, -0.99523, -0.0938557, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.99523, 0, 0.0975523, -0.0225468, 0.0975523, 0, -0.99523, -0.115856, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.998021, 0, -0.0628773, 0.0352497, -0.0628773, 0, -0.998021, -0.0620699, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.998021, 0, -0.0628771, 0.0352497, -0.0628771, 0, -0.998021, -0.0840699, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.998021, 0, -0.0628776, 0.0352497, -0.0628776, 0, -0.998021, -0.10407, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.999946, 0, 0.0103583, -0.00439989, 0.0103583, 0, -0.999946, -0.0737893, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.999946, 0, 0.0103583, -0.00439989, 0.0103583, 0, -0.999946, -0.0987893, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.999946, 0, 0.0103583, -0.00439989, 0.0103583, 0, -0.999946, -0.122789, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.999883, 0, 0.0152691, 0.0175113, 0.0152691, 0, -0.999883, -0.0703675, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.999883, 0, 0.0152691, 0.0175113, 0.0152691, 0, -0.999883, -0.0943675, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.999884, 0, 0.015269, 0.0175113, 0.015269, 0, -0.999884, -0.116367, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.611162, 0, 0.791505, 0.00609159, 0.791505, 0, -0.611162, -0.036289, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.611162, 0, 0.791505, 0.00609159, 0.791505, 0, -0.611162, -0.055289, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.611162, 0, 0.791505, 0.00609158, 0.791505, 0, -0.611162, -0.078289, 0, 1, 0, 0, 0, 0, 0, 1)
        ]
    }

    // Nodes:
    Node {
        id: left_Hand_Rig
        objectName: "Left Hand Rig"
        Model {
            id: left_Hand_Mesh
            objectName: "Left Hand Mesh"
            source: "meshes/left_Hand_Surface_mesh.mesh"
            skin: skin
            materials: [
                skin_and_nails_material
            ]
        }
        Node {
            id: wrist
            objectName: "Wrist"
            rotation: Qt.quaternion(0.706675, -0.706675, -0.0247139, -0.0247139)
            scale: Qt.vector3d(1, 1, 1)
            Node {
                id: index1
                objectName: "Index1"
                position: Qt.vector3d(0.0244515, 0.0682025, 0)
                rotation: Qt.quaternion(0.999903, 0, 0, -0.0138956)
                Node {
                    id: index2
                    objectName: "Index2"
                    position: Qt.vector3d(1.86265e-09, 0.025, 0)
                    rotation: Qt.quaternion(1, 0, 0, 8.3819e-08)
                    scale: Qt.vector3d(1, 1, 1)
                    Node {
                        id: index3
                        objectName: "Index3"
                        position: Qt.vector3d(-9.31323e-10, 0.022, 0)
                        rotation: Qt.quaternion(1, 0, 0, 1.49012e-08)
                    }
                }
            }
            Node {
                id: little1
                objectName: "Little1"
                position: Qt.vector3d(-0.04316, 0.0568545, 0)
                rotation: Qt.quaternion(0.997795, 0, 0, 0.0663685)
                scale: Qt.vector3d(1, 1, 1)
                Node {
                    id: little2
                    objectName: "Little2"
                    position: Qt.vector3d(4.65661e-09, 0.022, 0)
                    rotation: Qt.quaternion(1, 0, 0, -1.02445e-07)
                    Node {
                        id: little3
                        objectName: "Little3"
                        position: Qt.vector3d(0, 0.02, 0)
                        rotation: Qt.quaternion(1, 0, 0, 2.30968e-07)
                    }
                }
            }
            Node {
                id: middle1
                objectName: "Middle1"
                position: Qt.vector3d(0, 0.0739203, 0)
                rotation: Qt.quaternion(0.999557, 0, 0, 0.0297742)
                Node {
                    id: middle2
                    objectName: "Middle2"
                    position: Qt.vector3d(1.16415e-10, 0.025, 0)
                    rotation: Qt.quaternion(1, 0, 0, -5.58794e-09)
                    scale: Qt.vector3d(1, 1, 1)
                    Node {
                        id: middle3
                        objectName: "Middle3"
                        position: Qt.vector3d(-2.32831e-10, 0.024, 0)
                        rotation: Qt.quaternion(1, 0, 0, 4.65661e-10)
                        scale: Qt.vector3d(1, 1, 1)
                    }
                }
            }
            Node {
                id: ring1
                objectName: "Ring1"
                position: Qt.vector3d(-0.0213285, 0.069306, 0)
                rotation: Qt.quaternion(0.999627, 0, 0, 0.0273196)
                scale: Qt.vector3d(1, 1, 1)
                Node {
                    id: ring2
                    objectName: "Ring2"
                    position: Qt.vector3d(-2.32831e-10, 0.024, 0)
                    rotation: Qt.quaternion(1, 0, 0, -7.91624e-09)
                    scale: Qt.vector3d(1, 1, 1)
                    Node {
                        id: ring3
                        objectName: "Ring3"
                        position: Qt.vector3d(1.16415e-10, 0.022, 0)
                        rotation: Qt.quaternion(1, 0, 0, 3.81842e-08)
                    }
                }
            }
            Node {
                id: thumb1
                objectName: "Thumb1"
                position: Qt.vector3d(0.0230527, 0.0286805, 0)
                rotation: Qt.quaternion(0.912404, 0, 0, -0.40929)
                Node {
                    id: thumb2
                    objectName: "Thumb2"
                    position: Qt.vector3d(9.31323e-10, 0.019, 0)
                    rotation: Qt.quaternion(1, 0, 0, -3.72529e-08)
                    Node {
                        id: thumb3
                        objectName: "Thumb3"
                        position: Qt.vector3d(0, 0.023, 0)
                        rotation: Qt.quaternion(1, 0, 0, 8.19564e-08)
                    }
                }
            }
        }
    }

    // Animations:
}
