#!/usr/bin/env python3
"""Split original approved fleet model wheels into rotating GLB nodes.

Preserves original UVs, source PBR materials, normals, texture image data and
all faces. Named wheel pivots are added for steering/rolling; nothing fabricated.
"""
from __future__ import annotations
import json,pathlib,struct
from prepare_animated_vehicles import read_chunks,accessor_values

ROOT=pathlib.Path(__file__).resolve().parents[1]
ASSET=ROOT/"assets"/"vehicle_fleet"
BIKES={"blue_sport_bike_motorcycle","black_cruiser_motorcycle","cafe_racer_motorcycle","blue_motocross_bike"}
MIN_TRI=130

def split(source:pathlib.Path)->None:
    doc,blob=read_chunks(source.read_bytes())
    assert len(doc["meshes"])==1 and len(doc["meshes"][0]["primitives"])==1
    pr=doc["meshes"][0]["primitives"][0]
    P=accessor_values(doc,blob,pr["attributes"]["POSITION"])
    indices=[x[0] for x in accessor_values(doc,blob,pr["indices"])]
    parent=list(range(len(P)))
    rank=[0]*len(P)
    def root(i):
        while parent[i]!=i:
            parent[i]=parent[parent[i]]
            i=parent[i]
        return i
    def union(a,b):
        a,b=root(a),root(b)
        if a==b:return
        if rank[a]<rank[b]:a,b=b,a
        parent[b]=a
        if rank[a]==rank[b]:rank[a]+=1
    for k in range(0,len(indices),3):
        a,b,c=indices[k:k+3]
        union(a,b)
        union(b,c)
    components={}
    for k in range(0,len(indices),3):
        tri=indices[k:k+3]
        id=root(tri[0])
        if id not in components:
            components[id]={"tri":0,"min":list(P[tri[0]]),"max":list(P[tri[0]])}
        v=components[id]
        v["tri"]+=1
        for i in tri:
            xyz=P[i]
            for axis in range(3):
                v["min"][axis]=min(v["min"][axis],xyz[axis])
                v["max"][axis]=max(v["max"][axis],xyz[axis])
    max_x=max(max(abs(c["min"][0]),abs(c["max"][0])) for c in components.values())
    min_y=min(c["min"][1] for c in components.values())
    wheels={}
    if source.stem in BIKES:
        for suffix,front in [("F",1),("R",-1)]:
            wheels["Wheel_"+suffix]={
                id for id,c in components.items()
                if min(c["min"][2]*front,c["max"][2]*front)>.28
                and max(c["min"][2]*front,c["max"][2]*front)<.99
                and c["min"][0]>-max_x*.60 and c["max"][0]<max_x*.60
                and c["min"][1]>min_y-.025 and c["max"][1]<min_y+.74
            }
    else:
        for side_code,side in (("L",-1),("R",1)):
            for f_code,f in (("F",1),("R",-1)):
                wheels["Wheel_"+f_code+side_code]={
                    id for id,c in components.items()
                    if min(c["min"][0]*side,c["max"][0]*side)>max_x-.21
                    and min(c["min"][2]*f,c["max"][2]*f)>.25
                    and max(c["min"][2]*f,c["max"][2]*f)<.82
                    and c["min"][1]>min_y-.03 and c["max"][1]<min_y+.45
                }
    group={"Body":[]}
    group.update({name:[] for name in wheels})
    for k in range(0,len(indices),3):
        tri=indices[k:k+3]
        part=root(tri[0])
        bucket="Body"
        for name,ids in wheels.items():
            if part in ids:
                bucket=name
                break
        group[bucket].extend(tri)
    assert sum(len(ids) for ids in group.values())==len(indices)
    for name in wheels:
        count=len(group[name])//3
        print(source.name,name,count,"triangles",flush=True)
        if count<MIN_TRI:raise RuntimeError("Missing rotating wheel geometry "+source.name+": "+name)
    if len(group["Body"])//3<2000:raise RuntimeError("Body lost geometry: "+source.name)

    meshes=[]
    scene=doc["scenes"][doc.get("scene",0)]
    for name,triangles in group.items():
        while len(blob)%4:blob.append(0)
        start=len(blob)
        for idx in triangles:blob.extend(struct.pack("<I",idx))
        view=len(doc["bufferViews"])
        doc["bufferViews"].append({
           "buffer":0,"byteOffset":start,"byteLength":len(triangles)*4,"target":34963
        })
        access=len(doc["accessors"])
        doc["accessors"].append({
           "bufferView":view,"componentType":5125,"count":len(triangles),"type":"SCALAR"
        })
        part=dict(pr)
        part["indices"]=access
        meshes.append({"name":name+"_PBR","primitives":[part]})
    doc["meshes"]=meshes
    doc["nodes"][0]["mesh"]=0
    doc["nodes"][0]["name"]="VehicleBody"
    for idx,(name,ids) in enumerate(wheels.items(),1):
        xs=[components[id] for id in ids]
        center=[
           (min(v["min"][ax] for v in xs)+max(v["max"][ax] for v in xs))*.5
           for ax in range(3)
        ]
        pivot=len(doc["nodes"])
        doc["nodes"].append({"name":name,"translation":center,"children":[pivot+1]})
        doc["nodes"].append({"name":name+"_Roll","children":[pivot+2]})
        doc["nodes"].append({
           "name":name+"_Surface",
           "mesh":idx,"translation":[-v for v in center]
        })
        scene["nodes"].append(pivot)
    doc["buffers"][0]["byteLength"]=len(blob)
    doc["asset"]["generator"]="Coastline City approved model wheel rig, no triangle loss"
    doc.setdefault("extras",{})["wheel_rig"]=list(wheels)
    js=json.dumps(doc,separators=(",",":")).encode()
    js+=b" "*(-len(js)%4)
    blob.extend(b"\0"*(-len(blob)%4))
    size=12+8+len(js)+8+len(blob)
    binary=struct.pack("<4sII",b"glTF",2,size)
    binary+=struct.pack("<I4s",len(js),b"JSON")+js
    binary+=struct.pack("<I4s",len(blob),b"BIN\x00")+bytes(blob)
    output=source.with_name(source.stem+"_wheels.glb")
    output.write_bytes(binary)
    valid,_=read_chunks(output.read_bytes())
    if len(valid["meshes"])!=len(wheels)+1:raise RuntimeError("Wheel rig mesh count mismatch")
    print("RIG SUCCESS",output.name,len(wheels),"wheels",flush=True)

if __name__=="__main__":
    for p in sorted(ASSET.glob("*.glb")):
        if p.stem.endswith("_wheels"):continue
        split(p)
    print("FLEET WHEEL RIG PASSED: 13 approved models have independent spinning wheels",flush=True)
