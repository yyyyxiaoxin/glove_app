import QtQuick
import QtQuick3D

Node {
    id: root
    objectName: "Root"

    // Resources
    PrincipledMaterial {
        id: jade_material
        objectName: "Jade"
        baseColor: "#ff5dd1bf"
        metalness: 0.14000000059604645
        roughness: 0.36000001430511475
        alphaMode: PrincipledMaterial.Opaque
    }
    Skin {
        id: handSkin
        joints: [
            wrist,
            thumb1,
            thumb2,
            thumb3,
            index1,
            index2,
            index3,
            middle1,
            middle2,
            middle3,
            ring1,
            ring2,
            ring3,
            little1,
            little2,
            little3
        ]
        inverseBindPoses: [
            Qt.matrix4x4(1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1),
            Qt.matrix4x4(1, 0, 0, 24, 0, 1, 0, -21, 0, 0, 1, 0, 0, 0, 0, 1),
            Qt.matrix4x4(1, 0, 0, 38.5945, 0, 1, 0, -34.6748, 0, 0, 1, 0, 0, 0, 0, 1),
            Qt.matrix4x4(1, 0, 0, 50.2701, 0, 1, 0, -45.6147, 0, 0, 1, 0, 0, 0, 0, 1),
            Qt.matrix4x4(1, 0, 0, 19, 0, 1, 0, -53, 0, 0, 1, 0, 0, 0, 0, 1),
            Qt.matrix4x4(1, 0, 0, 22.2484, 0, 1, 0, -77.7881, 0, 0, 1, 0, 0, 0, 0, 1),
            Qt.matrix4x4(1, 0, 0, 24.4574, 0, 1, 0, -94.6439, 0, 0, 1, 0, 0, 0, 0, 1),
            Qt.matrix4x4(1, 0, 0, 0, 0, 1, 0, -55, 0, 0, 1, 0, 0, 0, 0, 1),
            Qt.matrix4x4(1, 0, 0, 0, 0, 1, 0, -84, 0, 0, 1, 0, 0, 0, 0, 1),
            Qt.matrix4x4(1, 0, 0, 0, 0, 1, 0, -103, 0, 0, 1, 0, 0, 0, 0, 1),
            Qt.matrix4x4(1, 0, 0, -17, 0, 1, 0, -52, 0, 0, 1, 0, 0, 0, 0, 1),
            Qt.matrix4x4(1, 0, 0, -20.1193, 0, 1, 0, -77.8122, 0, 0, 1, 0, 0, 0, 0, 1),
            Qt.matrix4x4(1, 0, 0, -22.1588, 0, 1, 0, -94.6894, 0, 0, 1, 0, 0, 0, 0, 1),
            Qt.matrix4x4(1, 0, 0, -31, 0, 1, 0, -46, 0, 0, 1, 0, 0, 0, 0, 1),
            Qt.matrix4x4(1, 0, 0, -36.198, 0, 1, 0, -65.3127, 0, 0, 1, 0, 0, 0, 0, 1),
            Qt.matrix4x4(1, 0, 0, -39.5768, 0, 1, 0, -77.866, 0, 0, 1, 0, 0, 0, 0, 1)
        ]
    }

    // Nodes:
    Node {
        id: root1
        objectName: "ROOT"
        Node {
            id: wrist
            objectName: "Wrist"
            Node {
                id: thumb1
                objectName: "Thumb1"
                position: Qt.vector3d(-24, 21, 0)
                Node {
                    id: thumb2
                    objectName: "Thumb2"
                    position: Qt.vector3d(-14.5945, 13.6748, 0)
                    Node {
                        id: thumb3
                        objectName: "Thumb3"
                        position: Qt.vector3d(-11.6756, 10.9399, 0)
                    }
                }
            }
            Node {
                id: index1
                objectName: "Index1"
                position: Qt.vector3d(-19, 53, 0)
                Node {
                    id: index2
                    objectName: "Index2"
                    position: Qt.vector3d(-3.24843, 24.7881, 0)
                    Node {
                        id: index3
                        objectName: "Index3"
                        position: Qt.vector3d(-2.20894, 16.8559, 0)
                    }
                }
            }
            Node {
                id: middle1
                objectName: "Middle1"
                position: Qt.vector3d(0, 55, 0)
                Node {
                    id: middle2
                    objectName: "Middle2"
                    position: Qt.vector3d(0, 29, 0)
                    Node {
                        id: middle3
                        objectName: "Middle3"
                        position: Qt.vector3d(0, 19, 0)
                    }
                }
            }
            Node {
                id: ring1
                objectName: "Ring1"
                position: Qt.vector3d(17, 52, 0)
                Node {
                    id: ring2
                    objectName: "Ring2"
                    position: Qt.vector3d(3.1193, 25.8122, 0)
                    Node {
                        id: ring3
                        objectName: "Ring3"
                        position: Qt.vector3d(2.03954, 16.8772, 0)
                    }
                }
            }
            Node {
                id: little1
                objectName: "Little1"
                position: Qt.vector3d(31, 46, 0)
                Node {
                    id: little2
                    objectName: "Little2"
                    position: Qt.vector3d(5.19804, 19.3127, 0)
                    Node {
                        id: little3
                        objectName: "Little3"
                        position: Qt.vector3d(3.37872, 12.5533, 0)
                    }
                }
            }
        }
        Model {
            id: handMesh
            objectName: "HandMesh"
            source: "meshes/meshes_0__mesh.mesh"
            skin: handSkin
            materials: [
                jade_material
            ]
        }
    }

    // Animations:
}
