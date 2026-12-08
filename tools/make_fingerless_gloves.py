import argparse
import copy
import io
import json
import struct
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageOps


TILE = 512
CUT = (0.0, 0.77, 0.67, 0.67, 0.65, 0.69)


def read_glb(path):
    data = path.read_bytes()
    magic, version, size, json_size, kind = struct.unpack_from("<4sIII4s", data)
    assert (magic, version, size, kind) == (b"glTF", 2, len(data), b"JSON")
    bin_size, kind = struct.unpack_from("<I4s", data, 20 + json_size)
    assert kind == b"BIN\0"
    return json.loads(data[20:20 + json_size]), bytearray(data[28 + json_size:][:bin_size])


def view(doc, binary, accessor):
    a = doc["accessors"][accessor]
    b = doc["bufferViews"][a["bufferView"]]
    start = b.get("byteOffset", 0)
    return memoryview(binary)[start:start + b["byteLength"]]


def append_view(doc, binary, data, target=None):
    binary.extend(b"\0" * (-len(binary) % 4))
    item = {"buffer": 0, "byteOffset": len(binary), "byteLength": len(data)}
    if target:
        item["target"] = target
    doc["bufferViews"].append(item)
    binary.extend(data)
    return len(doc["bufferViews"]) - 1


def components(faces, count):
    parent = list(range(count))

    def root(i):
        while i != parent[i]:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    for i, j, k in faces:
        parent[root(j)] = root(i)
        parent[root(k)] = root(i)
    roots = np.array([root(i) for i in range(count)])
    groups = sorted((np.flatnonzero(roots == key) for key in np.unique(roots)), key=lambda a: a[0])
    assert [len(g) for g in groups] == [866] + [577] * 5
    return groups


