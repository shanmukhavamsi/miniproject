#!/usr/bin/env python3
"""Download the 13 user-approved free CC0 GLB vehicle models from Mint.
Strict verification: no placeholders, no substitution, fail on missing assets.
"""
from __future__ import annotations
import hashlib, json, pathlib, struct, time, urllib.request

ROOT=pathlib.Path(__file__).resolve().parents[1]
OUT=ROOT/"assets"/"vehicle_fleet"
OUT.mkdir(parents=True,exist_ok=True)
SLUGS=[
"silver-sedan-car","black-suv","black-crossover-suv","blue-pickup-truck",
"yellow-taxi-cab","blue-sport-bike-motorcycle","black-cruiser-motorcycle",
"cafe-racer-motorcycle","blue-motocross-bike","city-transit-bus",
"indian-state-transport-bus","coach-tour-bus","luxury-sleeper-bus",
]
def validate(data:bytes)->dict:
    assert len(data)>20000 and data[:4]==b"glTF","Not a GLB 2.0 binary"
    magic,version,declared=struct.unpack_from("<4sII",data,0)
    assert version==2 and declared==len(data),"Invalid GLB header size"
    size,kind=struct.unpack_from("<I4s",data,12)
    assert kind==b"JSON" and 20+size<=len(data),"GLB JSON missing"
    obj=json.loads(data[20:20+size].decode("utf8"))
    assert obj.get("asset",{}).get("version")=="2.0"
    assert obj.get("meshes") and obj.get("materials") and obj.get("textures"),"Missing PBR geometry or maps"
    box_min=[float("inf")]*3;box_max=[float("-inf")]*3
    triangles=0
    for mesh in obj["meshes"]:
        for prim in mesh.get("primitives",[]):
            indices=prim.get("indices")
            if indices is not None:
                triangles+=obj["accessors"][indices]["count"]//3
            else:
                triangles+=obj["accessors"][prim["attributes"]["POSITION"]]["count"]//3
            pa=obj["accessors"][prim["attributes"]["POSITION"]]
            if "min" in pa and "max" in pa:
                for k in range(3):
                    box_min[k]=min(box_min[k],pa["min"][k])
                    box_max[k]=max(box_max[k],pa["max"][k])
    assert triangles>2000 and all(v<float("inf") for v in box_min)
    return {"size_bytes":len(data),"sha256":hashlib.sha256(data).hexdigest(),
            "meshes":len(obj["meshes"]),"materials":len(obj["materials"]),
            "textures":len(obj["textures"]),"triangles":triangles,
            "min":box_min,"max":box_max,
            "dimensions":[round(box_max[i]-box_min[i],5) for i in range(3)],
            "copyright":obj.get("asset",{}).get("copyright","")}
def get_one(slug:str)->dict:
    path=OUT/(slug.replace("-","_")+".glb")
    data=path.read_bytes() if path.exists() else None
    if data is None:
        url=f"https://mint.gg/free-3d-models/download/{slug}.glb"
        last_exc=None
        for retry in range(3):
            try:
                print("Downloading",url,"attempt",retry+1,flush=True)
                req=urllib.request.Request(url,headers={"User-Agent":"Mozilla/5.0 Coastline City Asset Import","Accept":"application/octet-stream,*/*"})
                with urllib.request.urlopen(req,timeout=55) as response:
                    data=response.read(12000000)
                info=validate(data)
                path.write_bytes(data)
                break
            except Exception as e:
                print("Retry due to",str(e)[:200],flush=True)
                last_exc=e
                time.sleep(1+retry)
        else:raise RuntimeError(f"Approved asset unavailable {slug}: {last_exc}")
    info=validate(data)
    info.update({"slug":slug,"filename":path.name,
        "license":"CC0 1.0 Universal",
        "source_url":f"https://mint.gg/free-3d-models/{slug}"})
    print("VERIFIED",slug,json.dumps(info),flush=True)
    return info

if __name__=="__main__":
    report=[get_one(s) for s in SLUGS]
    (OUT/"verification.json").write_text(json.dumps(report,indent=2)+"\n",encoding="utf8")
    (OUT/"CREDITS.txt").write_text("13 user-approved 3D vehicle models from Mint (https://mint.gg/) — CC0 1.0 Universal.\nAll original GLB geometry, normals, UVs, and embedded PBR textures preserved.\n" + "\n".join(f'{x["slug"]}: {x["source_url"]}' for x in report)+"\n",encoding="utf8")
    assert len(report)==13
    print("FLEET VERIFIED: 13/13 models, no substitutes",flush=True)
