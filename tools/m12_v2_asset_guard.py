"""M12 V2: source-locked art supplement. Does not mutate any V1 asset, profile or mechanic."""
from __future__ import annotations
import argparse,copy,io,json,math,struct,sys
from pathlib import Path
from m8_asset_guard import AssetGuardError,need,object_pairs,digest,png_dimensions
from m12_asset_guard import verify as original_registration

ROOT=Path(__file__).resolve().parents[1]
DESIGN="design/garden-guard/m12/"
OUT="tests/m12_forms_v2/"
DIR="game/"+OUT
SOURCE_LOCKS={"evolution-v2":"9450a147e9fab5a65fdb45dd53629b37270dc275cdb0d3aa98c8de5905220e7f",
              "fog-variants":"62bda97d016b39aede8bfa1a8029c7b93ca58266b87b13ed6d5f54994552390b"}
ACTORS={"corgi":("bigmouth",("bigmouth_bump","bigmouth_cover")),
        "mushroom":("mushroom",("mushroom_burst","mushroom_mat")),
        "spirit":("fog",("fog_corridor","fog_runner"))}
RESULT_SHA="991cf7efb12dd8c9c51532f558f1ec3b09e04158f7e007c44d75df00e67f5d0f" # owner references plus audited final motions
POSES={"idle":2,"attack":3,"hurt":2,"death":2}
EXTRAS={"m12_bite":3,"m12_paw":3,"m12_bump":2,"recover":2}

def read(root,rel):
 p=Path(rel)
 need(not p.is_absolute() and not p.drive and ".." not in p.parts and p.as_posix()==rel and "\\" not in rel,"unsafe relative path "+rel)
 base=Path(root).resolve(); f=base/p
 need(f.is_file() and not f.is_symlink() and f.resolve().is_relative_to(base),"missing or redirected "+rel)
 return f.read_bytes()

def source_index(root):
 d={}
 for section,want in SOURCE_LOCKS.items():
  base=DESIGN+section+"/"; raw=read(root,base+"sha256.txt")
  need(digest(raw)==want,"owner approval source index changed: "+section)
  for line in raw.decode("utf-8-sig").splitlines():
   h,name=line.split(None,1);d[base+name.strip()]=h
 return d

def protected_e0(root):
 import re
 game=Path(root)/"game"; catalog=json.loads(read(root,"game/data/art_library.json"))
 rows={}
 for actor in ("bigmouth","healer","fog","bell","mushroom","longneck","deepseek","claude"):
  if actor=="bigmouth":refs=["tests/m12_corgi/battle_default.png"]
  else:
   frames=catalog["actors"][actor]; need(frames.startswith("res://"),"E0 manifest path")
   ref=frames[6:]; text=read(root,"game/"+ref).decode("utf-8-sig")
   refs=[ref]+re.findall(r'path="res://([^"]+)"',text)
   override=catalog["battle_sheets"].get(actor,{})
   if override:refs.append(catalog['textures'][override['sheet']][6:])
  rows[actor]={p:digest(read(root,"game/"+p)) for p in sorted(set(refs))}
 return rows

E0_SHA="d9fa7968df47b57175db949b0e546c4726a959f16c574bdadd335f6d1a25aff8"

def expected(source,actor,route,tier):
 stem=f"{route}_{tier}"
 section="fog-variants" if actor=="fog" else "evolution-v2"
 pre="spirit_" if actor=="fog" else ""
 base=DESIGN+section+"/"
 return {"approved_original":base+"originals/"+source+".png",
         "approved_portrait":base+"portraits/"+pre+stem+".png",
         "approved_sprite":base+"sprites/"+pre+stem+".png"}