def photo_texture(photo):
    im = ImageOps.exif_transpose(Image.open(photo)).convert("RGB")
    w, h = im.size
    patch = np.asarray(im.crop((int(w*.46), int(h*.55), int(w*.59), int(h*.68)))).astype(np.float32)
    neutral = np.median(patch, axis=(0, 1))
    assert neutral.min() > 110 and np.ptp(neutral) < 30, neutral
    gray = cv2.cvtColor(patch, cv2.COLOR_RGB2GRAY)
    # Remove broad illumination from the photographed fabric sample.
    grain = gray - cv2.GaussianBlur(gray, (0, 0), 4)
    grain = np.clip(cv2.resize(grain, (TILE//2, TILE//2)), -9, 9)
    return neutral, np.tile(grain, (2, 2))


def png(array):
    out = io.BytesIO()
    Image.fromarray(np.clip(array, 0, 255).astype(np.uint8)).save(out, format="PNG")
    return out.getvalue()


def build_atlas(photo):
    base, photo_grain = photo_texture(photo)
    base = base * .66 + np.array([191, 195, 197]) * .34
    v, u = np.mgrid[0:1:complex(TILE), 0:1:complex(TILE)]
    color_atlas = np.zeros((TILE*2, TILE*3, 3))
    normal_atlas = np.zeros_like(color_atlas)
    for part, cut in enumerate(CUT):
        if part == 0:
            cloth = np.ones_like(v, dtype=bool)
            seam_distance = np.minimum(abs(u-.065), abs(u-.93))
            wrist = np.exp(-((v-.26)/.16)**2)
            folds = .75*np.sin(92*v + 4*np.sin(4*u)) * wrist + .10*np.sin(37*v-6*u)*np.sin(np.pi*u)**2
            edge = abs(v-.045)
        else:
            edge_line = cut + .006*np.sin(10*u+part) + .002*np.sin(33*u)
            cloth = v < edge_line
            edge = abs(v-edge_line)
            seam_distance = np.minimum(abs(u-.16-.009*np.sin(v*14)), abs(u-.84))
            folds = np.sin(v*111+3*u+part)*np.exp(-((v-.49)/.15)**2)*.55
        textile = np.sin(u*2*np.pi*135 + .32*np.sin(48*v)) * (0.8+.2*np.cos(v*2*np.pi*100))
        seam = np.exp(-(seam_distance/.006)**2)
        cuff = np.exp(-(edge/.009)**2)
        stitches = np.maximum(0,np.cos(235*v + u*5)) * seam
        skin = np.array([192, 133, 107]) + (8*np.sin(v*5+u*3) + 2*np.sin(110*v)*np.sin(u*7))[...,None]
        shade = photo_grain*.9 + textile*4 + folds*9 - seam*21 + stitches*13 + cuff*12
        rgb = np.where(cloth[...,None], base+shade[...,None], skin)
        height = np.where(cloth, .33*textile + .13*photo_grain + 3.2*folds + 1.0*seam + 1.4*cuff, 0)
        dy, dx = np.gradient(height)
        normal = np.stack((-dx*.26, dy*.26, np.ones_like(height)), axis=-1)
        normal /= np.linalg.norm(normal, axis=2, keepdims=True)
        y,x = divmod(part,3)
        color_atlas[y*TILE:(y+1)*TILE,x*TILE:(x+1)*TILE]=rgb
        normal_atlas[y*TILE:(y+1)*TILE,x*TILE:(x+1)*TILE]=(normal*.5+.5)*255
    return png(color_atlas),png(normal_atlas)


def shape(pos, faces):
    xyz = pos.copy()
    uv = np.empty((len(pos),2),dtype="<f4")
    groups = components(faces, len(pos))
    little_root = pos[groups[5][:18]].mean(axis=0)
    little_side = np.sign(little_root[0])
    for part, ids in enumerate(groups):
        pts = pos[ids]
        if part == 0:
            y = -pts[:,2]
            v = np.clip((y+.011)/.098,0,1)
            cross_x = pts[:,0]/.0375
            cross_depth = pts[:,1]/.013
            angle = np.arctan2(cross_depth, cross_x)
            wrist = np.clip((.026-y)/.037,0,1)
            # Normalize the elliptical source rings before setting the hand's cross section.
            ring = np.sqrt(np.maximum(0,1-((y-.038)/.049)**2))
            depth = cross_depth/np.maximum(.65,ring)
            stations = [-.011,-.008,.012,.027,.043,.057,.069,.078,.087]
            dorsal = np.interp(y,stations,[.009,.009,.0085,.009,.010,.0115,.012,.009,.006])
            palmar = np.interp(y,stations,[.009,.009,.008,.0085,.0095,.010,.0095,.008,.006])
            # Keep the back broad across the metacarpals, with rounded sides.
            depth *= 1+.27*cross_x**2
            little_pad = np.clip(abs(little_root[0])-.030,.002,.009)
            outer_palm = np.clip(little_side*cross_x,0,1)**2
            pad = little_pad*outer_palm*np.exp(-((y+little_root[2]-.004)/.023)**2)
            thumb_side = np.clip(-little_side*cross_x,0,1)
            thumb_pad = .003*thumb_side*np.exp(-((y-.032)/.022)**2)
            width_scale = np.interp(y,[0,.014,.035,.061,.087],[.89,.78,.91,1.01,1.0])
            x = pts[:,0]*width_scale + .010*wrist**2*np.cos(angle) + little_side*pad
            z = depth*np.where(depth>=0,dorsal,palmar+thumb_pad)
            cuff_fold=.00038*np.sin(95*v+3*np.cos(angle))*np.exp(-((v-.22)/.16)**2)
            xyz[ids] = np.column_stack((x+cuff_fold*np.cos(angle),z+cuff_fold*np.sin(angle),
                                        pts[:,2]+.026*wrist**1.65))
        else:
            _,_,axis = np.linalg.svd(pts[:,[0,2]]-pts[:,[0,2]].mean(0),full_matrices=False)
            axis = axis[0] * (-1 if axis[0,1]>0 else 1)
            lateral=np.array([-axis[1],axis[0]])
            dist=pts[:,[0,2]]@axis
            v=(dist-dist.min())/(dist.max()-dist.min())
            radial=pts[:,[0,2]]@lateral
            d=radial-np.median(radial)
            angle=np.arctan2(pts[:,1]/.86,d)
            cut=CUT[part]+.006*np.sin(10*np.arccos(np.cos(angle))/np.pi+part)+.002*np.sin(33*np.arccos(np.cos(angle))/np.pi)
            hem=np.exp(-((v-cut)/.023)**2)
            cloth=1/(1+np.exp(np.clip((v-cut)*160,-60,60)))
            # Keep the fingertips tapered and give the finger joints a rounded profile.
            knuckles = np.exp(-((v-.35)/.10)**2) + .75*np.exp(-((v-.63)/.08)**2)
            scale=.85 + .15*cloth + .08*hem + .12*knuckles
            join = np.exp(-(v/.18)**2)
            inset = -little_side*.0045*join if part == 5 else 0
            xyz[ids[:,None],[0,2]] = (pts[:,[0,2]] + (d*(scale-1))[:,None]*lateral
                                     - (.003*join)[:,None]*axis)
            xyz[ids,0] += inset
            xyz[ids,1] *= (1.08*scale)
            if part == 1:
                xyz[ids,1] -= .009*v**1.15
            else:
                xyz[ids,1] += .002*np.sin(np.pi*v)
        tx,ty=part%3,part//3
        u=np.arccos(np.clip(np.cos(angle),-1,1))/np.pi
        uv[ids]=np.column_stack(((tx+(u*(TILE-2)+1)/TILE)/3,(ty+(v*(TILE-2)+1)/TILE)/2))
    return xyz,uv


def export(source, output, maps):
    doc,binary=read_glb(source)
    original=copy.deepcopy(doc)
    primitive=doc["meshes"][0]["primitives"][0]
    attrs=primitive["attributes"]
    pos=np.frombuffer(view(doc,binary,attrs["POSITION"]),"<f4").reshape(-1,3).copy()
    faces=np.frombuffer(view(doc,binary,primitive["indices"]),"<u2").reshape(-1,3).copy()
    shaped,uv=shape(pos,faces)
    edges=shaped[faces[:,1:]]-shaped[faces[:,:1]]
    weighted_normals=np.cross(edges[:,0],edges[:,1])
    normals=np.zeros_like(shaped)
    for corner in range(3):
        np.add.at(normals,faces[:,corner],weighted_normals)
    lengths=np.linalg.norm(normals,axis=1)
    existing=np.frombuffer(view(doc,binary,attrs["NORMAL"]),"<f4").reshape(-1,3).copy()
    normals[lengths<1e-12]=existing[lengths<1e-12]
    normals/=np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1e-12)
    # Keep normal orientation consistent with the original exported surface.
    if np.sum(normals*existing)<0:
        normals=-normals
    view(doc,binary,attrs["POSITION"])[:]=shaped.astype("<f4").tobytes()
    view(doc,binary,attrs["NORMAL"])[:]=normals.astype("<f4").tobytes()
    for name,values in (("min",shaped.min(0)),("max",shaped.max(0))):
        doc["accessors"][attrs["POSITION"]][name]=values.tolist()
    attrs["TEXCOORD_0"]=len(doc["accessors"])
    doc["accessors"].append({"bufferView":append_view(doc,binary,uv.tobytes(),34962),
                             "componentType":5126,"count":len(pos),"type":"VEC2"})
    doc["images"]=[{"bufferView":append_view(doc,binary,data),"mimeType":"image/png","name":name}
                   for data,name in zip(maps,("Photo-based fabric color","Fabric and seams normal"))]
    doc["samplers"]=[{"magFilter":9729,"minFilter":9987,"wrapS":33071,"wrapT":33071}]
    doc["textures"]=[{"source":i,"sampler":0} for i in range(2)]
    doc["materials"]=[{"name":"Light gray stretch fabric and exposed fingertips","doubleSided":True,
                       "pbrMetallicRoughness":{"baseColorTexture":{"index":0},"metallicFactor":0,
                                               "roughnessFactor":.88},
                       "normalTexture":{"index":1,"scale":.55}}]
    doc["buffers"][0]["byteLength"]=len(binary)
    encoded=json.dumps(doc,separators=(",",":")).encode("utf-8")
    encoded+=b" "*(-len(encoded)%4)
    binary+=b"\0"*(-len(binary)%4)
    output.write_bytes(struct.pack("<4sIII4s",b"glTF",2,28+len(encoded)+len(binary),len(encoded),b"JSON")
                       +encoded+struct.pack("<I4s",len(binary),b"BIN\0")+binary)
    check, bin_check=read_glb(output)
    assert check["nodes"]==original["nodes"] and check["skins"]==original["skins"]
    _, old_binary=read_glb(source)
    for index in (attrs["JOINTS_0"],attrs["WEIGHTS_0"],primitive["indices"],doc["skins"][0]["inverseBindMatrices"]):
        assert view(check,bin_check,index)==view(original,old_binary,index)
    print(output, len(pos),"vertices",len(faces),"triangles; rig and weights identical")


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("photo",type=Path,help="Dorsal, vertical, open-hand reference photo")
    parser.add_argument("--source",type=Path,default=Path("importedcontent/imu_hands"))
    parser.add_argument("--output",type=Path,default=Path("build/fingerless-gloves"))
    options=parser.parse_args()
    options.output.mkdir(parents=True,exist_ok=True)
    maps=build_atlas(options.photo)
    for side in ("Left","Right"):
        export(options.source/f"{side}Hand.glb",options.output/f"{side}FingerlessGlove.glb",maps)


if __name__=="__main__":
    main()
