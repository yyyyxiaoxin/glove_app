import argparse
import copy
import json
import struct
from collections import Counter
from pathlib import Path

import cv2
import numpy as np

from make_fingerless_gloves import append_view, png, read_glb, view


FINGERS = dict(A="Thumb", B="Index", C="Middle", D="Ring", E="Little")
TIP_LENGTH = dict(Thumb=.017, Index=.015, Middle=.021, Ring=.014, Little=.010)


def reference_frame(points, origin):
    points = (np.asarray(points) - origin) * .225
    return points[..., [0, 2, 1]] * [1, 1, -1]


def fit_surface(reference, bind):
    origin = np.array(reference["bones"]["Hand"][0])
    points = reference_frame(reference["verts"], origin)
    faces = np.array(reference["triangles"])
    source_controls = [np.zeros(3)]
    target_controls = [np.array([0, 0, .037])]
    # Fit the reference around the measured joint centers in the existing rig.
    for letter, digit in FINGERS.items():
        offset = 0 if letter == "A" else 1
        heads = [reference_frame(reference["bones"][f"Finger{letter}.{k+offset}"][0], origin)
                 for k in range(1, 4)]
        tip = reference_frame(reference["bones"][f"Finger{letter}.{3+offset}"][1], origin)
        goals = np.array([bind[f"{digit}{k}"] for k in range(1, 4)])
        along = goals[2] - goals[1]
        along /= np.linalg.norm(along)
        tip_length = TIP_LENGTH[digit]
        target_tip = goals[2] + along * tip_length
        goals[:, 1] = [-.003, -.006, -.009] if letter == "A" else [.001, .002, .000]
        target_tip[1] = -.015 if letter == "A" else -.002
        if letter == "A":
            target_tip[2] -= .0030
        source_controls.extend([*heads, tip])
        target_controls.extend([*goals, target_tip])
    # Linear radial basis spline keeps the webbing connected between joint landmarks.
    anchors = np.array(source_controls)
    targets = np.array(target_controls)
    polynomial = np.column_stack((np.ones(len(anchors)), anchors))
    distances = np.linalg.norm(anchors[:, None] - anchors, axis=2)
    system = np.block([[distances, polynomial], [polynomial.T, np.zeros((4, 4))]])
    coefficients = np.linalg.solve(system, np.vstack((targets-anchors, np.zeros((4, 3)))))
    basis = np.column_stack((np.linalg.norm(points[:,None]-anchors,axis=2), np.ones(len(points)), points))
    return points + basis@coefficients, points, faces


