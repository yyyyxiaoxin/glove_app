import QtQuick
import QtQuick3D

Node {
    id: root
    objectName: "Root"

    // Resources
    property url textureData: "maps/right/base-color.jpg"
    property url textureData8: "maps/right/metallic-roughness.png"
    property url textureData10: "maps/right/normal.png"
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
        id: principledMaterial_material
        objectName: "PrincipledMaterial"
        baseColorMap: _0_texture
        metalnessMap: _1_texture
        roughnessMap: _1_texture
        metalnessChannel: Material.B
        roughnessChannel: Material.G
        metalness: 0.4
        emissiveMap: _0_texture
        emissiveFactor: Qt.vector3d(0.28, 0.28, 0.28)
        roughness: 1
        normalMap: _2_texture
        cullMode: PrincipledMaterial.NoCulling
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
            Qt.matrix4x4(0.994988, 0, -0.0999987, 0.019325, -0.0999987, 0, -0.994988, -0.0554787, 0, 1, 0, -0.000632139, 0, 0, 0, 1),
            Qt.matrix4x4(0.994988, 0, -0.0999987, 0.0158239, -0.0999987, 0, -0.994988, -0.0934117, 0, 1, 0, -0.00823325, 0, 0, 0, 1),
            Qt.matrix4x4(0.994988, 0, -0.0999986, 0.0157201, -0.0999986, 0, -0.994988, -0.116123, 0, 1, 0, 0.00700758, 0, 0, 0, 1),
            Qt.matrix4x4(0.977715, 0, 0.209939, -0.00923437, 0.209939, 0, -0.977715, -0.0558317, 0, 1, 0, -0.00318299, 0, 0, 0, 1),
            Qt.matrix4x4(0.977715, 0, 0.209939, -0.0102839, 0.209939, 0, -0.977715, -0.0804474, 0, 1, 0, 0.00411433, 0, 0, 0, 1),
            Qt.matrix4x4(0.977715, 0, 0.209938, -0.00588506, 0.209938, 0, -0.977715, -0.0994586, 0, 1, 0, 0.00442184, 0, 0, 0, 1),
            Qt.matrix4x4(1, 0, 3.72529e-09, 0.00495518, 3.72529e-09, 0, -1, -0.0576039, 0, 1, 0, -0.00274357, 0, 0, 0, 1),
            Qt.matrix4x4(1, 0, 0, 0.00619397, -4.44089e-16, 0, -1, -0.0950775, 0, 1, 0, -0.00638571, 0, 0, 0, 1),
            Qt.matrix4x4(1, 0, 0, 0.00588427, -4.44089e-16, 0, -1, -0.119544, 0, 1, 0, 0.0113592, 0, 0, 0, 1),
            Qt.matrix4x4(0.995942, 0, 0.0899947, -0.00510602, 0.0899947, 0, -0.995942, -0.0570562, 0, 1, 0, -0.00858286, 0, 0, 0, 1),
            Qt.matrix4x4(0.995942, 0, 0.0899947, -0.00299338, 0.0899947, 0, -0.995942, -0.09076, 0, 1, 0, 0.000829336, 0, 0, 0, 1),
            Qt.matrix4x4(0.995942, 0, 0.0899949, -0.000341879, 0.0899949, 0, -0.995942, -0.11322, 0, 1, 0, 0.0115603, 0, 0, 0, 1),
            Qt.matrix4x4(0.611162, 0, -0.791505, 0.000788127, -0.791505, 0, -0.611162, -0.0385192, 0, 1, 0, -0.0135726, 0, 0, 0, 1),
            Qt.matrix4x4(0.611162, 0, -0.791505, -0.00980203, -0.791505, 0, -0.611162, -0.0607825, 0, 1, 0, -0.00258799, 0, 0, 0, 1),
            Qt.matrix4x4(0.611162, 0, -0.791505, -0.0251706, -0.791505, 0, -0.611162, -0.0824313, 0, 1, 0, 0.0225924, 0, 0, 0, 1)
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
                principledMaterial_material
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
                position: Qt.vector3d(-0.0233844, 0.0538935, 0.000632139)
                rotation: Qt.quaternion(0.999312, 0, 0, 0.0370905)
                Node {
                    id: index2
                    objectName: "Index2"
                    position: Qt.vector3d(0.0035011, 0.037933, 0.00760111)
                    rotation: Qt.quaternion(1, 0, 0, -3.72529e-09)
                    scale: Qt.vector3d(1, 1, 1)
                    Node {
                        id: index3
                        objectName: "Index3"
                        position: Qt.vector3d(0.000103748, 0.0227115, -0.0152408)
                        rotation: Qt.quaternion(1, 0, 0, -5.21541e-08)
                    }
                }
            }
            Node {
                id: little1
                objectName: "Little1"
                position: Qt.vector3d(0.0221099, 0.0520922, 0.00318299)
                rotation: Qt.quaternion(0.992959, 0, 0, -0.118461)
                Node {
                    id: little2
                    objectName: "Little2"
                    position: Qt.vector3d(0.00104957, 0.0246157, -0.00729732)
                    rotation: Qt.quaternion(1, 0, 0, -1.04308e-07)
                    scale: Qt.vector3d(1, 1, 1)
                    Node {
                        id: little3
                        objectName: "Little3"
                        position: Qt.vector3d(-0.00439892, 0.0190112, -0.000307506)
                        rotation: Qt.quaternion(1, 0, 0, 2.6077e-07)
                    }
                }
            }
            Node {
                id: middle1
                objectName: "Middle1"
                position: Qt.vector3d(-0.00345781, 0.0577132, 0.00274357)
                rotation: Qt.quaternion(0.999916, 0, 0, -0.0129837)
                scale: Qt.vector3d(1, 1, 1)
                Node {
                    id: middle2
                    objectName: "Middle2"
                    position: Qt.vector3d(-0.00123879, 0.0374735, 0.00364214)
                    rotation: Qt.quaternion(1, 0, 0, 1.86265e-09)
                    Node {
                        id: middle3
                        objectName: "Middle3"
                        position: Qt.vector3d(0.000309699, 0.0244662, -0.0177449)
                    }
                }
            }
            Node {
                id: ring1
                objectName: "Ring1"
                position: Qt.vector3d(0.0116801, 0.0560808, 0.00858286)
                rotation: Qt.quaternion(0.998316, 0, 0, -0.0580098)
                Node {
                    id: ring2
                    objectName: "Ring2"
                    position: Qt.vector3d(-0.00211264, 0.0337038, -0.00941219)
                    rotation: Qt.quaternion(1, 0, 0, 3.72529e-09)
                    scale: Qt.vector3d(1, 1, 1)
                    Node {
                        id: ring3
                        objectName: "Ring3"
                        position: Qt.vector3d(-0.00265148, 0.0224605, -0.0107309)
                        rotation: Qt.quaternion(1, 0, 0, -6.14673e-08)
                    }
                }
            }
            Node {
                id: thumb1
                objectName: "Thumb1"
                position: Qt.vector3d(-0.0303644, 0.0237141, 0.0135726)
                rotation: Qt.quaternion(0.903191, 0, 0, 0.429239)
                scale: Qt.vector3d(1, 1, 1)
                Node {
                    id: thumb2
                    objectName: "Thumb2"
                    position: Qt.vector3d(0.0105902, 0.0222632, -0.0109846)
                    rotation: Qt.quaternion(1, 0, 0, -2.98023e-08)
                    scale: Qt.vector3d(1, 1, 1)
                    Node {
                        id: thumb3
                        objectName: "Thumb3"
                        position: Qt.vector3d(0.0153686, 0.0216488, -0.0251804)
                        rotation: Qt.quaternion(1, 0, 0, -8.9407e-08)
                        scale: Qt.vector3d(1, 1, 1)
                    }
                }
            }
        }
    }

    // Animations:
}
