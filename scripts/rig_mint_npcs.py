#!/usr/bin/env python3
"""Fit CC0 Mint static meshes with individualized anatomical 17-bone skins.
Retarget CC BY 4.0 Vinish Idle/Walk/Run local rotations to new bind directions.
Original PBR texture/material/normal/UV/index data preserved; positions only
uniformly normalized to human metres and grounded. No paid animation assets.
"""
import json,struct,math,pathlib,hashlib, argparse
import numpy as np
from scipy.spatial.transform import Rotation as R, Slerp
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
ROOT=pathlib.Path(__file__).resolve().parent
SRC=pathlib.Path('/tmp/coast_v10_mint_npcs/assets')
OUT=ROOT/'rigged'
REF=ROOT/'reference_animation.glb'
M=ROOT/'manifest.json'
NAMES=['Hips','Spine','Chest','Neck','Head','UpperArm_L','LowerArm_L','Hand_L','UpperArm_R','LowerArm_R','Hand_R','UpperLeg_L','LowerLeg_L','Foot_L','UpperLeg_R','LowerLeg_R','Foot_R']
PARENTS=[-1,0,1,2,3,2,5,6,2,8,9,0,11,12,0,14,15]
TRACK_CHILD={0:1,1:2,2:3,3:4,5:6,6:7,8:9,9:10,11:12,12:13,14:15,15:16}

# Fits measured from the approved front/side vertex projections at 1.8m:
# shoulder x/y, elbow x/y, wrist x/y, hip x/y, knee x/y, ankle x/y,
# central waist half-width and natural standing height. Side Z fitted
# from actual vertex samples at each location, and bent leg manually specified.
FIT={
'a-pose-male-character':(.205,1.405,.322,1.165,.420,.910,.102,.91,.116,.48,.154,.095,.185,1.79),
'realistic-female-character':(.168,1.415,.253,1.175,.329,.940,.104,.96,.126,.51,.152,.105,.162,1.66),
'man-in-casual-clothes':(.205,1.407,.271,1.153,.310,.875,.105,.91,.129,.50,.154,.09,.187,1.78),
'man-in-denim-jacket':(.185,1.412,.255,1.151,.267,.855,.105,.94,.132,.49,.151,.092,.185,1.80),
'woman-in-casual-clothes':(.173,1.420,.238,1.185,.309,.915,.107,.96,.131,.49,.151,.095,.165,1.67),
'construction-worker-character':(.201,1.400,.270,1.151,.305,.922,.117,.94,.144,.50,.183,.10,.192,1.81),
'realistic-old-man':(.190,1.394,.285,1.151,.334,.884,.113,.93,.141,.49,.172,.098,.201,1.72),
'elderly-black-man':(.179,1.414,.259,1.173,.309,.913,.108,.94,.132,.50,.152,.095,.191,1.75),
'woman-with-ponytail':(.169,1.414,.245,1.158,.245,.881,.106,.96,.115,.49,.042,.095,.175,1.69),
'realistic-plus-size-woman':(.222,1.407,.325,1.170,.365,.877,.140,.94,.142,.49,.163,.092,.273,1.67),
'realistic-young-indian-woman':(.187,1.405,.251,1.145,.277,.874,.102,.94,.116,.49,.128,.095,.182,1.67),
'man-in-varsity-jacket':(.187,1.409,.258,1.152,.287,.885,.106,.94,.128,.50,.152,.09,.191,1.79),
'man-in-shorts':(.202,1.405,.257,1.157,.290,.876,.103,.92,.125,.50,.152,.093,.180,1.77),
'female-athlete-character':(.173,1.425,.238,1.176,.290,.859,.102,.94,.127,.50,.174,.09,.153,1.69),
'man-wearing-glasses':(.187,1.407,.253,1.151,.267,.871,.106,.94,.133,.50,.152,.094,.181,1.80)
}
def read(path):
 b=path.read_bytes();n=struct.unpack_from('<I',b,12)[0];d=json.loads(b[20:20+n]);return d,bytearray(b[28+n:])
