#!/usr/bin/env python3
"""Original Coastline hero look on the existing CC BY 4.0 Casual Man rig.

Only the base-color textures are adapted. The authored geometry, UVs,
skeleton, joint/skin matrices, animation tracks, normals and ORM maps
remain exactly intact. No public repo update until user approval.
"""
from __future__ import annotations
import hashlib, io, json, pathlib, struct
import numpy as np
from PIL import Image,ImageDraw,ImageFont,ImageFilter

ROOT=pathlib.Path(__file__).resolve().parents[1]
SRC=ROOT/"assets/casual_man.glb"
OUT=ROOT/"assets/coastline_hero.glb"
raw=SRC.read_bytes()
if hashlib.sha256(raw).hexdigest()!="8781404a219d1fe3212f053d15f2a9358097d8eabf3f8871fce9157d9a854b0f":raise RuntimeError("Approved hero source changed; do not substitute a different model.")
jl=struct.unpack_from("<I",raw,12)[0]
doc=json.loads(raw[20:20+jl])
buf=bytearray(raw[20+jl+8:])

def read_accessor(i):
    a=doc["accessors"][i];v=doc["bufferViews"][a["bufferView"]]
    typ=np.dtype({5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']])
    dims={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a["type"]]
    start=v.get('byteOffset',0)+a.get('byteOffset',0)
    return np.ndarray((a['count'],dims),dtype=typ,buffer=buf,offset=start,strides=(v.get('byteStride',typ.itemsize*dims),typ.itemsize)).copy()

def load_image(idx):
    im=doc["images"][idx];v=doc["bufferViews"][im["bufferView"]];start=v.get("byteOffset",0)
    return Image.open(io.BytesIO(buf[start:start+v["byteLength"]])).copy()

def replace_image(idx, im):
    bio=io.BytesIO();im.save(bio,format="JPEG",quality=94,subsampling=0)
    data=bio.getvalue()
    while len(buf)%4:buf.append(0)
    offset=len(buf);buf.extend(data)
    doc["bufferViews"].append({"buffer":0,"byteOffset":offset,"byteLength":len(data)})
    doc["images"][idx]["bufferView"]=len(doc["bufferViews"])-1
    doc["images"][idx]["mimeType"]="image/jpeg"

def mesh_data(name):
    p=next(m["primitives"][0] for m in doc["meshes"] if m["name"]==name)
    return read_accessor(p["attributes"]["POSITION"]),read_accessor(p["attributes"]["TEXCOORD_0"]),read_accessor(p["attributes"]["NORMAL"]),read_accessor(p["indices"]).reshape(-1,3)

outfit=load_image(4).convert("RGB")
W,H=outfit.size
original=np.array(outfit).astype(np.float32)
lum=original.mean(axis=2)
pix=original.copy()

def make_mask(names):
    mask=Image.new("L",(W,H));draw=ImageDraw.Draw(mask)
    for name in names:
        _,uv,_,tris=mesh_data(name)
        coords=uv*np.array([W-1,H-1])
        for tri in tris:
            draw.polygon([tuple(coords[i]) for i in tri],fill=255)
    return np.asarray(mask.filter(ImageFilter.MaxFilter(11)))>0

# Recolour one atlas region at a time while retaining weave, seam and worn fabric detail.
for names,palette,base_lum in [
    (["Tee"],(26,48,55),75.0),
    (["Jeans"],(61,58,53),52.0),
]:
    mask=make_mask(names)
    detail=(lum-base_lum)*.80
    color=np.clip(np.array(palette)[None,None,:]+detail[:,:,None],0,255)
    pix[mask]=color[mask]
# Sneakers retain original high/low texture values; white laces and soles with grey-teal uppers.
mask=make_mask(["Shoe_L","Shoe_R"])
dark=np.clip(lum/110.0,0,1)
new=np.stack([45+dark*48,66+dark*49,68+dark*49],axis=2)
light=lum>145
new[light]=np.clip(original[light]*1.10+5,0,255)
pix[mask]=new[mask]

# Unique shirt emblem: generated vector graphic, projected across real shirt UVs.
def badge(back=False):
    size=512
    im=Image.new("RGBA",(size,size),(0,0,0,0));dr=ImageDraw.Draw(im)
    cyan=(84,200,187,255);white=(235,232,211,255)
    fontpath="/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
    f=ImageFont.truetype(fontpath,54 if back else 40)
    small=ImageFont.truetype(fontpath,27 if back else 26)
    if back:
        dr.arc((144,53,368,277),32,328,fill=cyan,width=27)
        dr.line([(165,196),(220,163),(255,183),(309,150),(355,163)],fill=white,width=15,joint="curve")
        dr.text((256,325),"COASTLINE",font=f,fill=white,anchor="mm")
        dr.text((256,384),"01  /  RIDER",font=small,fill=cyan,anchor="mm")
    else:
        dr.arc((153,89,359,295),33,329,fill=cyan,width=25)
        dr.line([(173,218),(218,188),(254,205),(306,180),(340,190)],fill=white,width=13)
        dr.text((256,345),"COASTLINE",font=f,fill=white,anchor="mm")
    return np.array(im).astype(np.float32)

front_badge=badge(False);back_badge=badge(True)
pos,uv,norm,tris=mesh_data("Tee")
uv=uv*np.array([W-1,H-1])
for tri in tris:
    # Use UV-space barycentric interpolation. Restrict projected emblems to front / back torso.
    P=pos[tri];N=norm[tri];U=uv[tri]
    if max(abs(P[:,0]))>.42:continue
    x0,y0=np.floor(U.min(0)).astype(int);x1,y1=np.ceil(U.max(0)).astype(int)
    x0,y0=max(0,x0),max(0,y0);x1,y1=min(W-1,x1),min(H-1,y1)
    if x1<x0 or y1<y0:continue
    a=U[0];b=U[1]-a;c=U[2]-a;den=b[0]*c[1]-b[1]*c[0]
    if abs(den)<1e-7:continue
    yy,xx=np.mgrid[y0:y1+1,x0:x1+1]
    dx=xx+.5-a[0];dy=yy+.5-a[1]
    w1=(dx*c[1]-dy*c[0])/den;w2=(b[0]*dy-b[1]*dx)/den;w0=1-w1-w2
    inside=(w0>=-.003)&(w1>=-.003)&(w2>=-.003)
    if not inside.any():continue
    weights=np.stack([w0[inside],w1[inside],w2[inside]],axis=1)
    q=weights@P;n=weights@N
    ys=yy[inside];xs=xx[inside]
    # Thin sleeve-edge teal detail to distinguish the main character from passers-by.
    sleeve=(abs(q[:,0])>.31)&(abs(q[:,0])<.337)&(q[:,1]>1.34)
    if sleeve.any():pix[ys[sleeve],xs[sleeve]]=np.clip(np.array([64,143,137])[None,:]+(lum[ys[sleeve],xs[sleeve]]-75)[:,None]*.45,0,255)
    for rear,graphic,xc,yc,extent in [(False,front_badge,0.0,1.34,.245),(True,back_badge,0.0,1.29,.31)]:
        sel=(n[:,2]<-.60 if rear else n[:,2]>.60)&(q[:,2]<-.035 if rear else q[:,2]>.035)&(np.abs(q[:,0]-xc)<extent*.5)&(np.abs(q[:,1]-yc)<extent*.5)
        if not sel.any():continue
        gxx=np.clip(((q[sel,0]-xc)/extent+.5)*511,0,511).astype(int)
        if rear:gxx=511-gxx
        gyy=np.clip((.5-(q[sel,1]-yc)/extent)*511,0,511).astype(int)
        val=graphic[gyy,gxx];alpha=val[:,3:4]/255.
        dst=pix[ys[sel],xs[sel]]
        vals=val[:,:3]*(.84+.16*np.clip(lum[ys[sel],xs[sel]]/75.,.5,1.5))[:,None]
        pix[ys[sel],xs[sel]]=dst*(1-alpha)+vals*alpha

replace_image(4,Image.fromarray(np.uint8(np.clip(pix,0,255)),"RGB"))

# Warm, natural medium skin; preserve all source texture landmarks and shading.
skin=np.array(load_image(0).convert("RGB")).astype(np.float32)
skin=skin*np.array([.92,.82,.74])+np.array([4,3,3])
replace_image(0,Image.fromarray(np.uint8(np.clip(skin,0,255)),"RGB"))
doc["asset"]["copyright"]=(doc["asset"].get("copyright","")+"; Coastline hero base-color customization; original author credits retained.").strip("; ")
while len(buf)%4:buf.append(0)
doc["buffers"][0]["byteLength"]=len(buf)
txt=json.dumps(doc,separators=(",",":")).encode()
while len(txt)%4:txt+=b" "
OUT.write_bytes(struct.pack("<4sII",b"glTF",2,12+8+len(txt)+8+len(buf))+struct.pack("<I4s",len(txt),b"JSON")+txt+struct.pack("<I4s",len(buf),b"BIN\0")+buf)
print("Hero GLB staged:",OUT.stat().st_size,"bytes")
