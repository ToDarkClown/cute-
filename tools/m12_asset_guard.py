"""Strict independently registered M12 trial-only imagery, no old-form fallback."""
from pathlib import Path
from hashlib import sha256
import json,sys,wave,re
from m8_asset_guard import AssetGuardError,need,png_dimensions,object_pairs,canonical,digest
ROOT=Path(__file__).resolve().parents[1]
ROUTES={"bigmouth":["bigmouth_bump","bigmouth_cover"],"bell":["bell_duet","bell_watch"],"fog":["fog_corridor","fog_runner"],"mushroom":["mushroom_burst","mushroom_mat"]}
EXPECTED={f"{route}:{tier}":(kind,route,tier) for kind,routes in ROUTES.items() for route in routes for tier in (1,2)}
POSES={"idle":2,"attack":3,"hurt":1,"death":2}
F1={
 "battle_bigmouth_garden.png":"ddd5219fecb9b690a7ba2058a254201b98405ffd7ccbe07e70d002ffba465623",
 "battle_default.png":"ff095c8fdeb3670a426c38eac78d6099a6bf8635f7aeb55a4e68dc7623b181e3",
 "battle_leaf_mask.png":"bc1abc680451fb2db5bd8fda31909750a0b2cd3de7440506f79ebae5b97b9514",
 "f1_album.png":"3455d12c3a687bc77ee0ced908c392cd628563630fd8832ddd11c1a13175d468",
 "f1_idle_source.png":"671520406cf4f24d2c6ca02b7799de6fc61a908f037dffb00cf798d11dfe1309",
 "life_bigmouth_garden.png":"9ca3f5ca52424dd102043069852e4968684e8997b95da99afed701ff1cad9f92",
 "life_default.png":"965ae855afbde26fca48450c3734205c4b8f4846e50406e97c453866ffec3df2",
 "life_leaf_mask.png":"792467e8c31e2141598657d594295665eabdc5b6a5548cae6e09b6b3129b29c0",
 "source_0.png":"805671a12523ec84bfbfc4a0151af67f80f5f7e9253e8d772d85ef1865172061",
 "source_1.png":"c9480b264ae8f13b121a90be21d498709c279d3edfae45a51f12679198c7a481",
 "bite.wav":"2ab3638035e41a8a10eda3adfaf2bc1d63bf20c207d702f868d448e28008cf98",
 "paw.wav":"7a339e8d5722c8d845cb41025f48af77df1873a3fb4b985d45c37981a70f5fec",
}
HEX=re.compile(r"^[0-9a-f]{64}$")
# Bind to the actual final audited manifest, never synthesize a placeholder.
FINAL_MANIFEST_SHA="8c2f5ce8612f20d2f5ee507924796bb642e3894e7c2880d69f54912f0bf4f44c"
PROVENANCE={
 "bell":("bell_actions/bell_contribution.json","36a4c7e83c90d0952ae64aa45dc6cf7c61ffc83c38fca4efebea9dc45d257b79"),
 "bigmouth":("corgi_actions/corgi_contribution.json","30ed1c2be530eaaaff56743291a1673a250276a3aec95afbb684af5c0d491557"),
 "fog":("fog_actions/fog_contribution.json","6254b36189c1d34d69a6977396bdf568e19f974b48f1dd62e9cf8321733b08d3"),
 "mushroom":("mushroom_actions/m12_mushroom_contribution.json","9883523a0a417160fb46fcac314c446a3d978cdeeab47cd4926014b8a7b12377")
}
def file_bytes(path):
 need(path.is_file() and not path.is_symlink(),"缺失或非法素材 "+str(path))
 return path.read_bytes()
