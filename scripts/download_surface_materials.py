#!/usr/bin/env python3
"""Fetch CC0 ambientCG 1K PBR surface maps for mobile (color, GL normal, roughness)."""
from __future__ import annotations
import io, pathlib, urllib.request, zipfile

ROOT=pathlib.Path(__file__).resolve().parents[1]
OUT=ROOT/"assets"/"materials"
OUT.mkdir(parents=True,exist_ok=True)

SETS={"asphalt":"Asphalt001","concrete":"Concrete001"}
for short,material in SETS.items():
    if all((OUT/(short+"_"+kind+".jpg")).is_file() for kind in ("color","normal")):
        continue
    url="https://ambientcg.com/get?file="+material+"_1K-JPG.zip"
    req=urllib.request.Request(url,headers={"User-Agent":"Mozilla/5.0 (compatible; CoastlineCity/0.2)","Accept":"application/zip,*/*"})
    print("Downloading real-world CC0 PBR maps:",material,url,flush=True)
    with urllib.request.urlopen(req,timeout=90) as response:
        raw=response.read(12000000)
    with zipfile.ZipFile(io.BytesIO(raw)) as z:
        for kind,suffix in [("color","_Color.jpg"),("normal","_NormalGL.jpg"),("roughness","_Roughness.jpg")]:
            candidates=[n for n in z.namelist() if n.lower().endswith(suffix.lower())]
            if not candidates:
                if kind=="roughness":
                    print(f"{material}: no roughness map supplied; use scalar physically-based roughness in Godot",flush=True)
                    continue
                raise RuntimeError(f"{material}: missing {suffix}: {z.namelist()}")
            dst=OUT/(short+"_"+kind+".jpg")
            dst.write_bytes(z.read(candidates[0]))
            print("Verified surface map",dst,dst.stat().st_size,flush=True)
(OUT/"CREDITS.txt").write_text(
 "Asphalt001 and Concrete001 materials by ambientCG (https://ambientcg.com), "
 "CC0 1.0 Universal. 1K PBR color / NormalGL / roughness textures.\n",
 encoding="utf-8"
)
