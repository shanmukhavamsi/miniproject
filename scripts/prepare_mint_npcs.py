#!/usr/bin/env python3
"""CI pipeline: exact approved CC0 static Mint models to local animated GLBs.
No paid Mint animation download, auth token, subscriptions or external generator.
Vinish.Dev man-in-hoodie GLB (CC BY 4.0) supplies the 3 local animation tracks.
"""
from pathlib import Path
import os,json,hashlib,time,urllib.request,concurrent.futures
import rig_mint_npcs as rig
HERE=Path(__file__).resolve().parent
ROOT=HERE.parent
MANIFEST=HERE/'mint_npc_manifest.json'
TMP=Path(os.environ.get('MINT_NPC_RAW_DIR','/tmp/coast_mint_npcs_raw'))
OUT=ROOT/'assets'/'npcs'
REFERENCE={
 'filename':'reference_animation.glb',
 'url':'https://vinish-models.pages.dev/casual-people/man-in-hoodie.glb',
 'license':'CC BY 4.0',
 'source':'https://vinish.dev/free-3d-models/casual-people',
 'sha256':'74931b00f1e4b8d2ca254f80bc031059c39eb6f69015c3b87859d10616576833'
}
def verify(path,sha):
 return path.is_file() and hashlib.sha256(path.read_bytes()).hexdigest()==sha
def fetch(filename,url,sha):
 path=TMP/filename
 if verify(path,sha):return path
 for attempt in range(4):
  try:
   req=urllib.request.Request(url,headers={'User-Agent':'Mozilla/5.0 Coastline City CC0 asset download'})
   data=urllib.request.urlopen(req,timeout=75).read()
   if hashlib.sha256(data).hexdigest()!=sha:
    raise ValueError(f'Approved source SHA256 mismatch: {filename}')
   if data[:4]!=b'glTF':raise ValueError('not GLB')
   path.write_bytes(data)
   return path
  except Exception as ex:
   print('RETRY exact approved asset',filename,str(ex),flush=True);time.sleep(attempt+1)
 raise RuntimeError('Approved asset unavailable or changed: '+filename)
def main():
 items=json.loads(MANIFEST.read_text())
 if len(items)!=15 or len({x['slug'] for x in items})!=15:
  raise RuntimeError('Manifest must contain exactly 15 approved distinct models')
 TMP.mkdir(parents=True,exist_ok=True);OUT.mkdir(parents=True,exist_ok=True)
 with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
  list(pool.map(lambda row:fetch(row['slug']+'.glb',row['url'],row['sha256']),items))
 ref=fetch(REFERENCE['filename'],REFERENCE['url'],REFERENCE['sha256'])
 rig.ROOT=TMP;rig.SRC=TMP;rig.OUT=OUT;rig.REF=ref;rig.M=MANIFEST
 anim=rig.ref_motion();results=[rig.rig(row,anim) for row in items]
 for row in results:
  if row['bones']!=17 or row['weight_sum_error']>1e-5:raise RuntimeError('Skin validation failed: '+str(row))
  # Fail if generation regresses beyond the measured approved rig envelope.
  # All 3 clips are evaluated on every sampled frame before APK export.
  for clip,max_stretch,max_fraction in [('Idle',2.5,.012),('Walk',4.1,.025),('Run',5.8,.038)]:
   result=row['motion_report'][clip]
   if result['ground_error_m']>.002 or result['max_p995_edge_stretch']>max_stretch or result['max_edges_gt2x_fraction']>max_fraction or result['limb_motion_m']<.003:
    raise RuntimeError('Animation deformation/grounding QC failed '+row['slug']+' '+clip+' '+str(result))
 (OUT/'NPC_RIG_VERIFICATION.json').write_text(json.dumps(results,indent=2)+'\n')
 (OUT/'CREDITS.txt').write_text(
  'Coastline City HD approved NPC geometry: Mint.gg free static CC0 1.0 Universal GLBs.\n'+
  '\n'.join(f"{row['slug']}: {row['source']} (CC0)" for row in items)+
  '\n\nIdle, Walk and Run source: "Man in Hoodie" by vinish.dev; CC BY 4.0\n'+
  REFERENCE['source']+'\nhttps://creativecommons.org/licenses/by/4.0/\n'+
  'Animations were retargeted to individualized rigs, with skinning, pose and foot grounding modifications.\n'
 )
 print('MINT NPC GENERATION PASSED: 15 approved CC0 skins and local retargeted animations')
if __name__=='__main__':main()