def sculpt_surface(points, faces, bind, joints, weights, names):
    result = points.copy()
    # Work across each finger's axis, fading into the webbing at the base.
    for digit, width in (("Index", .95), ("Middle", 1.10), ("Ring", .96), ("Little", .79), ("Thumb", .88)):
        a, b, c = (bind[f"{digit}{i}"] for i in (1, 2, 3))
        axis = c-a
        axis /= np.linalg.norm(axis)
        across = np.array([-axis[2], 0, axis[0]])
        dist = (points-a)@axis
        offset = (points-a)@across
        pip, dip = (b-a)@axis, (c-a)@axis
        ids = [names.index(f"{digit}{i}") for i in (1, 2, 3)]
        membership = (weights*np.isin(joints,ids)).sum(axis=1)
        fade = np.clip((dist-.002)/.012,0,1)
        fade = fade**2*(3-2*fade)*membership
        bumps = .075*np.exp(-((dist-pip)/.0045)**2) + .035*np.exp(-((dist-dip)/.004)**2)
        if digit == "Thumb":
            bumps += .13*np.exp(-((dist-.012)/.010)**2)
        result += ((width-1+bumps)*fade*offset)[:,None]*across
        result[:,1] += (width-1+bumps)*fade*(points[:,1] + (.006 if digit=="Thumb" else 0))*.56

    # Model the two palmar pads and the hollow between them as surface geometry.
    depth_normal = normals_for(points,faces)[:,1]
    thumb_side = np.sign(bind["Thumb1"][0])
    x = points[:,0]*thumb_side
    y = -points[:,2]
    palm = np.clip((-depth_normal+.10)/.85,0,1)
    palm = palm*palm*(3-2*palm)
    thenar = np.exp(-((x-(.019+.31*(y-.028)))/.016)**2-((y-.031)/.025)**2)
    hypothenar = np.exp(-((x-(-.022-.22*(y-.027)))/.014)**2-((y-.027)/.028)**2)
    hollow = np.exp(-((x-.001)/.017)**2-((y-.045)/.022)**2)
    result[:,1] += palm*(-.0059*thenar-.0048*hypothenar+.0043*hollow)
    # A slight palm-to-wrist taper and narrower wrist-to-forearm transition.
    wrist_taper = np.exp(-((y-.004)/.020)**2)
    result[:,0] *= 1-.11*wrist_taper
    result[:,1] *= 1-.045*wrist_taper
    fold = np.exp(-((y-.005-.12*x)/.0027)**2)*(1-(np.clip(x/.028,-1,1))**2)
    result[:,1] += .0010*fold*palm

    # Keep the back low between the metacarpals and lift each knuckle locally.
    dorsal = np.clip((depth_normal-.2)/.65,0,1)
    for digit in ("Index","Middle","Ring","Little"):
        root = bind[digit+"1"]
        dx = points[:,0]-root[0]
        dy = y+root[2]
        knuckle = np.exp(-(dx/.0085)**2-((dy+.004)/.011)**2)
        ridge = np.exp(-((dx-.23*dy)/.0052)**2-((dy+.023)/.027)**2)
        result[:,1] += dorsal*(.0015*knuckle+.00062*ridge)
    return result


def skin_weights(reference, joint_lookup):
    result_joints = np.zeros((len(reference["weights"]), 4), dtype="<u2")
    result_weights = np.zeros_like(result_joints, dtype="<f4")
    for vertex, groups in enumerate(reference["weights"]):
        combined = {}
        for bone, value in groups.items():
            joint = "Wrist"
            if bone.startswith("Finger"):
                letter, level = bone[6:].split(".")
                segment = int(level) - (letter != "A")
                if segment > 0:
                    joint = FINGERS[letter] + str(segment)
            index = joint_lookup[joint]
            combined[index] = combined.get(index, 0) + value
        items = sorted(combined.items(), key=lambda p: -p[1])[:4] or [(joint_lookup["Wrist"], 1.)]
        total = sum(value for _, value in items)
        for slot, (joint, value) in enumerate(items):
            result_joints[vertex,slot] = joint
            result_weights[vertex,slot] = value / total
    return result_joints, result_weights


def normals_for(points, faces):
    values = np.zeros_like(points)
    face_normals = np.cross(points[faces[:,1]]-points[faces[:,0]], points[faces[:,2]]-points[faces[:,0]])
    for corner in range(3):
        np.add.at(values, faces[:,corner], face_normals)
    return values / np.maximum(1e-12,np.linalg.norm(values,axis=1,keepdims=True))


def bake_coordinates(points, faces, uvs, size):
    values = np.zeros((size,size,6), dtype=np.float32)
    mask = np.zeros((size,size), dtype=np.uint8)
    fields = np.column_stack((points,normals_for(points,faces)))
    for ids, uv in zip(faces,uvs*size-.5):
        lo = np.maximum(0,np.ceil(uv.min(0)).astype(int))
        hi = np.minimum(size-1,np.floor(uv.max(0)).astype(int))
        if np.any(lo>hi):
            continue
        x,y = np.meshgrid(np.arange(lo[0],hi[0]+1), np.arange(lo[1],hi[1]+1))
        (ax,ay),(bx,by) = uv[1:] - uv[0]
        det = ax*by-ay*bx
        if abs(det)<1e-10:
            continue
        xoff,yoff = x-uv[0,0],y-uv[0,1]
        b = (by*xoff-bx*yoff)/det
        c = (ax*yoff-ay*xoff)/det
        inside = (b>=-1e-5)&(c>=-1e-5)&(b+c<=1.00001)
        b,c = b[inside,None],c[inside,None]
        values[y[inside],x[inside]] = fields[ids[0]]*(1-b-c)+fields[ids[1]]*b+fields[ids[2]]*c
        mask[y[inside],x[inside]] = 1
    _, labels = cv2.distanceTransformWithLabels(1-mask,cv2.DIST_L2,5,labelType=cv2.DIST_LABEL_PIXEL)
    return values[mask.astype(bool)][labels-1]


