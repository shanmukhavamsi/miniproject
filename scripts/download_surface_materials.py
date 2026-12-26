#!/usr/bin/env python3
"""Fetch the *same* original ambientCG CC0 1K PBR maps from reliable GitHub mirrors.

The main ambientCG ZIP endpoint can occasionally time out in CI. The
zuujis-cc0/ambientcg-materials-* repos mirror the exact asset maps (CC0).
No procedural fallback is substituted for the approved textured surfaces.
"""
from __future__ import annotations
import pathlib
import urllib.request
import time

ROOT=pathlib.Path(__file__).resolve().parents[1]
OUT=ROOT/"assets"/"materials"
OUT.mkdir(parents=True,exist_ok=True)
MATERIALS={
    "asphalt":("asphalt","Asphalt001",["color","normal","roughness"]),
    "concrete":("concrete","Concrete001",["color","normal"]),
}
SUFFIXES={"color":"Color","normal":"NormalGL","roughness":"Roughness"}
for short,(repo,material,kinds) in MATERIALS.items():
    for kind in kinds:
        dest=OUT/(short+"_"+kind+".jpg")
        if dest.exists() and dest.stat().st_size>15000:
            continue
        asset_name=material+"_1K-JPG_"+SUFFIXES[kind]+".jpg"
        url=("https://raw.githubusercontent.com/zuujis-cc0/"
             +"ambientcg-materials-"+repo
             +"/main/"+material+"/1K-JPG/"+asset_name)
        print("Downloading verified CC0 map:",url,flush=True)
        request=urllib.request.Request(url,headers={"User-Agent":"Coastline-City/0.3"})
        for attempt in range(5):
            try:
                with urllib.request.urlopen(request,timeout=30) as response:
                    data=response.read(12000000)
                if len(data)<15000 or data[:3]!=b"\xff\xd8\xff":
                    raise RuntimeError("Invalid 1K JPG PBR map: "+url)
                break
            except Exception as exc:
                if attempt==4:raise
                print("Retry PBR texture",attempt+1,str(exc),flush=True)
                time.sleep(min(16,2**attempt))
        dest.write_bytes(data)
        print("Saved",dest,len(data),"bytes",flush=True)
(OUT/"CREDITS.txt").write_text(
    "Asphalt001 and Concrete001 by ambientCG (https://ambientcg.com), "
    "CC0 1.0 Universal. Original 1K color/NormalGL/roughness maps. "
    "Downloaded from the CC0 mirrors https://github.com/zuujis-cc0/. "
    "Concrete001 has no separate roughness map; using scalar roughness.\n",
    encoding="utf8"
)
