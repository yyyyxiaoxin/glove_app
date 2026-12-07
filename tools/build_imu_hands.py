"""Build the metric Blender hand template and export each hand as glTF."""

import math
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_hand_glb as hand_geometry


OUTPUT = Path(__file__).resolve().parents[1] / "importedcontent" / "imu_hands"
METERS_PER_MM = 0.001

# Open-hand template dimensions in millimeters. The right hand is viewed dorsally.
FINGERS = (
    ("Thumb", (-25, 27), (-0.79, 0.61), (19, 23, 21), 8.7),
    ("Index", (-20, 72), (-0.10, 0.995), (25, 22, 16), 7.8),
    ("Middle", (-2, 77), (0, 1), (25, 24, 17), 8.1),
    ("Ring", (16, 73), (0.09, 0.996), (24, 22, 16), 7.5),
    ("Little", (30, 64), (0.21, 0.978), (22, 20, 14), 6.4),
)

# Left-hand PCB12 coordinates relative to U4, in mm along the board axes.
# Each pair lists the near-hand sensor first.
LEFT_FINGER_IMUS = {
    "Index": ((9, (30.522, 52.261)), (8, (33.309, 80.694))),
    "Middle": ((7, (5.309, 59.739)), (6, (5.630, 90.727))),
    "Ring": ((5, (-16.221, 56.625)), (4, (-15.773, 85.962))),
    "Little": ((3, (-39.963, 45.703)), (2, (-41.367, 67.988))),
}
LEFT_PALM_IMU_Y = 28
PROXIMAL_SENSOR_FROM_MCP = 14
LEFT_THUMB_PCB_DELTA = Vector((-0.508, 22.733))
# Roda-Sales et al. (2022), Table 3, free-motion mean slopes with zero intercept.
DIP_FLEXION_RATIOS = {"Index": 0.52, "Middle": 0.75, "Ring": 0.52, "Little": 0.80}


def setup_geometry(side):
    """Generate the mesh and bone layout using the same finger dimensions."""
    for buffer in (hand_geometry.vertices, hand_geometry.normals, hand_geometry.joints,
                   hand_geometry.weights, hand_geometry.indices):
        buffer.clear()
    hand_geometry.nodes[:] = [{"name": "Wrist", "children": []}]
    hand_geometry.origins[:] = [(0, 0, 0)]

    fingers = []
    mounts = {}
    for name, origin, direction, lengths, radius in FINGERS:
        if side == "Left" and name in LEFT_FINGER_IMUS:
            (near_id, near), (far_id, far) = LEFT_FINGER_IMUS[name]
            axis = (Vector(far) - Vector(near)).normalized()
            root = Vector((near[0], near[1] + LEFT_PALM_IMU_Y)) - axis * PROXIMAL_SENSOR_FROM_MCP
            # Geometry is generated in right-hand coordinates, then mirrored for the left.
            origin = (-root.x, root.y)
            direction = (-axis.x, axis.y)
            for number, bone_segment, (x, y) in ((near_id, 1, near), (far_id, 2, far)):
                mounts[number] = (f"{name}{bone_segment}", (x, y + LEFT_PALM_IMU_Y, 10))
        elif side == "Left" and name == "Thumb":
            axis = Vector((-direction[0], direction[1])).normalized()
            lateral = Vector((axis.y, -axis.x))
            # Place IMU1 halfway along the proximal phalanx.
            near = Vector((-origin[0], origin[1])) + axis * (lengths[0] + lengths[1] / 2)
            far = near + lateral * LEFT_THUMB_PCB_DELTA.x + axis * LEFT_THUMB_PCB_DELTA.y
            mounts[1] = ("Thumb2", (*near, 10))
            mounts[0] = ("Thumb3", (*far, 10))
        fingers.append((name, origin, direction, lengths, radius))

    if side == "Left":
        mounts[10] = ("Wrist", (0, LEFT_PALM_IMU_Y, 14))
    hand_geometry.surface(28, 32, palm)
    for finger in fingers:
        hand_geometry.add_finger(*finger)
    return fingers, mounts