def make_skin(reference, points, faces, uv):
    size = 1536
    fields = bake_coordinates(points,faces,uv,size)
    xyz, normals = fields[:,:,:3],fields[:,:,3:]
    x = xyz[:,:,0] * np.sign(reference["bones"]["FingerA.3"][0][0] - reference["bones"]["Hand"][0][0])
    y = -xyz[:,:,2]
    palm = np.clip(.5-normals[:,:,1],0,1)
    rng = np.random.default_rng(840)
    pores = rng.normal(0,1,(size,size))
    mottling = cv2.resize(rng.normal(0,1,(100,100)), (size,size), interpolation=cv2.INTER_CUBIC)
    fine = cv2.resize(rng.normal(0,1,(430,430)), (size,size), interpolation=cv2.INTER_LINEAR)
    color = np.array([176,120,92],dtype=float) + palm[:,:,None]*[13,15,17]
    tint = 1.8*mottling + 1.2*fine + 1.15*pores
    height = .22*fine+.085*pores
    rough = np.full_like(palm,.56)
    origin = reference["bones"]["Hand"][0]
    for name, digit in FINGERS.items():
        offset = 0 if name=="A" else 1
        joints = np.array([reference_frame(reference["bones"][f"Finger{name}.{i+offset}"][0], origin)
                           for i in (1,2,3)])
        tip = reference_frame(reference["bones"][f"Finger{name}.{3+offset}"][1], origin)
        axis = tip-joints[2]
        axis[1] = 0
        axis /= np.linalg.norm(axis)
        across = np.array([-axis[2],0,axis[0]])
        width = {"Thumb": .0056, "Index": .0049, "Middle": .0051, "Ring": .0047, "Little": .0038}[digit]
        delta = xyz-joints[2]
        lon = delta@axis
        lateral = delta@across
        terminal = f"Finger{name}.{3+offset}"
        digit_mask = [weights.get(terminal,0)>.75 for weights in reference["weights"]]
        digit_points = points[np.flatnonzero(digit_mask)] - joints[2]
        tip_length = np.quantile(digit_points@axis,.98)
        upper = digit_points[:,1] > np.quantile(digit_points[:,1],.65)
        distal = digit_points@axis > tip_length*.62
        lateral -= np.median(digit_points[upper & distal]@across)
        nail_length = tip_length*.61
        center = tip_length - nail_length*.55
        nail_shape = (abs((lon-center)/(nail_length*.59))**3.1 + abs(lateral/width)**2.8)
        dorsal = np.clip((normals[:,:,1]-.28)*3.2,0,1)
        nail = np.clip((1-nail_shape)*9,0,1)*dorsal
        rim = np.exp(-((nail_shape-1.09)/.18)**2)*dorsal
        free_edge = np.clip((lon-(tip_length-.0018))/.002,0,1)
        color = color*(1-nail[:,:,None]) + (np.array([184,126,120])+free_edge[:,:,None]*[29,30,30])*nail[:,:,None]
        tint -= rim*6
        height += nail*1.7
        rough -= nail*.22
        tip_blush = np.exp(-((lon-tip_length*.55)/.011)**2-(lateral/(width*1.7))**4)
        color += tip_blush[:,:,None]*[3,-3,-3]*(1-nail[:,:,None])
        for joint in joints[1:]:
            delta = xyz-joint
            axial = delta@axis
            lateral = delta@across
            curve = axial + .0012*(lateral/width)**2
            envelope = np.exp(-(lateral/(width*1.12))**4)
            crease = (np.exp(-(curve/.00058)**2)+.45*np.exp(-((curve-.00175)/.00048)**2))*envelope
            tint -= crease*(5+8*palm)
            height -= crease*.85
    center_x = np.abs(x-.008)
    for start, slope, reach in ((.068,-.37,.029),(.084,.34,.031),(.060,.70,.021)):
        crease = np.exp(-((y-start-slope*x-8*x*x)/.0008)**2)
        crease *= np.exp(-(center_x/reach)**4)*palm
        tint -= 8*crease
        height -= .85*crease
    for center, strength in ((.020,1.),(.014,.64)):
        crease = np.exp(-((y-center+.12*x-6*x*x)/.0008)**2)*np.exp(-(x/.023)**4)*palm
        tint -= 8*crease*strength
        height -= crease*strength
    color += tint[:,:,None]
    dy,dx = np.gradient(height)
    normal = np.stack((-dx*.5,dy*.5,np.ones_like(height)),axis=-1)
    normal /= np.linalg.norm(normal,axis=2,keepdims=True)
    metal_rough = np.stack((np.ones_like(rough),rough,np.zeros_like(rough)),axis=-1)
    normal = (normal*.5+.5)*255
    # The small UV island in the top-left is reserved for the wrist end cap.
    cap_region = np.s_[:int(size*.075),:int(size*.085)]
    color[cap_region] = [184,129,104]
    normal[cap_region] = [128,128,255]
    return [png(color),png(normal),png(metal_rough*255)]