def values(d,b,i):
 a=d['accessors'][i];v=d['bufferViews'][a['bufferView']];dt={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']];num={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']];ofs=v.get('byteOffset',0)+a.get('byteOffset',0);stride=v.get('byteStride',np.dtype(dt).itemsize*num)
 return np.ndarray((a['count'],num),dtype=dt,buffer=b,offset=ofs,strides=(stride,np.dtype(dt).itemsize)).copy()
def write(d,b,arr,kind,comp,target=None,bounds=False):
 arr=np.ascontiguousarray(arr);b.extend(b'\0'*(-len(b)%4));off=len(b);b.extend(arr.tobytes())
 view={'buffer':0,'byteOffset':off,'byteLength':arr.nbytes}
 if target:view['target']=target
 vi=len(d['bufferViews']);d['bufferViews'].append(view);a={'bufferView':vi,'componentType':comp,'count':len(arr),'type':kind}
 if bounds:
  a['min']=np.min(arr,axis=0).reshape(-1).astype(float).tolist();a['max']=np.max(arr,axis=0).reshape(-1).astype(float).tolist()
 i=len(d['accessors']);d['accessors'].append(a);return i
def smooth(a,b,x):
 t=np.clip((x-a)/np.maximum(b-a,1e-6),0,1);return t*t*(3-2*t)
