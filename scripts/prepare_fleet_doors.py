#!/usr/bin/env python3
"""Add hinges to the approved fleet by partitioning original textured triangles."""
import json, struct
from prepare_animated_vehicles import read_chunks, accessor_values
from prepare_fleet_wheels import ASSET, BIKES

def rig(path):
    key=path.stem.removesuffix('_wheels')
    if key in BIKES:return
    doc,blob=read_chunks(path.read_bytes())
    body=doc['meshes'][0]['primitives'][0]
    P=accessor_values(doc,blob,body['attributes']['POSITION'])
    I=[v[0] for v in accessor_values(doc,blob,body['indices'])]
    vs=[P[i] for i in set(I)]
    mn=[min(v[k] for v in vs) for k in range(3)]
    mx=[max(v[k] for v in vs) for k in range(3)]
    X,Y,Z=[mx[k]-mn[k] for k in range(3)]
    bus='bus' in key
    picked={'Body': [], 'Door_R': []}
    front_fraction=.94 if bus else .64
    rear_fraction=.66 if bus else .38
    hinge=[mx[0]-.08*X,mn[1]+.42*Y,mn[2]+front_fraction*Z]
    for k in range(0,len(I),3):
        tri=I[k:k+3]
        V=[P[i] for i in tri]
        near=all(x>mn[0]+.76*X and mn[1]+.17*Y<y<mn[1]+.88*Y and mn[2]+rear_fraction*Z<z<mn[2]+front_fraction*Z for x,y,z in V)
        picked['Door_R' if near else 'Body'].extend(tri)
    if len(picked['Door_R'])<30 or len(picked['Body'])<300 or sum(map(len,picked.values()))!=len(I):
        raise RuntimeError('Cannot extract a credible door panel: '+key)
    def index_buffer(ids):
        blob.extend(b'\0'*(-len(blob)%4)); offset=len(blob)
        blob.extend(struct.pack('<'+'I'*len(ids),*ids))
        view=len(doc['bufferViews']); doc['bufferViews'].append({'buffer':0,'byteOffset':offset,'byteLength':len(ids)*4,'target':34963})
        index=len(doc['accessors']); doc['accessors'].append({'bufferView':view,'componentType':5125,'count':len(ids),'type':'SCALAR'})
        return index
    door=dict(body); body['indices']=index_buffer(picked['Body']); door['indices']=index_buffer(picked['Door_R'])
    mesh=len(doc['meshes']); doc['meshes'].append({'name':'Door_R_OriginalPBR','primitives':[door]})
    pivot=len(doc['nodes']); doc['nodes'] += [{'name':'Door_R','translation':hinge,'children':[pivot+1]},{'name':'Door_R_OriginalSurface','translation':[-v for v in hinge],'mesh':mesh}]
    doc['scenes'][doc.get('scene',0)]['nodes'].append(pivot)
    blob.extend(b'\0'*(-len(blob)%4)); doc['buffers'][0]['byteLength']=len(blob)
    doc.setdefault('extras',{})['door_approximation']='Original textured triangle partition, visually verify against source'
    js=json.dumps(doc,separators=(',',':')).encode(); js+=b' '*(-len(js)%4)
    result=struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(blob))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(blob),b'BIN\0')+bytes(blob)
    path.write_bytes(result); verified,_=read_chunks(result)
    assert verified['nodes'][pivot]['name']=='Door_R'
    print('FLEET DOOR RIG PASS',key,len(picked['Door_R'])//3)
if __name__=='__main__':
    for path in sorted(ASSET.glob('*_wheels.glb')):rig(path)