def close_wrist(points, reference_points, faces):
    directed = np.concatenate((faces[:,[0,1]], faces[:,[1,2]], faces[:,[2,0]]))
    counts = Counter(tuple(sorted(edge)) for edge in directed)
    rim = np.array([edge for edge in directed if counts[tuple(sorted(edge))] == 1])
    assert len(rim) and len(np.unique(rim)) == len(rim)
    rim_points = points[np.unique(rim)]
    assert np.ptp(reference_points[np.unique(rim),2]) < .001
    center = rim_points.mean(axis=0)
    cap = np.column_stack((rim[:,::-1],np.full(len(rim),len(points))))
    cap_uv = (np.vstack((points,center))[cap][:,:,[0,1]]-center[[0,1]])*.9 + [.045,.042]
    return cap,cap_uv,center


def write_asset(reference, source, destination):
    doc,binary = read_glb(source)
    old_nodes = copy.deepcopy(doc["nodes"])
    old_skin = copy.deepcopy(doc["skins"])
    bind_accessor = old_skin[0]["inverseBindMatrices"]
    old_bind = bytes(view(doc,binary,bind_accessor))
    bind = np.linalg.inv(np.frombuffer(old_bind,"<f4").reshape(-1,4,4).transpose(0,2,1))
    names = [doc["nodes"][i]["name"] for i in old_skin[0]["joints"]]
    primitive = doc["meshes"][0]["primitives"][0]
    bind_centers = dict(zip(names,bind[:,:3,3]))
    positions, points, faces = fit_surface(reference,bind_centers)
    uv = np.array(reference["uv"],dtype=np.float32)
    uv[:,:,1] = 1-uv[:,:,1]
    joints, weights = skin_weights(reference,{name:i for i,name in enumerate(names)})
    positions = sculpt_surface(positions,faces,bind_centers,joints,weights,names)
    maps = make_skin(reference,points,faces,uv)
    skin_normals = normals_for(positions,faces)
    cap, cap_uv, center = close_wrist(positions,points,faces)
    cap_start = len(faces)
    positions = np.vstack((positions,center))
    faces = np.vstack((faces,cap))
    uv = np.concatenate((uv,cap_uv))
    joints = np.vstack((joints,np.full(4,names.index("Wrist"))))
    weights = np.vstack((weights,[1,0,0,0]))
    # Duplicate only UV seam vertices. Every duplicate receives the same skin weights.
    indices, inverse = np.unique(np.column_stack((faces.flatten(), uv.reshape(-1,2))),axis=0,return_inverse=True)
    vertices = indices[:,0].astype(int)
    cap_normals = normals_for(positions,cap)
    cap_vertex_ids = np.unique(inverse.reshape(-1,3)[cap_start:])
    normals = np.vstack((skin_normals,[0,0,1]))[vertices]
    normals[cap_vertex_ids] = cap_normals[vertices[cap_vertex_ids]]
    print(destination.name, len(positions), "surface vertices,",len(faces),"triangles",flush=True)
    assert np.isfinite(positions).all() and np.allclose(weights.sum(axis=1),1)
    assert len(indices)<65536
    binary = bytearray()
    doc["bufferViews"] = []
    doc["accessors"] = []

    def accessor(values, dtype, component, kind, target, bounds=False):
        arr = np.ascontiguousarray(values,dtype=dtype)
        buffer_view = append_view(doc,binary,arr.tobytes(),target)
        entry = dict(bufferView=buffer_view,componentType=component,count=len(arr),type=kind)
        if bounds:
            entry.update(min=arr.min(0).tolist(),max=arr.max(0).tolist())
        doc["accessors"].append(entry)
        return len(doc["accessors"])-1

    doc["skins"][0]["inverseBindMatrices"] = accessor(np.frombuffer(old_bind,"<f4").reshape(-1,16),"<f4",5126,"MAT4",None)
    primitive["attributes"] = {
        "POSITION":accessor(positions[vertices],"<f4",5126,"VEC3",34962,True),
        "NORMAL":accessor(normals,"<f4",5126,"VEC3",34962),
        "JOINTS_0":accessor(joints[vertices],"<u2",5123,"VEC4",34962),
        "WEIGHTS_0":accessor(weights[vertices],"<f4",5126,"VEC4",34962),
        "TEXCOORD_0":accessor(indices[:,1:],"<f4",5126,"VEC2",34962),
    }
    primitive["indices"] = accessor(inverse,"<u2",5123,"SCALAR",34963)
    doc["images"] = [dict(bufferView=append_view(doc,binary,data),mimeType="image/png",name=name)
                     for name,data in zip(("Skin and nail color","Skin microdetail","Skin and nail roughness"),maps)]
    doc["textures"] = [dict(source=i) for i in range(3)]
    doc["materials"] = [dict(name="Skin and nails",normalTexture=dict(index=1,scale=.58),
                             pbrMetallicRoughness=dict(baseColorTexture=dict(index=0),
                                                       metallicRoughnessTexture=dict(index=2)))]
    doc["buffers"][0]["byteLength"] = len(binary)
    encoded = json.dumps(doc,separators=(",",":")).encode()
    encoded += b" "*(-len(encoded)%4)
    binary += b"\0"*(-len(binary)%4)
    destination.write_bytes(struct.pack("<4sIII4s",b"glTF",2,28+len(encoded)+len(binary),len(encoded),b"JSON")
                            +encoded+struct.pack("<I4s",len(binary),b"BIN\0")+binary)
    verified, output_binary = read_glb(destination)
    assert verified["nodes"] == old_nodes
    skin = verified["skins"][0]
    assert dict(skin,inverseBindMatrices=bind_accessor) == old_skin[0]
    assert bytes(view(verified,output_binary,skin["inverseBindMatrices"])) == old_bind


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("reference", type=Path)
    parser.add_argument("--output", type=Path, default=Path("build/realistic-hands"))
    args = parser.parse_args()
    reference = json.loads(args.reference.read_text(encoding="utf-8"))
    args.output.mkdir(parents=True,exist_ok=True)
    for side in ("Left","Right"):
        write_asset(reference[side[0]],Path("importedcontent/imu_hands")/f"{side}Hand.glb",
                    args.output/f"{side}SkinHand.glb")


if __name__ == "__main__":
    main()