def _deep_validate(sheet_bytes, approved, n, key, pose, form, old_clip=None):
 # Pillow is needed only by the authoring/offline pixel audit, not by either player launcher.
 from PIL import Image
 sheet=Image.open(io.BytesIO(sheet_bytes)).convert("RGBA")
 frames=[sheet.crop((128*i,0,128*(i+1),128)) for i in range(n)]
 ids=set()
 for f in frames:
  alpha=f.getchannel('A');counts=alpha.histogram()
  need(counts[0]>0 and sum(counts[32:])>60,key+'/'+pose+' empty or opaque-cell frame')
  ids.add(digest(f.tobytes()))
 need(len(ids)>=min(n,POSES.get(pose,EXTRAS.get(pose,2))),key+'/'+pose+' repeated static frames')
 if pose=="idle":
  official=Image.open(io.BytesIO(approved)).convert("RGBA")
  need(frames[0].tobytes()==official.tobytes(),key+" idle[0] != approved normalized sprite RGBA")
  threshold=official.getchannel('A').histogram()
  need(sum(threshold[128:])==form["idle_opaque_pixels"],key+" normalized body area mismatch")
 if old_clip:
  previous=Image.open(io.BytesIO(old_clip)).convert("RGBA")
  if previous.size==sheet.size:need(previous.tobytes()!=sheet.tobytes(),key+'/'+pose+' historical pixels reused')

def build(root=ROOT,deep=False):
 root=Path(root)
 locks=source_index(root); forms={};images={};seen=set();contrib={};authored={}
 previous=json.loads(read(root,"game/tests/m12_forms/manifest.json"),object_pairs_hook=object_pairs)["forms"]
 for src,(actor,routes) in ACTORS.items():
  crel=DIR+"contrib/"+src+".json";raw=read(root,crel);contrib[src]=digest(raw)
  items=json.loads(raw,object_pairs_hook=object_pairs)["forms"]
  need(set(items)=={f'{r}:{t}' for r in routes for t in (1,2)},"four exact route/stage identities required: "+src)
  for key,original in items.items():
   f=copy.deepcopy(original);route,s=key.split(':');tier=int(s);stem=f"{route}_{tier}"
   need((f.get("actor"),f.get("route"),f.get("tier"))==(actor,route,tier),key+" instance mismatch")
   need(f.get("cell")==[128,128] and f.get("foot")==52 and f.get("foot_anchor")==[64,116],key+" cell / foot mismatch")
   need(len(f.get("idle_alpha_bounds",[]))==4 and type(f.get("idle_opaque_pixels")) is int and f["idle_opaque_pixels"]>0,key+" no real body metrics")
   need(type(f.get("native_right")) is bool and isinstance(f.get("name"),str) and f["name"].strip(),key+" author must verify actual facing and approved label")
   for anchor in ('attack_origin','hit_anchor'):
    a=f.get(anchor);need(isinstance(a,list) and len(a)==2 and all(type(v) in (int,float) and 0<=v<=128 for v in a),key+' invalid '+anchor)
   mother=f.get('source_file','')
   need(type(mother) is str and mother.endswith('.png'),key+" missing motion-sheet provenance")
   if not mother.startswith(DESIGN):mother=DESIGN+mother
   mb=read(root,mother);mh=digest(mb)
   need(mb.startswith(b'\x89PNG\r\n\x1a\n') and mb[12:16]==b'IHDR' and len(mb)>32,key+" invalid authored PNG")
   need(f.get('source_sha256')==mh and list(struct.unpack('>2I',mb[16:24]))==f.get('source_size'),key+" authored animation source identity mismatch")
   if deep:
    from PIL import Image
    with Image.open(io.BytesIO(mb)) as image:image.verify()
   need(mh!=previous[key].get('source_sha256'),key+" old action sheet reused")
   files=expected(src,actor,route,tier);approved={}
   for field,path in files.items():
    if field in f:need(f[field]==path,key+" not owner-approved "+field)
    f[field]=path; h=locks[path]
    if field+"_sha256" in f:need(f[field+"_sha256"]==h,key+' incorrect signed input '+field)
    f[field+"_sha256"]=h;b=read(root,path);need(digest(b)==h,key+" approved input changed: "+path)
    approved[field]=b;authored[path]=h
   tex=f.get("portrait_texture","");need(isinstance(tex,str) and tex.startswith("res://"+OUT) and tex.endswith(".png"),key+" missing real HD portrait")
   path=tex[6:];b=read(root,"game/"+path);need(b==approved["approved_portrait"],key+" HD player card must use the exact approved original PNG")
   h=digest(b);need(path not in images and h not in seen,key+" duplicate portrait");seen.add(h);images[path]=h;f["portrait_texture_sha256"]=h
   clips=f.get("clips",{}); required={**POSES,**(EXTRAS if actor=="bigmouth" else {})}
   need(set(clips)==set(required),key+" must include every authored pose and no unbound pose")
   for pose,c in clips.items():
    n=c.get("frames");fps=c.get("fps");need(type(n) is int and required[pose]<=n<=32 and type(fps) in (float,int) and math.isfinite(fps) and .1<=fps<=60,key+'/'+pose+' frame or FPS mismatch')
    if "durations" in c:need(len(c["durations"])==n and all(type(x) in (float,int) and math.isfinite(x) and 0<x<=32 for x in c['durations']),key+'/'+pose+' bad frame duration')
    if 'native_right' in c:need(type(c['native_right']) is bool,key+'/'+pose+' invalid facing')
    path=OUT+f"{stem}_{pose}.png"
    need(c["path"]=="res://"+path,key+'/'+pose+' atlas path mismatch')
    b=read(root,"game/"+path);h=digest(b)
    need(c.get("sha256")==h and h not in seen,key+'/'+pose+' duplicate or changed atlas bytes')
    need(png_dimensions(b,path)==(128*n,128),key+'/'+pose+' incorrect strip/cell dimensions')
    old=previous[key]["clips"][pose];need(h!=old['sha256'],key+'/'+pose+' historical art reused')
    if deep:_deep_validate(b,approved['approved_sprite'],n,key,pose,f,read(root,"game/"+old["path"][6:]))
    images[path]=h;seen.add(h)
   forms[key]=f
 actual={p.relative_to(root/'game').as_posix() for p in (root/DIR).rglob('*.png')}
 need(actual==set(images),"V2 runtime PNG files differ from registered set: "+str(sorted(actual^set(images))))
 return {"version":"m12-forms-v2","scope":"approved replacement for these 12 M12 route/stages only","previous":"m12-forms-v1","forms":forms,
         "contribution_sha256":contrib,"owner_source_sha256":dict(sorted(authored.items()))},images