def verify(root=ROOT,require_seal=True):
 root=Path(root);game=root/"game";folder=game/"tests/m12_forms";f1=game/"tests/m12_corgi"
 raw=file_bytes(folder/"manifest.json")
 need(not require_seal or (FINAL_MANIFEST_SHA and digest(raw)==FINAL_MANIFEST_SHA),"M12形态清单尚未完成最终美术审核/签名不符")
 doc=json.loads(raw,object_pairs_hook=object_pairs)
 need(doc.get("version")=="m12-forms-v1","M12形态版本不符")
 forms=doc.get("forms")
 need(isinstance(forms,dict) and set(forms)==set(EXPECTED),"必须有四位伙伴八个方向各两阶，共16套新形态")
 images={};unique=set();sources={};provenance={}
 for kind,(rel,want) in PROVENANCE.items():
  proof=file_bytes(root/"design/garden-guard/m12/art-sources"/rel)
  need(digest(proof)==want,"M12 原动作裁切来源记录改变 "+kind)
  provenance[kind]=json.loads(proof,object_pairs_hook=object_pairs)
 for filename,want in F1.items():
  p=f1/filename;b=file_bytes(p)
  need(digest(b)==want,"F1原图/图集/音效签名不符 "+filename)
  if p.suffix==".png":
   size=png_dimensions(b,filename)
   if filename.startswith(("battle_","life_")):need(size==(896,512),"F1图集尺寸 "+filename)
   images[p.relative_to(game).as_posix()]=want
  else:
   with wave.open(str(p),"rb") as w:need(w.getnframes()>0 and w.getnchannels()==1,"F1非空原声音效 "+filename)
 need({p.name for p in f1.glob("*.png")}|{p.name for p in f1.glob("*.wav")}==set(F1),"F1存在未登记或缺失图/音")
 for key,(kind,route,tier) in EXPECTED.items():
  f=forms[key]
  need((f.get("actor"),f.get("route"),f.get("tier"))==(kind,route,tier),key+"绑定错误")
  need(f.get("cell")==[128,128] and f.get("foot")==52,key+"脚点/像素尺寸错误")
  need(isinstance(f.get("idle_opaque_pixels"),int) and f["idle_opaque_pixels"]>0,key+"缺真实可见像素")
  source=f.get("source_sha256","")
  need(isinstance(source,str) and HEX.fullmatch(source),key+"母图签名缺失")
  source_rel=f.get("source_file","")
  need(isinstance(source_rel,str) and source_rel and not Path(source_rel).is_absolute() and ".." not in Path(source_rel).parts,key+"母图路径非法")
  if source not in sources:
   path=root/"design/garden-guard/m12"/source_rel
   if not path.is_file():path=root/source_rel
   orig=file_bytes(path)
   need(digest(orig)==source and list(png_dimensions(orig,source_rel))==f.get("source_size"),key+"母图字节签名或尺寸不符")
   sources[source]=path.relative_to(root).as_posix()
  clips=f.get("clips")
  need(isinstance(clips,dict) and set(POSES)<=set(clips),key+"缺待机/攻击/受击/死亡")
  for pose,c in clips.items():
   n=c.get("frames")
   need(type(n) is int and n>=POSES.get(pose,1) and n<=32,key+"/"+pose+"动作帧数错误")
   path=f"tests/m12_forms/{route}_{tier}_{pose}.png"
   need(c.get("path")=="res://"+path,key+"/"+pose+"不独立")
   h=c.get("sha256","")
   need(isinstance(h,str) and HEX.fullmatch(h) and h not in unique,key+"/"+pose+"图带签名重复")
   b=file_bytes(game/path)
   need(digest(b)==h and png_dimensions(b,path)==(128*n,128),key+"/"+pose+"图带签名或尺寸不符")
   src=provenance[kind]["forms"][key]
   need(src.get("source_sha256")==source,key+"原画记录与游戏形态不一致")
   auth=src["clips"][pose]
   need(all(auth.get(k)==c.get(k) for k in ("path","sha256","frames","fps")),key+"/"+pose+"图带与原裁切记录不同")
   if kind=="bigmouth":
    kf=auth["source_keyframes"]
    roots=auth["source_crops"]
    need(len(kf)==len(roots)==n and auth["source_sha256"]==source,key+"/"+pose+"原始格子记录不全")
    ids={tuple(b) for b in roots}
   elif kind=="fog":
    originals=auth["source_frame_origins"]
    need(len(originals)==n and all(z["sha256"]==source for z in originals),key+"/"+pose+"雾团原姿态记录不全")
    ids={tuple(z["bounds"]) for z in originals}
   elif kind=="mushroom":
    originals=auth["origin"]
    need(len(originals)==n and all(z["source_sha256"]==source for z in originals),key+"/"+pose+"蘑菇原姿态记录不全")
    ids={z["source_frame"] for z in originals}
   else:
    original=provenance[kind]["source_audit"][key.replace(":","_")]
    need(original["source_sha256"]==source,key+"铃铛原画记录不全")
    group=[z for z in original["frames"] if z["pose"].startswith(pose+"/")] if pose!="hurt" else [z for z in original["frames"] if z["pose"]=="death/hurt"]
    need(len(group)==n and all(HEX.fullmatch(z["sha256_rgba"]) for z in group),key+"/"+pose+"铃铛真实姿态记录不全")
    ids={tuple(z["source_cell"]) for z in group}
   need(len(ids)>=POSES.get(pose,1),key+"/"+pose+"独立姿态记录不足")
   unique.add(h);images[path]=h
 expected={p.relative_to(game).as_posix() for p in folder.glob("*.png")}
 need(expected=={p for p in images if p.startswith("tests/m12_forms/")},"存在未登记M12图集")
 return {"complete":True,"forms":16,"atlases":len(unique),"original_action_sources":len(sources),"manifest_sha256":digest(raw),"asset_sha256":digest(canonical(images)),"images":images,"sources":sources}
def registration(root):
 try:return verify(root)["images"],[],2
 except (OSError,ValueError,KeyError,TypeError,AssetGuardError,wave.Error) as exc:return {},[str(exc)],0
if __name__=="__main__":
 try:print(json.dumps(verify(require_seal="--pre-seal" not in sys.argv),ensure_ascii=False,indent=2))
 except (OSError,ValueError,KeyError,TypeError,AssetGuardError,wave.Error) as exc:
  print("M12美术资源预检失败："+str(exc),file=sys.stderr);sys.exit(2)