def palm(t, angle):
    theta = math.pi * t
    width = math.sin(theta) ** 0.55 * (30 + 14 * t)
    depth = math.sin(theta) ** 0.7 * 13
    y = 38 - 49 * math.cos(theta)
    radial_x, radial_z = math.cos(angle), -math.sin(angle)
    return (width * radial_x, y, depth * radial_z), (0, 0, 1), [(0, 1)]


def point_mm(point, side_sign):
    x, y, z = point
    return Vector((side_sign * x, y, z)) * METERS_PER_MM


def build_hand(side, side_sign, display_x):
    fingers, mounts = setup_geometry(side)
    collection = bpy.data.collections.new(side + " Hand")
    bpy.context.scene.collection.children.link(collection)
    armature = bpy.data.armatures.new(side + " Hand Skeleton")
    rig = bpy.data.objects.new(side + " Hand Rig", armature)
    collection.objects.link(rig)
    rig.show_in_front = True
    armature.display_type = "OCTAHEDRAL"
    rig.location.x = display_x
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig

    bpy.ops.object.mode_set(mode="EDIT")
    root = armature.edit_bones.new("Wrist")
    root.head = (0, 0, 0)
    root.tail = point_mm((-2, 77, 0), side_sign)
    for name, (x, y), (dx, dy), lengths, _ in fingers:
        direction = Vector((dx, dy, 0)).normalized()
        origin = Vector((x, y, 0))
        parent = root
        for segment, length in enumerate(lengths, 1):
            end = origin + direction * length
            bone = armature.edit_bones.new(f"{name}{segment}")
            bone.head = point_mm(origin, side_sign)
            bone.tail = point_mm(end, side_sign)
            bone.parent = parent
            bone.use_connect = segment > 1
            bone.align_roll(Vector((0, 0, 1)))
            origin = end
            parent = bone
    if side == "Left":
        middle = armature.edit_bones["Middle1"].head
        root.tail = middle.copy()
    bpy.ops.object.mode_set(mode="OBJECT")

    palm_bones = armature.collections.new("9-axis IMU - palm")
    finger_bones = armature.collections.new("6-axis IMUs - fingers")
    auxiliary_bones = armature.collections.new("Auxiliary bones")
    measured_bones = {bone_name for bone_name, _ in mounts.values()}
    for bone in armature.bones:
        pose_bone = rig.pose.bones[bone.name]
        if bone.name == "Wrist":
            palm_bones.assign(bone)
            bone.color.palette = "THEME04"
            pose_bone["imu_axes"] = 9
        elif (bone.name in measured_bones if mounts else
              bone.name not in {"Thumb1", "Index3", "Middle3", "Ring3", "Little3"}):
            finger_bones.assign(bone)
            bone.color.palette = "THEME03"
            pose_bone["imu_axes"] = 6
        else:
            auxiliary_bones.assign(bone)
            bone.color.palette = "THEME13"
        pose_bone.rotation_mode = "QUATERNION"
    rig["hand_side"] = side

    mesh = bpy.data.meshes.new(side + " Hand Surface")
    vertices = [point_mm(point, side_sign) for point in hand_geometry.vertices]
    triangles = [tuple(hand_geometry.indices[i:i + 3])
                 for i in range(0, len(hand_geometry.indices), 3)]
    if side_sign < 0:
        triangles = [triangle[::-1] for triangle in triangles]
    triangles = [face for face in triangles
                 if (vertices[face[1]] - vertices[face[0]]).cross(
                     vertices[face[2]] - vertices[face[0]]).length_squared > 1e-24]
    mesh.from_pydata(vertices, [], triangles)
    mesh.update()
    surface = bpy.data.objects.new(side + " Hand Mesh", mesh)
    collection.objects.link(surface)
    surface.parent = rig
    surface.data.materials.append(bpy.data.materials["Hand Jade"])
    for polygon in mesh.polygons:
        polygon.use_smooth = True

    groups = [surface.vertex_groups.new(name=node["name"]) for node in hand_geometry.nodes]
    for index, (joints, weights) in enumerate(zip(hand_geometry.joints, hand_geometry.weights)):
        for joint, weight in zip(joints, weights):
            if weight > 0:
                groups[joint].add([index], weight, "REPLACE")

    bpy.ops.object.select_all(action="DESELECT")
    surface.select_set(True)
    bpy.context.view_layer.objects.active = surface
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=0.000001)
    bpy.ops.object.mode_set(mode="OBJECT")
    modifier = surface.modifiers.new("Hand Skin", "ARMATURE")
    modifier.object = rig
    if mounts:
        add_imu_mounts(collection, rig, mounts)
        add_distal_flexion_drivers(rig)
    return rig, surface