def serialize(doc):
 return (json.dumps(doc,ensure_ascii=False,indent=2,sort_keys=True)+"\n").encode('utf-8')
def verify(root=ROOT,*,deep=False):
 protected=protected_e0(root)
 need(digest(json.dumps(protected,sort_keys=True,separators=(',',':')).encode())==E0_SHA,"default E0 data, original PNG or atlas changed")
 doc,images=build(root,deep);raw=read(root,DIR+"manifest.json")
 need(raw==serialize(doc),"installed V2 manifest differs from real contributions")
 need(isinstance(RESULT_SHA,str) and len(RESULT_SHA)==64 and digest(raw)==RESULT_SHA,"V2 not yet sealed or final identity mismatch")
 return {"complete":True,"forms":len(doc["forms"]),"atlases":sum(len(f['clips']) for f in doc['forms'].values()),"hd_portraits":len(doc["forms"]),"manifest_sha256":digest(raw),"images":images}
def registration(root):
 try:return verify(root)["images"],[]
 except (AssetGuardError,OSError,ValueError,KeyError,TypeError) as e:return {},[str(e)]
def main():
 cli=argparse.ArgumentParser(description=__doc__);cli.add_argument("--deep",action="store_true");cli.add_argument("--assemble",action="store_true",help="only after every contribution is final; refuses to overwrite a different recorded asset")
 a=cli.parse_args()
 if a.assemble:
  original_registration(ROOT);doc,imgs=build(ROOT,True);raw=serialize(doc);target=ROOT/DIR/"manifest.json"
  if target.exists():need(target.read_bytes()==raw,"existing V2 manifest differs; explicit reviewed revision required")
  else:
   with target.open('xb') as fp:fp.write(raw)
  print(json.dumps({"forms":len(doc['forms']), "png":len(imgs),"verified_candidate_sha256":digest(raw)}))
 else:
  result=verify(deep=a.deep);print(json.dumps({k:v for k,v in result.items() if k!='images'}))
if __name__=="__main__":
 try:main()
 except (AssetGuardError,OSError,ValueError,KeyError,TypeError,ImportError) as e:print("M12 V2: "+str(e),file=sys.stderr);sys.exit(2)
