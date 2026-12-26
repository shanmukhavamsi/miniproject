#!/usr/bin/env python3
"""Rig driver and passenger front doors from the *approved* CC0 sedan geometry.

Existing original PBR model triangles are repartitioned, not recolored or
replaced. Preserves all original UVs, normals, materials and 3 textures.
The approved GLB is one monolithic mesh, not a manufacturer-authored door rig,
so this is a first-pass geometry-level door cut (visible seam is possible).
"""
from __future__ import annotations
import json
import pathlib
import struct
from prepare_animated_vehicles import read_chunks, accessor_values

ASSETS=pathlib.Path(__file__).resolve().parents[1]/"assets"


def rig(source:pathlib.Path)->pathlib.Path:
    doc,binary=read_chunks(source.read_bytes())
    # Wheel rig gives five meshes, and Body is mesh[0].
    assert len(doc["meshes"])==5 and doc["meshes"][0]["name"]=="Body_OriginalPBR"
    body=doc["meshes"][0]["primitives"][0]
    positions=accessor_values(doc,binary,body["attributes"]["POSITION"])
    indices=[v[0] for v in accessor_values(doc,binary,body["indices"])]
    selected={"Door_L":[],"Door_R":[],"Body":[]}
    for i in range(0,len(indices),3):
        tri=indices[i:i+3]
        verts=[positions[j] for j in tri]
        target="Body"
        for name,side in (("Door_L",-1),("Door_R",1)):
            # Each triangle is assigned exactly once. Triangles crossing the
            # door cut boundary remain attached to the body.
            if all(.218<side*x<.390 and -.215<y<.286 and -.16<z<.39
                   for x,y,z in verts):
                target=name
                break
        selected[target].extend(tri)
    total=sum(len(v) for v in selected.values())
    assert total==len(indices), "Original car body lost triangles"
    for name in ("Door_L","Door_R"):
        count=len(selected[name])//3
        print(source.name,name,":",count,"original textured door triangles",flush=True)
        if count<380:raise ValueError("Door panel extraction unexpectedly tiny")
    if len(selected["Body"])//3<4000:raise ValueError("Unexpected body cut")

    def write_indices(tris):
        while len(binary)%4:binary.append(0)
        offset=len(binary)
        for i in tris:binary.extend(struct.pack("<I",i))
        view=len(doc["bufferViews"])
        doc["bufferViews"].append({"buffer":0,"byteOffset":offset,"byteLength":4*len(tris),"target":34963})
        accessor=len(doc["accessors"])
        doc["accessors"].append({"bufferView":view,"componentType":5125,"count":len(tris),"type":"SCALAR"})
        return accessor

    body["indices"]=write_indices(selected["Body"])
    for name,side in (("Door_L",-1),("Door_R",1)):
        mesh_idx=len(doc["meshes"])
        orig_primitive=dict(body)
        orig_primitive["indices"]=write_indices(selected[name])
        doc["meshes"].append({"name":name+"_ApprovedPBR","primitives":[orig_primitive]})
        hinge=[side*.354,-.025,.385]
        pivot=len(doc["nodes"])
        doc["nodes"].append({
            "name":name,"translation":hinge,"children":[pivot+1]
        })
        doc["nodes"].append({
            "name":name+"_OriginalSurface",
            "translation":[-v for v in hinge],
            "mesh":mesh_idx
        })
        doc["scenes"][doc.get("scene",0)]["nodes"].append(pivot)
    doc["buffers"][0]["byteLength"]=len(binary)
    doc["asset"]["generator"]="Coastline City: original PBR wheels and front-door pivots"
    doc.setdefault("extras",{})["original_materials_preserved"]=True
    doc["extras"]["approved_mesh_source"]="mint.gg CC0"
    doc["extras"]["door_approximation"]="Front door triangles split by body coordinate bounds; not a factory door rig"
    js=json.dumps(doc,separators=(",",":")).encode("utf8")
    js+=b" "*(-len(js)%4)
    binary.extend(b"\0"*(-len(binary)%4))
    output=struct.pack("<4sII",b"glTF",2,12+8+len(js)+8+len(binary))
    output+=struct.pack("<I4s",len(js),b"JSON")+js
    output+=struct.pack("<I4s",len(binary),b"BIN\x00")+binary
    dest=source.with_name(source.stem.replace("_wheels","")+"_rigged.glb")
    dest.write_bytes(output)
    valid,_=read_chunks(dest.read_bytes())
    assert len(valid["meshes"])==7, "Expected body, four wheels, two doors"
    assert len(valid["nodes"])==17, "Expected original, wheels and two door pivots"
    print("WROTE RIGGED CAR",dest.name,dest.stat().st_size,flush=True)
    return dest


if __name__=="__main__":
    for name in ("green_sedan_wheels.glb","black_sedan_wheels.glb"):
        rig(ASSETS/name)