def add_imu_mounts(hand_collection, rig, mounts):
    collection = bpy.data.collections.new("Left IMU Mounts")
    hand_collection.children.link(collection)
    bpy.context.view_layer.update()
    for number, (bone_name, position_mm) in sorted(mounts.items()):
        rig.pose.bones[bone_name]["imu_id"] = number
        marker = bpy.data.objects.new(f"IMU{number}", None)
        collection.objects.link(marker)
        marker.empty_display_type = "CIRCLE"
        marker.empty_display_size = 0.003
        marker.show_name = True
        marker.show_in_front = True
        marker.parent = rig
        marker.parent_type = "BONE"
        marker.parent_bone = bone_name
        marker["imu_id"] = number
        bpy.context.view_layer.update()
        marker.matrix_world = rig.matrix_world @ Matrix.Translation(point_mm(position_mm, 1))


def add_distal_flexion_drivers(rig):
    for finger, ratio in DIP_FLEXION_RATIOS.items():
        distal = rig.pose.bones[f"{finger}3"]
        distal.rotation_mode = "XYZ"
        distal["dip_pip_ratio"] = ratio
        distal["dip_source_bone"] = f"{finger}2"
        distal.id_properties_ui("dip_pip_ratio").update(min=0.0, max=1.5)

        driver = distal.driver_add("rotation_euler", 0).driver
        pip = driver.variables.new()
        pip.name = "pip_x"
        pip.type = "TRANSFORMS"
        target = pip.targets[0]
        target.id = rig
        target.bone_target = f"{finger}2"
        target.transform_type = "ROT_X"
        target.transform_space = "LOCAL_SPACE"
        target.rotation_mode = "SWING_TWIST_X"
        gain = driver.variables.new()
        gain.name = "ratio"
        gain.targets[0].id = rig
        gain.targets[0].data_path = f'{distal.path_from_id()}["dip_pip_ratio"]'
        # Negative local X bends the finger toward the palm.
        driver.expression = "min(0, pip_x) * ratio"


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    OUTPUT.mkdir(parents=True, exist_ok=True)
    units = bpy.context.scene.unit_settings
    units.system = "METRIC"
    units.scale_length = 1.0
    units.length_unit = "CENTIMETERS"

    material = bpy.data.materials.new("Hand Jade")
    material.diffuse_color = (0.11, 0.64, 0.52, 1)
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = material.diffuse_color
    shader.inputs["Roughness"].default_value = 0.42

    hands = [build_hand("Left", -1, -0.078), build_hand("Right", 1, 0.078)]
    for rig, surface in hands:
        bpy.ops.object.select_all(action="DESELECT")
        rig.select_set(True)
        surface.select_set(True)
        bpy.context.view_layer.objects.active = rig
        display_position = rig.location.copy()
        rig.location.x = 0
        bpy.context.view_layer.update()
        bpy.ops.export_scene.gltf(
            filepath=str(OUTPUT / f"{rig['hand_side']}Hand.glb"), export_format="GLB",
            use_selection=True, export_animations=False, export_extras=True,
        )
        rig.location = display_position

    bpy.ops.object.select_all(action="DESELECT")
    for rig, _ in hands:
        rig.select_set(True)
    bpy.context.view_layer.objects.active = hands[0][0]
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                space = area.spaces.active
                space.clip_start = 0.001
                space.region_3d.view_rotation = Quaternion()
                space.region_3d.view_perspective = "ORTHO"
                space.region_3d.view_location = (0, 0.065, 0)
                space.region_3d.view_distance = 0.37
                space.shading.color_type = "MATERIAL"
                space.overlay.show_floor = False
                space.overlay.show_axis_x = False
                space.overlay.show_axis_y = False
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(OUTPUT / "IMUHands.blend"))


if __name__ == "__main__":
    main()
