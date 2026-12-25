#!/usr/bin/env python3
"""Download and validate the six *approved* free models before Godot imports them.

These external assets are NOT silently replaced by procedural placeholders.
Mint's 4 CC0 meshes: https://mint.gg/free-3d-models/
Vinish's 2 CC BY 4.0 rigged characters:
https://vinish.dev/free-3d-models/premium-heroes-and-creatures
"""
from __future__ import annotations
import json
import os
import pathlib
import struct
import time
import urllib.request
import urllib.error

ROOT=pathlib.Path(__file__).resolve().parents[1]
OUT=ROOT/"assets"
MODELS={
 "green_sedan": {
  "url": ["https://mint.gg/free-3d-models/download/green-sedan-car.glb"],
  "license":"CC0 1.0", "source":"https://mint.gg/free-3d-models/green-sedan-car",
  "animations": False,
 },
 "black_sedan": {
  "url": ["https://mint.gg/free-3d-models/download/black-sedan-car.glb"],
  "license":"CC0 1.0", "source":"https://mint.gg/free-3d-models/black-sedan-car",
  "animations": False,
 },
 "realistic_city_building": {
  "url": ["https://mint.gg/free-3d-models/download/realistic-city-building.glb"],
  "license":"CC0 1.0", "source":"https://mint.gg/free-3d-models/realistic-city-building",
  "animations": False,
 },
 "city_block_corner_building": {
  "url": ["https://mint.gg/free-3d-models/download/city-block-corner-building.glb"],
  "license":"CC0 1.0", "source":"https://mint.gg/free-3d-models/city-block-corner-building",
  "animations": False,
 },
 "casual_man": {
  "url": [
   "https://vinish-characters.pages.dev/premium-heroes-and-creatures/man-casual.glb",
   "https://characters.vinish.dev/premium-heroes-and-creatures/man-casual.glb",
   "https://vinish-characters.pages.dev/premium-heroes-and-creatures/casual-man.glb",
   "https://characters.vinish.dev/premium-heroes-and-creatures/casual-man.glb",
  ],
  "license":"CC BY 4.0", "source":"https://vinish.dev/free-3d-models/premium-heroes-and-creatures",
  "animations": True,
 },
 "street_runner": {
  "url": [
   "https://vinish-characters.pages.dev/premium-heroes-and-creatures/street-runner.glb",
   "https://characters.vinish.dev/premium-heroes-and-creatures/street-runner.glb",
   "https://vinish-characters.pages.dev/premium-heroes-and-creatures/runner-street.glb",
   "https://characters.vinish.dev/premium-heroes-and-creatures/runner-street.glb",
  ],
  "license":"CC BY 4.0", "source":"https://vinish.dev/free-3d-models/premium-heroes-and-creatures",
  "animations": True,
 }
}

def parse_glb(data:bytes)->dict:
    assert len(data)>20 and data[:4]==b"glTF", "Invalid GLB header"
    magic,version,length=struct.unpack_from("<4sII",data,0)
    assert version==2 and length==len(data), f"Invalid GLB version/length: {version}/{length}/{len(data)}"
    json_len,json_tag=struct.unpack_from("<I4s",data,12)
    assert json_tag==b"JSON" and 20+json_len<=len(data), "GLB missing JSON chunk"
    doc=json.loads(data[20:20+json_len].decode("utf8"))
    assert doc.get("asset",{}).get("version")=="2.0"
    assert doc.get("meshes") and doc.get("materials"), "Missing geometry/materials"
    return doc

def fetch(url:str)->bytes:
    req=urllib.request.Request(url,headers={"User-Agent":"Mozilla/5.0 (compatible; CoastlineCity/0.2 asset import)","Accept":"application/octet-stream,*/*"})
    with urllib.request.urlopen(req, timeout=65) as response:
        content=response.read(30000000)
        return content

def main():
    OUT.mkdir(parents=True,exist_ok=True)
    report={}
    failed=[]
    for key,meta in MODELS.items():
        target=OUT/(key+".glb")
        urls=meta["url"]
        data=target.read_bytes() if target.exists() else None
        doc=None
        selected=None
        if data:
            try:doc=parse_glb(data); selected="existing"
            except Exception:doc=None
        if doc is None:
            for url in urls:
                try:
                    print(f"ATTEMPT {key}: {url}",flush=True)
                    data=fetch(url)
                    doc=parse_glb(data)
                    selected=url
                    target.write_bytes(data)
                    break
                except Exception as exc:
                    print(f"  failed: {type(exc).__name__}: {str(exc)[:220]}",flush=True)
            if doc is None:
                failed.append(key)
                continue
        animation_names=[a.get("name","") for a in doc.get("animations",[])]
        textures=len(doc.get("textures",[]))
        mats=len(doc.get("materials",[]))
        instances=len(doc.get("nodes",[]))
        # Accessor range only, in model-local space. Godot will perform actual normalization.
        accessors=doc.get("accessors",[])
        coords=[]
        for mesh in doc.get("meshes",[]):
            for primitive in mesh.get("primitives",[]):
                pos_idx=primitive.get("attributes",{}).get("POSITION")
                if pos_idx is not None and pos_idx<len(accessors):
                    ar=accessors[pos_idx]
                    if "min" in ar and "max" in ar:
                        coords.append((ar["min"],ar["max"]))
        aabb=None
        if coords:
            aabb={"min":[min(c[0][i] for c in coords) for i in range(3)],
                  "max":[max(c[1][i] for c in coords) for i in range(3)]}
        report[key]={"file":target.name,"download_url":selected,"source":meta["source"],
          "license":meta["license"],"bytes":len(data),"textures":textures,
          "materials":mats,"mesh_count":len(doc.get("meshes",[])),"node_count":instances,
          "animations":animation_names,"aabb_local":aabb,"gltf_copyright":doc.get("asset",{}).get("copyright","")}
        print("VALIDATED "+key+" "+json.dumps(report[key]),flush=True)
        if meta["animations"] and not animation_names:
            failed.append(key+"_NO_ANIMATIONS")
    (OUT/"asset_report.json").write_text(json.dumps(report,indent=2),encoding="utf8")
    (OUT/"CREDITS.txt").write_text(
       'Approved asset attribution / license\n'
       'Green Sedan Car, Black Sedan Car, Realistic City Building, City Block Corner Building\n'
       'Source: https://mint.gg/free-3d-models/ — CC0 1.0 Universal\n\n'
       '"Casual Man" by vinish.dev (https://vinish.dev/free-3d-models/), CC BY 4.0\n'
       '"Street Runner" by vinish.dev (https://vinish.dev/free-3d-models/), CC BY 4.0\n'
       'Character models are rigged, animated and imported without modification.\n',encoding="utf8"
    )
    if failed:
        raise SystemExit("FAILED TO VALIDATE APPROVED ASSETS: "+", ".join(failed))
    print("ALL SIX APPROVED MODELS SUCCESSFULLY VALIDATED",flush=True)

if __name__=="__main__":
    main()
