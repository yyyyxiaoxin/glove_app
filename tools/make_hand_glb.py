"""Generate the demo hand, including the joint hierarchy and vertex weights."""

import json
import math
from pathlib import Path
import struct


FINGERS = (
    ("Thumb", (-24, 21), (-0.73, 0.684), (20, 16, 15), 8.4),
    ("Index", (-19, 53), (-0.13, 0.992), (25, 17, 14), 7.0),
    ("Middle", (0, 55), (0, 1), (29, 19, 16), 7.5),
    ("Ring", (17, 52), (0.12, 0.993), (26, 17, 14), 6.9),
    ("Little", (31, 46), (0.26, 0.966), (20, 13, 12), 5.9),
)

vertices, normals, joints, weights, indices = [], [], [], [], []
nodes = [{"name": "Wrist", "children": []}]
origins = [(0, 0, 0)]


def vertex(position, normal, influences):
    vertices.append(position)
    normals.append(normal)
    joints.append(tuple(bone for bone, _ in influences) + (0,) * (4 - len(influences)))
    weights.append(tuple(weight for _, weight in influences) + (0,) * (4 - len(influences)))


def surface(rows, sides, sample):
    start = len(vertices)
    for row in range(rows + 1):
        for side in range(sides):
            vertex(*sample(row / rows, side * math.tau / sides))
    for row in range(rows):
        for side in range(sides):
            first = start + row * sides + side
            next_side = start + row * sides + (side + 1) % sides
            indices.extend((first, next_side, first + sides,
                            next_side, next_side + sides, first + sides))


def normalized(v):
    length = math.sqrt(sum(c * c for c in v))
    return tuple(c / length for c in v)


def palm(t, angle):
    y = 25 - 34 * math.cos(math.pi * t)
    width = math.sin(math.pi * t) * (29 + 11 * t)
    depth = math.sin(math.pi * t) * 13
    px, pz = math.cos(angle), -math.sin(angle)
    normal = normalized((px * math.sin(math.pi * t) / 35, -math.cos(math.pi * t) / 34,
                         pz * math.sin(math.pi * t) / 13))
    return (width * px, y, depth * pz), normal, [(0, 1)]


def add_finger(name, start, direction, lengths, radius):
    dx, dy, _ = normalized((*direction, 0))
    first = len(nodes)
    offsets = (0, lengths[0], lengths[0] + lengths[1])
    for part, distance in enumerate(offsets):
        bone = first + part
        parent = bone - 1 if part else 0
        origin = (start[0] + dx * distance, start[1] + dy * distance, 0)
        local = [coord - parent_coord for coord, parent_coord in zip(origin, origins[parent])]
        nodes.append({"name": f"{name}{part + 1}", "translation": local, "children": []})
        origins.append(origin)
        nodes[parent]["children"].append(bone)

    total = sum(lengths)
    inset = radius * 0.9

    def sample(t, angle):
        distance = -inset + (total + inset) * t
        cap = min(1, max(0, (distance - (total - radius)) / radius))
        taper = 1 - 0.24 * max(0, distance) / total
        ring_radius = radius * taper * math.sqrt(max(0, 1 - cap * cap))
        radial = (dy * math.cos(angle), -dx * math.cos(angle), -math.sin(angle))
        normal = normalized((radial[0] * (1 - cap) + dx * cap,
                             radial[1] * (1 - cap) + dy * cap, radial[2] * (1 - cap)))
        position = (start[0] + dx * distance + radial[0] * ring_radius,
                    start[1] + dy * distance + radial[1] * ring_radius,
                    radial[2] * ring_radius * 0.86)
        influence = [(first + 2, 1)]
        for part, hinge in enumerate(offsets):
            blend = min(1, max(0, (distance - hinge + inset) / (2 * inset)))
            if blend < 1:
                previous = first + part - 1 if part else 0
                influence = [(previous, 1 - blend), (first + part, blend)]
                break
        return position, normal, influence

    surface(36, 16, sample)


def write_model(destination):
    surface(28, 32, palm)
    for finger in FINGERS:
        add_finger(*finger)

    blob = bytearray()
    views, accessors = [], []

    def accessor(values, fmt, component, kind, target=None, bounds=False):
        blob.extend(b"\0" * (-len(blob) % 4))
        offset = len(blob)
        for value in values:
            blob.extend(struct.pack("<" + fmt, *value))
        view = {"buffer": 0, "byteOffset": offset, "byteLength": len(blob) - offset}
        if target is not None:
            view["target"] = target
        views.append(view)
        result = {"bufferView": len(views) - 1, "componentType": component,
                  "count": len(values), "type": kind}
        if bounds:
            result["min"] = [min(axis) for axis in zip(*values)]
            result["max"] = [max(axis) for axis in zip(*values)]
        accessors.append(result)
        return len(accessors) - 1

    attributes = {
        "POSITION": accessor(vertices, "3f", 5126, "VEC3", 34962, bounds=True),
        "NORMAL": accessor(normals, "3f", 5126, "VEC3", 34962),
        "JOINTS_0": accessor(joints, "4B", 5121, "VEC4", 34962),
        "WEIGHTS_0": accessor(weights, "4f", 5126, "VEC4", 34962),
    }
    triangles = accessor([(value,) for value in indices], "H", 5123, "SCALAR", 34963)
    inverse_bind = [(1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -x, -y, -z, 1)
                    for x, y, z in origins]
    bind_accessor = accessor(inverse_bind, "16f", 5126, "MAT4")
    for node in nodes:
        if not node["children"]:
            del node["children"]
    hand_mesh = len(nodes)
    document = {
        "asset": {"version": "2.0", "generator": "make_hand_glb.py"},
        "scene": 0,
        "scenes": [{"nodes": [0, hand_mesh]}],
        "nodes": nodes + [{"name": "HandMesh", "mesh": 0, "skin": 0}],
        "skins": [{"joints": list(range(hand_mesh)), "skeleton": 0,
                   "inverseBindMatrices": bind_accessor}],
        "meshes": [{"primitives": [{"attributes": attributes, "indices": triangles, "material": 0}]}],
        "materials": [{"name": "Jade", "pbrMetallicRoughness": {
            "baseColorFactor": [0.11, 0.64, 0.52, 1], "metallicFactor": 0.14,
            "roughnessFactor": 0.36}}],
        "accessors": accessors,
        "bufferViews": views,
        "buffers": [{"byteLength": len(blob)}],
    }
    description = json.dumps(document, separators=(",", ":")).encode()
    description += b" " * (-len(description) % 4)
    blob.extend(b"\0" * (-len(blob) % 4))
    destination.write_bytes(
        struct.pack("<III", 0x46546C67, 2, 28 + len(description) + len(blob))
        + struct.pack("<II", len(description), 0x4E4F534A) + description
        + struct.pack("<II", len(blob), 0x004E4942) + blob)


if __name__ == "__main__":
    write_model(Path(__file__).resolve().parents[1] / "importedcontent" / "DemoHand.glb")
