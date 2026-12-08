import QtQuick
import QtQuick3D

Node {
    id: root
    objectName: "Root"

    // Resources
    property url textureData: "maps/left/base-color.jpg"
    property url textureData8: "maps/left/metallic-roughness.png"
    property url textureData10: "maps/left/normal.png"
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
        metalnessChannel: Material.B
        roughnessMap: _1_texture
        roughnessChannel: Material.G
        metalness: 0.4
        roughness: 1
        emissiveMap: _0_texture
        emissiveFactor: Qt.vector3d(0.28, 0.28, 0.28)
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
            Qt.matrix4x4(0.997557, 0, 0.0698588, 0, 0.0698588, 0, -0.997557, 0, 0, 1, 0, 0, 0, 0, 0, 1),
            Qt.matrix4x4(0.99523, 0, 0.0975525, -0.0210365, 0.0975525, 0, -0.99523, -0.0533596, 0, 1, 0, 0.00127789, 0, 0, 0, 1),
            Qt.matrix4x4(0.99523, 0, 0.0975523, -0.019945, 0.0975523, 0, -0.99523, -0.0897172, 0, 1, 0, -0.00159922, 0, 0, 0, 1),
            Qt.matrix4x4(0.99523, 0, 0.0975523, -0.0187452, 0.0975523, 0, -0.99523, -0.117721, 0, 1, 0, 0.00358811, 0, 0, 0, 1),
            Qt.matrix4x4(0.998021, 0, -0.0628773, 0.0159169, -0.0628773, 0, -0.998021, -0.0506162, 0, 1, 0, 0.00886692, 0, 0, 0, 1),
            Qt.matrix4x4(0.998021, 0, -0.0628771, 0.0197014, -0.0628771, 0, -0.998021, -0.0785888, 0, 1, 0, 0.0055659, 0, 0, 0, 1),
            Qt.matrix4x4(0.998021, 0, -0.0628776, 0.0214751, -0.0628776, 0, -0.998021, -0.0993471, 0, 1, 0, 0.00864265, 0, 0, 0, 1),
            Qt.matrix4x4(0.999946, 0, 0.0103583, -0.00925166, 0.0103583, 0, -0.999946, -0.0569953, 0, 1, 0, 0.000665439, 0, 0, 0, 1),
            Qt.matrix4x4(0.999946, 0, 0.0103583, -0.00545467, 0.0103583, 0, -0.999946, -0.0969393, 0, 1, 0, -0.000124106, 0, 0, 0, 1),
            Qt.matrix4x4(0.999946, 0, 0.0103583, -0.00057729, 0.0103583, 0, -0.999946, -0.122417, 0, 1, 0, 0.00425926, 0, 0, 0, 1),
            Qt.matrix4x4(0.999883, 0, 0.0152691, 0.00480067, 0.0152691, 0, -0.999883, -0.0525235, 0, 1, 0, 0.00523718, 0, 0, 0, 1),
            Qt.matrix4x4(0.999883, 0, 0.0152691, 0.0105778, 0.0152691, 0, -0.999883, -0.0884226, 0, 1, 0, 0.00175089, 0, 0, 0, 1),
            Qt.matrix4x4(0.999884, 0, 0.015269, 0.0150451, 0.015269, 0, -0.999884, -0.119113, 0, 1, 0, 0.00667093, 0, 0, 0, 1),
            Qt.matrix4x4(0.611162, 0, 0.791505, 0.000123254, 0.791505, 0, -0.611162, -0.0350656, 0, 1, 0, 0.00160269, 0, 0, 0, 1),
            Qt.matrix4x4(0.611162, 0, 0.791505, 0.00669267, 0.791505, 0, -0.611162, -0.0622862, 0, 1, 0, 0.00867117, 0, 0, 0, 1),
            Qt.matrix4x4(0.611162, 0, 0.791505, 0.0212489, 0.791505, 0, -0.611162, -0.090234, 0, 1, 0, 0.0208229, 0, 0, 0, 1)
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
                principledMaterial_material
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
                position: Qt.vector3d(0.0225112, 0.0527544, -0.00127789)
                rotation: Qt.quaternion(0.999903, 0, 0, -0.0138956)
                Node {
                    id: index2
                    objectName: "Index2"
                    position: Qt.vector3d(-0.00109159, 0.0363576, 0.00287711)
                    rotation: Qt.quaternion(1, 0, 0, 8.3819e-08)
                    scale: Qt.vector3d(1, 1, 1)
                    Node {
                        id: index3
                        objectName: "Index3"
                        position: Qt.vector3d(-0.00119978, 0.0280034, -0.00518733)
                        rotation: Qt.quaternion(1, 0, 0, 1.49012e-08)
                    }
                }
            }
            Node {
                id: little1
                objectName: "Little1"
                position: Qt.vector3d(-0.0224805, 0.0480622, -0.00886692)
                rotation: Qt.quaternion(0.997795, 0, 0, 0.0663685)
                scale: Qt.vector3d(1, 1, 1)
                Node {
                    id: little2
                    objectName: "Little2"
                    position: Qt.vector3d(-0.00378451, 0.0279726, 0.00330102)
                    rotation: Qt.quaternion(1, 0, 0, -1.02445e-07)
                    Node {
                        id: little3
                        objectName: "Little3"
                        position: Qt.vector3d(-0.00177377, 0.0207583, -0.00307675)
                        rotation: Qt.quaternion(1, 0, 0, 2.30968e-07)
                    }
                }
            }
            Node {
                id: middle1
                objectName: "Middle1"
                position: Qt.vector3d(0.00584278, 0.0574449, -0.000665439)
                rotation: Qt.quaternion(0.999557, 0, 0, 0.0297742)
                Node {
                    id: middle2
                    objectName: "Middle2"
                    position: Qt.vector3d(-0.00379698, 0.039944, 0.000789545)
                    rotation: Qt.quaternion(1, 0, 0, -5.58794e-09)
                    scale: Qt.vector3d(1, 1, 1)
                    Node {
                        id: middle3
                        objectName: "Middle3"
                        position: Qt.vector3d(-0.00487738, 0.0254773, -0.00438337)
                        rotation: Qt.quaternion(1, 0, 0, 4.65661e-10)
                        scale: Qt.vector3d(1, 1, 1)
                    }
                }
            }
            Node {
                id: ring1
                objectName: "Ring1"
                position: Qt.vector3d(-0.00766228, 0.0521829, -0.00523718)
                rotation: Qt.quaternion(0.999627, 0, 0, 0.0273196)
                scale: Qt.vector3d(1, 1, 1)
                Node {
                    id: ring2
                    objectName: "Ring2"
                    position: Qt.vector3d(-0.00577714, 0.0358991, 0.00348628)
                    rotation: Qt.quaternion(1, 0, 0, -7.91624e-09)
                    scale: Qt.vector3d(1, 1, 1)
                    Node {
                        id: ring3
                        objectName: "Ring3"
                        position: Qt.vector3d(-0.00446726, 0.0306902, -0.00492004)
                        rotation: Qt.quaternion(1, 0, 0, 3.81842e-08)
                    }
                }
            }
            Node {
                id: thumb1
                objectName: "Thumb1"
                position: Qt.vector3d(0.0261077, 0.0234094, -0.00160269)
                rotation: Qt.quaternion(0.912404, 0, 0, -0.40929)
                Node {
                    id: thumb2
                    objectName: "Thumb2"
                    position: Qt.vector3d(-0.00656942, 0.0272206, -0.00706849)
                    rotation: Qt.quaternion(1, 0, 0, -3.72529e-08)
                    Node {
                        id: thumb3
                        objectName: "Thumb3"
                        position: Qt.vector3d(-0.0145562, 0.0279477, -0.0121517)
                        rotation: Qt.quaternion(1, 0, 0, 8.19564e-08)
                    }
                }
            }
        }
    }

    // Animations:
}