def median_z(p,x,y,window=.045,preferred=None):
 dist=((p[:,0]-x)/window)**2+((p[:,1]-y)/window)**2
 ids=np.argsort(dist)[:min(60,len(p))]
 if preferred is not None:
  ids=ids[np.argsort(abs(p[ids,2]-preferred))[:max(12,len(ids)//2)]]
 return float(np.median(p[ids,2]))
def fit_landmarks(p,slug):
 sx,sy,ex,ey,wx,wy,hx,hy,kx,ky,ax,ay,waist,height=FIT[slug]
 J=np.zeros((17,3))
 # Coordinates are normalized to 1.8m before skin, then scaled to profile height.
 # Spine and neck centers track measured sagittal shape.
 for idx,y in [(0,hy+.04),(1,1.06),(2,1.27),(3,1.51),(4,1.61)]:
  J[idx]=[0,y,median_z(p,0,y,.05)]
 # Chin/head pivot should stay close to cranium instead of beard/neck.
 if slug=='realistic-old-man':J[3,2]=.045;J[4,2]=.06
 for side,ids in [(1,[5,6,7,11,12,13]),(-1,[8,9,10,14,15,16])]:
  for idx,x,y,z in zip(ids,[sx,ex,wx,hx,kx,ax],[sy,ey,wy,hy,ky,ay],[-.025,-.045,-.018,-.01,-.018,-.035]):
   J[idx]=[side*x,y,median_z(p,side*x,y,.045,z)]
 # Individual static pose: source left (+X) leg bent backwards.
 if slug=='woman-with-ponytail':
  J[11]=[.105,.935,.052];J[12]=[.108,.54,.070];J[13]=[.085,.177,-.225]
  J[14]=[-.106,.935,.035];J[15]=[-.082,.490,.018];J[16]=[-.052,.097,.002]
 return J,waist,height
def nearest_segment(p,a,b):
 v=b-a;l=np.sum(v*v);t=np.sum((p-a)*v,axis=1)/max(l,1e-9);q=a+np.clip(t,0,1)[:,None]*v
 return np.sum((p-q)**2,axis=1),t
def blend_limb(p,J,a,b,c,terminal_extent):
 # Distances distinguish curved legs and bent static pose; joint weights
 # are based on distance *along* chain rather than an arbitrary y-plane.
 d1,t1=nearest_segment(p,J[a],J[b]);d2,t2=nearest_segment(p,J[b],J[c]);D=np.minimum(d1,d2)
 l1=np.linalg.norm(J[a]-J[b]);l2=np.linalg.norm(J[b]-J[c])
 chain=np.where(d1<d2,np.clip(t1,0,1)*l1,l1+np.clip(t2,0,1)*l2)
 distal=(p-J[c])@(J[c]-J[b])/max(l2,1e-6)
 chain=np.where((t2>1)&(d2<=d1),l1+l2+np.maximum(distal,0),chain)
 w1=1-smooth(l1-.07,l1+.07,chain);w3=smooth(l1+l2-.055,l1+l2+.035,chain)
 w2=np.maximum(0,1-w1-w3)
 return D,chain,np.stack([w1,w2,w3],axis=1)
def ownership(p,indices,slug):
 # Weld coincident UV seams, then use actual disconnected surface below
 # anatomical cuts. Distal arms are separate even on close-fitting coats.
 quant=np.round(p*100000).astype(np.int64)
 _,first,inv=np.unique(quant,axis=0,return_index=True,return_inverse=True)
 u=p[first];tri=inv[indices].reshape(-1,3)
 edges=np.concatenate([tri[:,[0,1]],tri[:,[1,2]],tri[:,[2,0]]])
 edges=np.concatenate([edges,edges[:,::-1]])
 def labels(cut):
  e=edges[(u[edges[:,0],1]<cut)&(u[edges[:,1],1]<cut)]
  A=coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(u),len(u))).tocsr()
  _,lab=connected_components(A,directed=False)
  ids,counts=np.unique(lab[u[:,1]<cut],return_counts=True)
  comps=[]
  for idx,n in zip(ids,counts):
   if n<100:continue
   q=u[lab==idx];comps.append((idx,n,q[:,0].mean(),q[:,1].min()))
  return lab,comps
 hand=np.zeros(len(u),dtype=int);arm_cut=0.0
 for cut in (1.12,1.05,.98,.92,.86):
  lab,comps=labels(cut)
  l=[c for c in comps if c[2]>.15 and c[3]>.60]
  r=[c for c in comps if c[2]<-.15 and c[3]>.60]
  if l and r:
   hand[lab==max(l,key=lambda x:x[1])[0]]=1
   hand[lab==max(r,key=lambda x:x[1])[0]]=-1
   arm_cut=cut;break
 legs=np.zeros(len(u),dtype=int);leg_cut=0.0
 # Separate real left/right legs below the crotch; critical for posed #09.
 for cut in (.77,.72,.66):
  lab,comps=labels(cut)
  l=[c for c in comps if c[2]>.025 and c[3]<.30]
  r=[c for c in comps if c[2]<-.025 and c[3]<.30]
  if l and r:
   legs[lab==max(l,key=lambda x:x[1])[0]]=1
   legs[lab==max(r,key=lambda x:x[1])[0]]=-1
   leg_cut=cut;break
 return inv,edges,hand[inv],arm_cut,legs[inv],leg_cut

def skin_weights(p,J,waist,slug,indices):
 y=p[:,1];x=p[:,0];z=p[:,2];absx=abs(x);W=np.zeros((len(p),17))
 inv,edges,hand_owner,arm_cut,leg_owner,leg_cut=ownership(p,indices,slug)
 # Pelvis, spine, chest, neck/head, with broad smooth joint transitions.
 hips=1-smooth(.91,1.13,y);chest=smooth(1.13,1.34,y);neck=smooth(1.45,1.57,y);head=smooth(1.53,1.60,y)
 W[:,0]=hips;W[:,1]=(1-hips)*(1-chest);W[:,2]=(1-hips)*chest*(1-neck);W[:,3]=neck*(1-head);W[:,4]=head
 W[:,:5]/=np.maximum(W[:,:5].sum(axis=1,keepdims=True),1e-9)
 if slug=='woman-with-ponytail':
  # The long rear ponytail follows the head, not the shoulder/torso.
  hair=(z<-.125)&(y>1.39)&(absx<.15)
  W[hair,:]=0;W[hair,4]=1
 # Legs override torso below hip; soft blend at pelvis.
 for side,(a,b,c) in [(1,(11,12,13)),(-1,(14,15,16))]:
  d,along,w=blend_limb(p,J,a,b,c,.12)
  # Side selection, preserving feet whose x approaches the body's median.
  side_mix=smooth(.72,.86,y)
  select=(1-side_mix)*(x*side>=0)+side_mix*smooth(-.04,.045,x*side)
  amount=(1-smooth(J[a,1]-.15,J[a,1]+.015,y))*select
  if slug=='woman-with-ponytail':
   dl,_=nearest_segment(p,J[a],J[b]);dd,_=nearest_segment(p,J[b],J[c])
   other=14 if a==11 else 11
   od1,_=nearest_segment(p,J[other],J[other+1]);od2,_=nearest_segment(p,J[other+1],J[other+2])
   # Use 3D separation in overlapping walking stance.
   diff=np.minimum(od1,od2)-np.minimum(dl,dd)
   blend=smooth(.72,.86,y)
   amount=(1-smooth(.77,.95,y))*((1-blend)*(diff>=0)+blend*smooth(-.007,.007,diff))
  if leg_cut>0:
   own_mix=(1-smooth(leg_cut-.06,leg_cut,y))*(leg_owner!=0)
   amount=amount*(1-own_mix)+own_mix*(leg_owner==side)
  # Shoes need to follow the ankles rigidly, including the elevated shoe.
  terminal=(y<J[c,1]+.035)&(y<.27)
  w[terminal]=[0,0,1]
  W*=(1-amount)[:,None];W[:,[a,b,c]]+=w*amount[:,None]
 # Long loose tops retain pelvis weighting instead of dragging a thigh.
 if slug in ('realistic-plus-size-woman','realistic-young-indian-woman'):
  hem=.71 if slug=='realistic-plus-size-woman' else .79
  width=.31 if slug=='realistic-plus-size-woman' else .22
  body=smooth(hem-.04,hem+.015,y)*(1-smooth(.94,1.06,y))*(1-smooth(width-.015,width+.015,absx))
  body*=hand_owner==0
  W*=(1-body)[:,None];W[:,0]+=body
 # Arms: fitted skeleton x-envelope and torso half-width separates sleeves
 # and palms from chest/thigh surfaces, especially for narrow A/neutral poses.
 for side,(a,b,c) in [(1,(5,6,7)),(-1,(8,9,10))]:
  d,along,w=blend_limb(p,J,a,b,c,.10)
  armx=np.interp(y,[J[c,1],J[b,1],J[a,1]],[abs(J[c,0]),abs(J[b,0]),abs(J[a,0])])
  # Figure-specific torso width at waist/hip; narrow around shoulder joint.
  bodywidth=waist*(1-.20*smooth(1.20,1.48,y))
  border=(armx+bodywidth)*.5
  eligible=smooth(J[c,1]-.245,J[c,1]-.195,y)*(1-smooth(J[a,1]+.05,J[a,1]+.13,y))
  amount=smooth(border-.023,border+.023,x*side)*eligible
  # A shoulder vertex shares chest and upper arm; near hand cleanly isolates.
  amount*=smooth(-.01,.075,along)
  # Exclude hair and extreme head area.
  amount*=1-smooth(1.47,1.54,y)
  if arm_cut>0:
   part=1-smooth(arm_cut-.055,arm_cut,y)
   # Only actual lower-arm/hand components own the distal skin; body/leg
   # components do not pick up arm weights by proximity.
   amount=amount*(1-part)+part*(hand_owner==side)
   hand=(hand_owner==side)&(y<J[c,1]-.018)
   w[hand]=[0,0,1]
  if slug=='woman-with-ponytail': amount[(z<-.125)&(y>1.39)&(absx<.15)]=0
  W*=(1-amount)[:,None];W[:,[a,b,c]]+=w*amount[:,None]
 # Smooth original topology, welding only genuinely equal surface vertices
 # (UV seams). Never use unconstrained world-nearest weights across limbs.
 quant=np.round(p*100000).astype(np.int64)
 _,inv=np.unique(quant,axis=0,return_inverse=True)
 n=inv.max()+1
 sums=np.zeros((n,17));counts=np.zeros(n);np.add.at(sums,inv,W);np.add.at(counts,inv,1)
 base=sums/np.maximum(counts[:,None],1)
 tri=inv[indices].reshape(-1,3)
 edges=np.concatenate([tri[:,[0,1]],tri[:,[1,2]],tri[:,[2,0]]]);edges=np.concatenate([edges,edges[:,::-1]]);edges=edges[edges[:,0]!=edges[:,1]]
 A=coo_matrix((np.ones(len(edges)),(edges[:,0],edges[:,1])),shape=(n,n)).tocsr();A.data[:]=1
 degree=np.asarray(A.sum(axis=1)).ravel();sm=base.copy()
 for _ in range(12):
  avg=(A@sm)/np.maximum(degree[:,None],1)
  sm=.22*base+.25*sm+.53*avg
 W=sm[inv]
 for side,c in [(1,7),(-1,10)]:
  rigid=(hand_owner==side)*(1-smooth(J[c,1]-.045,J[c,1]-.012,y))
  W*=(1-rigid)[:,None];W[:,c]+=rigid
 # Exact top 4 influences, no zero-sum or negative skin weights.
 best=np.argsort(-W,axis=1)[:,:4];weights=np.take_along_axis(W,best,axis=1)
 weights/=np.maximum(weights.sum(axis=1,keepdims=True),1e-9)
 return best.astype('<u2'),weights.astype('<f4')
def quat_align(a,b):
 a=a/np.linalg.norm(a);b=b/np.linalg.norm(b);dot=np.clip(np.dot(a,b),-1,1)
 if dot>.999999:return R.identity()
 if dot<-.999999:
  axis=np.cross(a,[1,0,0]);axis=axis if np.linalg.norm(axis)>.001 else np.cross(a,[0,1,0]);return R.from_rotvec(axis/np.linalg.norm(axis)*np.pi)
 axis=np.cross(a,b);return R.from_rotvec(axis/np.linalg.norm(axis)*math.acos(dot))
def ref_motion():
 d,b=read(REF);joints=d['skins'][0]['joints'];trans=np.array([d['nodes'][i].get('translation',[0,0,0]) for i in joints]);names=[d['nodes'][i]['name'] for i in joints];assert names==NAMES
 J=trans.copy()
 for i,parent in enumerate(PARENTS):
  if parent>=0:J[i]+=J[parent]
 clips={}
 for clip in d['animations']:
  names_=clip['name'];raw={}
  duration=max(float(values(d,b,s['input']).max()) for s in clip['samplers'])
  times=np.linspace(0,duration,max(3,round(duration*24)+1))
  local=np.zeros((len(times),17,4));local[:,:,3]=1
  for channel in clip['channels']:
   if channel['target']['path']!='rotation':continue
   bone=joints.index(channel['target']['node']);s=clip['samplers'][channel['sampler']]
   t=values(d,b,s['input']).ravel();q=values(d,b,s['output'])
   local[:,bone]=Slerp(t,R.from_quat(q))(np.clip(times,t[0],t[-1])).as_quat()
  glob=[]
  for t in range(len(times)):
   row=[]
   for i,parent in enumerate(PARENTS):
    q=R.from_quat(local[t,i]);row.append(q if parent<0 else row[parent]*q)
   glob.append(row)
  clips[names_]=(times,glob)
 return J,clips
def deform(p,J,parents,global_r,joints,weights,hip_offset=0):
 pos=J.copy();rot=np.stack([r.as_matrix() for r in global_r])
 for i,parent in enumerate(parents):
  if parent>=0:pos[i]=pos[parent]+rot[parent]@(J[i]-J[parent])
 pos[:,1]+=hip_offset
 out=np.zeros_like(p)
 for w in range(4):
  ids=joints[:,w]
  out+=weights[:,w,None]*(np.einsum('nij,nj->ni',rot[ids],p-J[ids])+pos[ids])
 return out,pos
def rig(item,reference):
 slug=item['slug'];path=SRC/(slug+'.glb');d,b=read(path);pr=d['meshes'][0]['primitives'][0]
 assert len(d['meshes'])==1 and len(d['meshes'][0]['primitives'])==1 and not d.get('skins')
 P=values(d,b,pr['attributes']['POSITION']).astype(float);I=values(d,b,pr['indices']).ravel();P[:,1]-=P[:,1].min();P*=1.8/P[:,1].max()
 J,waist,height=fit_landmarks(P,slug);joints,weights=skin_weights(P,J,waist,slug,I)
 P*=height/1.8;J*=height/1.8
 pos_idx=write(d,b,P.astype('<f4'),'VEC3',5126,34962,True);pr['attributes']['POSITION']=pos_idx
 pr['attributes']['JOINTS_0']=write(d,b,joints,'VEC4',5123,34962)
 pr['attributes']['WEIGHTS_0']=write(d,b,weights,'VEC4',5126,34962)
 root=len(d['nodes']);nodes=[]
 for i,name in enumerate(NAMES):
  translation=J[i] if PARENTS[i]<0 else J[i]-J[PARENTS[i]]
  n={'name':name,'translation':translation.tolist()}
  kids=[root+k for k,pa in enumerate(PARENTS) if pa==i]
  if kids:n['children']=kids
  nodes.append(n)
 d['nodes'].extend(nodes)
 skin=[]
 for v in J:
  m=np.eye(4);m[:3,3]=-v;skin.append(m.T.ravel())
 inv=write(d,b,np.array(skin,dtype='<f4'),'MAT4',5126)
 d['skins']=[{'name':'Coastline17','joints':[root+i for i in range(17)],'skeleton':root,'inverseBindMatrices':inv}]
 meshnode=next(n for n in d['nodes'][:root] if 'mesh' in n);meshnode['skin']=0
 d['scenes'][d.get('scene',0)]['nodes'].append(root)
 Jref,clips=reference
 # Correct static bind limb directions to canonical reference rest directions.
 align=[R.identity() for _ in NAMES]
 for i,k in TRACK_CHILD.items():
  if i in (5,6,8,9,11,12,14,15):
   align[i]=quat_align(J[k]-J[i],Jref[k]-Jref[i])
 align[7]=align[6];align[10]=align[9]
 if slug=='woman-with-ponytail':
  align[13]=quat_align(np.array([0,-.11,.07]),np.array([0,-.02,.12]))
 # All terminal hand/foot rotations retain source canonical orientation;
 # fingers are static authored geometry, no unnatural extra bones.
 d['animations']=[];report={}
 # Skin validation on ALL animation frames; adjust root Y to grounded shoes.
 feet_mask=(np.isin(joints,[13,16])& (weights>.20)).any(axis=1)
 if feet_mask.sum()<30:raise RuntimeError(slug+' insufficient foot weighted vertices')
 edges=I.reshape(-1,3);pairs=np.concatenate([edges[:,[0,1]],edges[:,[1,2]],edges[:,[2,0]]])
 baseline=np.linalg.norm(P[pairs[:,0]]-P[pairs[:,1]],axis=1);edge_ok=baseline>.003
 pair=pairs[edge_ok];base=baseline[edge_ok]
 for name,(times,ref_frames) in clips.items():
  rot=np.empty((len(times),17,4),dtype='<f4');hips=np.empty((len(times),3),dtype='<f4')
  stretches=[];max_ground=0.;max_root=0.;limb_motion=[]
  for frame,source in enumerate(ref_frames):
   desired=[source[i]*align[i] for i in range(17)]
   for i,parent in enumerate(PARENTS):
    q=desired[i] if parent<0 else desired[parent].inv()*desired[i]
    q=q.as_quat()
    if frame>0 and np.dot(q,rot[frame-1,i])<0:q=-q
    rot[frame,i]=q
   dp,bonepos=deform(P,J,PARENTS,desired,joints,weights)
   ground=float(dp[feet_mask,1].min());offset=-ground
   hips[frame]=J[0]+[0,offset,0]
   max_root=max(max_root,abs(offset));max_ground=max(max_ground,abs(float(dp[feet_mask,1].min()+offset)))
   scaled=np.linalg.norm(dp[pair[:,0]]-dp[pair[:,1]],axis=1)/base
   stretches.append([np.percentile(scaled,99.5),np.mean(scaled>2.0)])
   limb_motion.append(bonepos[[7,10,13,16]])
  # Set animation interpolation, target position tracks ground.
  ti=write(d,b,times.astype('<f4').reshape(-1,1),'SCALAR',5126,bounds=True)
  s=[];c=[]
  for i in range(17):
   qi=write(d,b,rot[:,i,:].astype('<f4'),'VEC4',5126)
   c.append({'sampler':len(s),'target':{'node':root+i,'path':'rotation'}});s.append({'input':ti,'output':qi,'interpolation':'LINEAR'})
  tr=write(d,b,hips.astype('<f4'),'VEC3',5126);c.append({'sampler':len(s),'target':{'node':root,'path':'translation'}});s.append({'input':ti,'output':tr,'interpolation':'LINEAR'})
  d['animations'].append({'name':name,'samplers':s,'channels':c})
  spread=float(np.max(np.ptp(np.array(limb_motion),axis=0)))
  report[name]={'frames':len(times),'duration':float(times[-1]),'max_root_adjustment_m':max_root,'ground_error_m':max_ground,'max_p995_edge_stretch':float(max(v[0] for v in stretches)),'max_edges_gt2x_fraction':float(max(v[1] for v in stretches)),'limb_motion_m':spread}
  if max_root>.27 or not np.isfinite(rot).all() or spread<.003:raise RuntimeError(slug+' invalid '+name+str(report[name]))
 # Grounded skin and all original visual data retained.
 assert np.allclose(weights.sum(axis=1),1,atol=1e-6)
 assert np.all(joints<17)
 d.setdefault('extras',{})['rigging']='Coastline individualized 17-bone skin; CC BY 4.0 Vinish.Dev retargeted Idle/Walk/Run; Mint original CC0 geometry and maps'
 b.extend(b'\0'*(-len(b)%4));d['buffers'][0]['byteLength']=len(b)
 js=json.dumps(d,separators=(',',':')).encode();js+=b' '*(-len(js)%4)
 data=struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(b))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(b),b'BIN\0')+bytes(b)
 out=OUT/(slug+'.glb');out.write_bytes(data)
 result={'slug':slug,'height_m':height,'vertices':len(P),'triangles':len(I)//3,'bones':17,'weight_sum_error':float(np.max(abs(weights.sum(axis=1)-1))),'foot_vertices':int(feet_mask.sum()),'motion_report':report,'sha256':hashlib.sha256(data).hexdigest(),'source_sha256':item['sha256'],'landmarks':dict(zip(NAMES,J.tolist()))}
 print('RIGGED',slug,report,flush=True);return result
def main():
 parser=argparse.ArgumentParser();parser.add_argument('--only',nargs='*');args=parser.parse_args()
 OUT.mkdir(exist_ok=True);items=json.loads(M.read_text());ref=ref_motion();results=[]
 for item in items:
  if args.only and item['slug'] not in args.only:continue
  results.append(rig(item,ref))
 (ROOT/('qa_partial.json' if args.only else 'rigging_manifest.json')).write_text(json.dumps(results,indent=2))
 print('RIG PASS',len(results),flush=True)
if __name__=='__main__':main()
