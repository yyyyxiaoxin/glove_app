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
            Qt.matrix4x4(0.999663, 0, -0.0259653, 0, -0.0259653, 0, -0.999663, 0, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.994988, 0, -0.0999987, 0.0126998, -0.0999987, 0, -0.994988, -0.0736391, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.994988, 0, -0.0999987, 0.0126998, -0.0999987, 0, -0.994988, -0.0986391, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.994988, 0, -0.0999986, 0.0126999, -0.0999986, 0, -0.994988, -0.120639, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.977715, 0, 0.209939, -0.0158954, 0.209939, 0, -0.977715, -0.0688719, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.977715, 0, 0.209939, -0.0158953, 0.209939, 0, -0.977715, -0.0908719, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.977715, 0, 0.209938, -0.0158954, 0.209938, 0, -0.977715, -0.110872, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(1, 0, 3.72529e-09, 0.002, 3.72529e-09, 0, -1, -0.077, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(1, 0, 0, 0.002, -4.44089e-16, 0, -1, -0.102, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(1, 0, 0, 0.002, -4.44089e-16, 0, -1, -0.126, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.995942, 0, 0.0899947, -0.00936546, 0.0899947, 0, -0.995942, -0.0741437, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.995942, 0, 0.0899947, -0.00936546, 0.0899947, 0, -0.995942, -0.0981437, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.995942, 0, 0.0899949, -0.00936545, 0.0899949, 0, -0.995942, -0.120144, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.611162, 0, -0.791505, -0.00609159, -0.791505, 0, -0.611162, -0.036289, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.611162, 0, -0.791505, -0.00609158, -0.791505, 0, -0.611162, -0.055289, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.611162, 0, -0.791505, -0.00609158, -0.791505, 0, -0.611162, -0.078289, 0, 1, 0, 0, 0, 0, 0, 1)
        ]
    }

    // Nodes:
    Node {
        id: right_Hand_Rig
        objectName: "Right Hand Rig"
        Model {
            id: right_Hand_Mesh
            objectName: "Right Hand Mesh"
            source: "meshes/right_Hand_Surface_mesh.mesh"
            skin: skin
            materials: [
                skin_and_nails_material
            ]
        }
        Node {
            id: wrist
            objectName: "Wrist"
            rotation: Qt.quaternion(0.707047, -0.707047, 0.00918088, 0.00918088)
            scale: Qt.vector3d(1, 1, 1)
            Node {
                id: index1
                objectName: "Index1"
                position: Qt.vector3d(-0.0181238, 0.072495, 0)
                rotation: Qt.quaternion(0.999312, 0, 0, 0.0370905)
                Node {
                    id: index2
                    objectName: "Index2"
                    position: Qt.vector3d(0, 0.025, 0)
                    rotation: Qt.quaternion(1, 0, 0, -3.72529e-09)
                    scale: Qt.vector3d(1, 1, 1)
                    Node {
                        id: index3
                        objectName: "Index3"
                        position: Qt.vector3d(1.86265e-09, 0.022, 0)
                        rotation: Qt.quaternion(1, 0, 0, -5.21541e-08)
                    }
                }
            }
            Node {
                id: little1
                objectName: "Little1"
                position: Qt.vector3d(0.0316517, 0.0631995, 0)
                rotation: Qt.quaternion(0.992959, 0, 0, -0.118461)
                Node {
                    id: little2
                    objectName: "Little2"
                    position: Qt.vector3d(1.86265e-09, 0.022, 0)
                    rotation: Qt.quaternion(1, 0, 0, -1.04308e-07)
                    scale: Qt.vector3d(1, 1, 1)
                    Node {
                        id: little3
                        objectName: "Little3"
                        position: Qt.vector3d(1.86265e-09, 0.02, 0)
                        rotation: Qt.quaternion(1, 0, 0, 2.6077e-07)
                    }
                }
            }
            Node {
                id: middle1
                objectName: "Middle1"
                position: Qt.vector3d(0, 0.077026, 0)
                rotation: Qt.quaternion(0.999916, 0, 0, -0.0129837)
                scale: Qt.vector3d(1, 1, 1)
                Node {
                    id: middle2
                    objectName: "Middle2"
                    position: Qt.vector3d(-1.47149e-10, 0.025, 0)
                    rotation: Qt.quaternion(1, 0, 0, 1.86265e-09)
                    Node {
                        id: middle3
                        objectName: "Middle3"
                        position: Qt.vector3d(0, 0.024, 0)
                    }
                }
            }
            Node {
                id: ring1
                objectName: "Ring1"
                position: Qt.vector3d(0.0178901, 0.07256, 0)
                rotation: Qt.quaternion(0.998316, 0, 0, -0.0580098)
                Node {
                    id: ring2
                    objectName: "Ring2"
                    position: Qt.vector3d(1.86265e-09, 0.024, 0)
                    rotation: Qt.quaternion(1, 0, 0, 3.72529e-09)
                    scale: Qt.vector3d(1, 1, 1)
                    Node {
                        id: ring3
                        objectName: "Ring3"
                        position: Qt.vector3d(9.31323e-10, 0.022, 0)
                        rotation: Qt.quaternion(1, 0, 0, -6.14673e-08)
                    }
                }
            }
            Node {
                id: thumb1
                objectName: "Thumb1"
                position: Qt.vector3d(-0.0242905, 0.02764, 0)
                rotation: Qt.quaternion(0.903191, 0, 0, 0.429239)
                scale: Qt.vector3d(1, 1, 1)
                Node {
                    id: thumb2
                    objectName: "Thumb2"
                    position: Qt.vector3d(0, 0.019, 0)
                    rotation: Qt.quaternion(1, 0, 0, -2.98023e-08)
                    scale: Qt.vector3d(1, 1, 1)
                    Node {
                        id: thumb3
                        objectName: "Thumb3"
                        position: Qt.vector3d(3.72529e-09, 0.023, 0)
                        rotation: Qt.quaternion(1, 0, 0, -8.9407e-08)
                        scale: Qt.vector3d(1, 1, 1)
                    }
                }
            }
        }
    }

    // Animations:
}
