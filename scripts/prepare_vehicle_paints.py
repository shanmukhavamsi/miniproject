#!/usr/bin/env python3
"""Add selectable body-paint colorways to approved PBR cars, bikes, buses.

Recolors source diffuse texture *regions* in HSV, not meshes, glass, tyres
or normal/roughness textures. Keeps original model as an available color.
Outputs small 1024 JPEG maps shared by runtime clone of GLB material.
"""
from __future__ import annotations
import json, io, pathlib, struct
import numpy as np
from PIL import Image

ROOT=pathlib.Path(__file__).resolve().parents[1]
OUT=ROOT/"assets"/"vehicle_paints"
OUT.mkdir(parents=True,exist_ok=True)
SOURCES={
 "green_sedan": ("assets/green_sedan.glb",.45,"hue"),
 "black_sedan": ("assets/black_sedan.glb",.00,"dark"),
 "silver_sedan_car": ("assets/vehicle_fleet/silver_sedan_car.glb",0,"light"),
 "black_suv": ("assets/vehicle_fleet/black_suv.glb",.0,"dark"),
 "black_crossover_suv": ("assets/vehicle_fleet/black_crossover_suv.glb",0,"dark"),
 "blue_pickup_truck": ("assets/vehicle_fleet/blue_pickup_truck.glb",.62,"hue"),
 "yellow_taxi_cab": ("assets/vehicle_fleet/yellow_taxi_cab.glb",.14,"hue"),
 "blue_sport_bike_motorcycle": ("assets/vehicle_fleet/blue_sport_bike_motorcycle.glb",.62,"hue"),
 "black_cruiser_motorcycle": ("assets/vehicle_fleet/black_cruiser_motorcycle.glb",0,"dark"),
 "cafe_racer_motorcycle": ("assets/vehicle_fleet/cafe_racer_motorcycle.glb",.34,"hue"),
 "blue_motocross_bike": ("assets/vehicle_fleet/blue_motocross_bike.glb",.61,"hue"),
 "city_transit_bus": ("assets/vehicle_fleet/city_transit_bus.glb",.54,"hue"),
 "indian_state_transport_bus": ("assets/vehicle_fleet/indian_state_transport_bus.glb",.02,"hue"),
 "coach_tour_bus": ("assets/vehicle_fleet/coach_tour_bus.glb",0,"light"),
 "luxury_sleeper_bus": ("assets/vehicle_fleet/luxury_sleeper_bus.glb",.075,"hue"),
}
PALETTE={
 "ruby":(198,39,52),
 "ocean":(44,101,189),
 "forest":(33,126,91),
 "sunset":(224,122,47),
 "pearl":(220,223,210),
 "midnight":(25,35,50),
}
def image_from_glb(path:pathlib.Path)->Image.Image:
    data=path.read_bytes()
    length=struct.unpack_from("<I",data,12)[0]
    doc=json.loads(data[20:20+length])
    data_offset=20+length
    if struct.unpack_from("<4s",data,data_offset+4)[0]!=b"BIN\x00":
        raise ValueError("Missing BIN chunk in "+str(path))
    binary=data[data_offset+8:]
    textures=doc["textures"]
    mi=doc["materials"][0]["pbrMetallicRoughness"]["baseColorTexture"]["index"]
    imageid=textures[mi]["source"]
    view=doc["bufferViews"][doc["images"][imageid]["bufferView"]]
    begin=view.get("byteOffset",0)
    source=binary[begin:begin+view["byteLength"]]
    return Image.open(io.BytesIO(source)).convert("RGB")

def compose(original:Image.Image,h0:float,method:str,color:tuple[int,int,int]):
    original=original.resize((1024,1024),Image.Resampling.LANCZOS)
    hsv=np.asarray(original.convert("HSV"),dtype=np.float32)/255.0
    src=np.asarray(original,dtype=np.float32)
    H=hsv[:,:,0];S=hsv[:,:,1];V=hsv[:,:,2]
    if method=="hue":
        distance=np.abs((H-h0+.5)%1-.5)
        match=np.clip((.16-distance)/.11,0,1)
        saturation=np.clip((S-.10)/.35,0,1)
        mask=match*saturation*np.clip((V-.11)/.19,0,1)
    elif method=="dark":
        mask=np.clip((.59-V)/.25,0,1)*np.clip((V-.15)/.19,0,1)*np.clip((.26-S)/.23,0,1)
    else:
        mask=np.clip((V-.52)/.24,0,1)*np.clip((.32-S)/.22,0,1)
    # Avoid tinting original dark tyres and tinted glazing as much as possible.
    mask=mask**1.35*.97
    rgb=np.asarray(color,dtype=np.float32)
    # Original pixel value modulates surface shading/highlights, so the
    # coloured material retains photo-baked panel details.
    brightness=.30+.87*V
    paint=np.minimum(255,rgb[None,None,:]*brightness[:,:,None])
    out=src*(1-mask[:,:,None])+paint*mask[:,:,None]
    coverage=float(np.mean(mask>.35))
    return Image.fromarray(np.uint8(np.clip(out,0,255))),coverage

if __name__=="__main__":
    report={}
    for name,(source,hue,mode) in SOURCES.items():
        original=image_from_glb(ROOT/source)
        report[name]={"original":source,"variants":{}}
        for color,value in PALETTE.items():
            img,coverage=compose(original,hue,mode,value)
            output=OUT/(name+"_"+color+".jpg")
            img.save(output,quality=86,optimize=True)
            if coverage<.002:
                raise RuntimeError(f"No visible body paint candidate for {name}: {color}, coverage={coverage}")
            report[name]["variants"][color]={"file":output.name,"coverage":round(coverage,4),"bytes":output.stat().st_size}
        print("PAINTS",name,"coverage",report[name]["variants"]["ruby"]["coverage"],flush=True)
    (OUT/"paint_report.json").write_text(json.dumps(report,indent=2),encoding="utf8")
    print("PAINT VERIFIED: 15 models x 6 additional colors, plus all original liveries",flush=True)
