#!/usr/bin/env python3
"""Partition exact original exterior surface with interpolated UVs/normals.
No changes to closed silhouette or PBR maps; moving door is two-sided.
"""
import copy, json, math, struct
from prepare_animated_vehicles import read_chunks, ASSETS
from prepare_fleet_wheels import ASSET, BIKES

def read_float_attr(doc,blob,i):
    a=doc['accessors'][i]; v=doc['bufferViews'][a['bufferView']]
    n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
    assert a['componentType']==5126 and 'sparse' not in a
    f=struct.Struct('<'+'f'*n); off=v.get('byteOffset',0)+a.get('byteOffset',0)
    return [f.unpack_from(blob,off+j*v.get('byteStride',f.size)) for j in range(a['count'])]

def area(a,b,c):
    u=[b[k]-a[k] for k in range(3)]; v=[c[k]-a[k] for k in range(3)]
    return .5*math.sqrt(sum((u[(k+1)%3]*v[(k+2)%3]-u[(k+2)%3]*v[(k+1)%3])**2 for k in range(3)))

def rig(path,old):
    from prepare_animated_vehicles import accessor_values
    key=path.stem.removesuffix('_wheels'); bus='bus' in key
    if key in BIKES:return
    doc,blob=read_chunks(path.read_bytes()); body=doc['meshes'][0]['primitives'][0]
    attrs={k:read_float_attr(doc,blob,i) for k,i in body['attributes'].items()}
    P=attrs['POSITION']; I=[v[0] for v in accessor_values(doc,blob,body['indices'])]
    V=[P[i] for i in set(I)]; mn=[min(v[k] for v in V) for k in range(3)]; mx=[max(v[k] for v in V) for k in range(3)]; X,Y,Z=[mx[k]-mn[k] for k in range(3)]
    rear=.83 if bus else .53; front=.98 if bus else .70
    ylo=mn[1]+(.08 if bus else .22)*Y; yhi=mn[1]+(.68 if key=="indian_state_transport_bus" else .82 if bus else .90)*Y; zlo=mn[2]+rear*Z; zhi=mn[2]+front*Z
    if old:ylo=-.215; yhi=.286; zlo=-.16; zhi=.39
    side_threshold=.218 if old else min(abs(mn[0]),abs(mx[0]))*.58
    def divide(poly,axis,sign,cut):
        inside=[]; outside=[]
        if not poly:return inside,outside
        for a,b in zip(poly,poly[1:]+poly[:1]):
            da=sign*P[a][axis]-cut; db=sign*P[b][axis]-cut
            (inside if da>=0 else outside).append(a)
            if (da>=0)!=(db>=0):
                if abs(da)<1e-10:c=a
                elif abs(db)<1e-10:c=b
                else:
                    t=da/(da-db); c=len(P)
                    for vals in attrs.values():vals.append(tuple(x+(y-x)*t for x,y in zip(vals[a],vals[b])))
                if not inside or inside[-1]!=c:inside.append(c)
                if not outside or outside[-1]!=c:outside.append(c)
        return inside,outside
    def triang(poly,out):
        for j in range(1,len(poly)-1):
            t=[poly[0],poly[j],poly[j+1]]
            if area(*(P[i] for i in t))>1e-13:out.extend(t)
    groups={'Body':I}; hinges={}
    for name,side in ([('Door_R',1),('Door_L',-1)] if old else [('Door_R',1)]):
        planes=[(0,side,side_threshold),(1,1,ylo),(1,-1,-yhi),(2,1,zlo),(2,-1,-zhi)]
        kept=[]; panel=[]
        for k in range(0,len(groups['Body']),3):
            poly=groups['Body'][k:k+3]
            for axis,sign,cut in planes:
                poly,outside=divide(poly,axis,sign,cut)
                triang(outside,kept)
                if len(poly)<3:break
            triang(poly,panel)
        groups['Body']=kept; groups[name]=panel
        hinges[name]=[side*(.354 if old else max(abs(mn[0]),abs(mx[0]))*.9),(ylo+yhi)*.5,zhi]
        assert len(panel)>=30,key+' missing moving door'
        proj=sum(abs((P[panel[j+1]][1]-P[panel[j]][1])*(P[panel[j+2]][2]-P[panel[j]][2])-(P[panel[j+1]][2]-P[panel[j]][2])*(P[panel[j+2]][1]-P[panel[j]][1]))*.5 for j in range(0,len(panel),3))
        print('DOOR PANEL',key,name,'triangles',len(panel)//3,'side projected area',proj,flush=True)
        assert proj>.025,key+' panel too small to see'
    def mesh_area(ids):return sum(area(*(P[i] for i in ids[j:j+3])) for j in range(0,len(ids),3))
    original_area=mesh_area(I); split_area=sum(mesh_area(v) for v in groups.values())
    assert abs(original_area-split_area)<max(.00001,original_area*.0001),(key,original_area,split_area)
    def write(data,comp,fmt,typ,n,target):
        blob.extend(b'\0'*(-len(blob)%4)); offset=len(blob); f=struct.Struct('<'+fmt*n)
        for row in data:blob.extend(f.pack(*row))
        view=len(doc['bufferViews']);doc['bufferViews'].append({'buffer':0,'byteOffset':offset,'byteLength':len(blob)-offset,'target':target})
        accessor=len(doc['accessors']);doc['accessors'].append({'bufferView':view,'componentType':comp,'count':len(data),'type':typ})
        if target==34962 and typ=='VEC3':
            doc['accessors'][-1]['min']=[min(r[i] for r in data) for i in range(n)];doc['accessors'][-1]['max']=[max(r[i] for r in data) for i in range(n)]
        return accessor
    for name,ids in groups.items():
        used=list(dict.fromkeys(ids));remap={idx:i for i,idx in enumerate(used)}
        prim=copy.deepcopy(body);prim['attributes']={}
        for attr,values in attrs.items():
            n=len(values[0]);typ='SCALAR' if n==1 else 'VEC'+str(n)
            prim['attributes'][attr]=write([values[i] for i in used],5126,'f',typ,n,34962)
        prim['indices']=write([(remap[i],) for i in ids],5125,'I','SCALAR',1,34963)
        if name=='Body':doc['meshes'][0]['primitives'][0]=prim;continue
        mat=copy.deepcopy(doc['materials'][prim['material']]);mat['doubleSided']=True;prim['material']=len(doc['materials']);doc['materials'].append(mat)
        mesh=len(doc['meshes']);doc['meshes'].append({'name':name+'_OriginalPBR','primitives':[prim]})
        pivot=len(doc['nodes']);hinge=hinges[name];doc['nodes'] += [{'name':name,'translation':hinge,'children':[pivot+1]},{'name':name+'_OriginalSurface','translation':[-x for x in hinge],'mesh':mesh}]
        doc['scenes'][doc.get('scene',0)]['nodes'].append(pivot)
    blob.extend(b'\0'*(-len(blob)%4));doc['buffers'][0]['byteLength']=len(blob)
    js=json.dumps(doc,separators=(',',':')).encode();js+=b' '*(-len(js)%4)
    binary=struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(blob))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(blob),b'BIN\0')+bytes(blob)
    out=path.with_name(key+'_rigged.glb') if old else path
    out.write_bytes(binary);read_chunks(out.read_bytes());print('CLIPPED DOOR PASS',key,original_area,split_area,flush=True)
if __name__=='__main__':
    for key in ('green_sedan','black_sedan'):rig(ASSETS/(key+'_wheels.glb'),True)
    for path in sorted(ASSET.glob('*_wheels.glb')):rig(path,False)
