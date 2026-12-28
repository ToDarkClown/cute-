"""Audit and optionally assemble all 32 original M8 forms. Offline only.

No game/ writes. Dry-run (default) refuses missing art/cuts/provenance. The
assembly output is a new, complete research staging directory; root must
explicitly review and install the resulting files into the runtime scope.
"""
from __future__ import annotations
from collections import Counter
from hashlib import sha256
from itertools import combinations
from pathlib import Path
import argparse,json,os,sys
from cut_sprite_sheet import read_png,write_png,alpha_box,components

ROOT=Path(__file__).resolve().parent
ROUTES={
 "bigmouth":("bigmouth_bump","bigmouth_cover"),
 "healer":("healer_relay","healer_leaf"),
 "fog":("fog_corridor","fog_runner"),
 "bell":("bell_duet","bell_watch"),
 "deepseek":("deepseek_rebound","deepseek_pool"),
 "claude":("claude_fold","claude_trap"),
 "longneck":("longneck_pierce","longneck_snipe"),
 "mushroom":("mushroom_burst","mushroom_mat")}
ROWS=("a1","a2","b1","b2")
POSES=("idle","windup","release","death")
CELL=128
ANCHOR=(64,116)
FOOT=ANCHOR[1]-CELL/2
# ActorView impact frame is at least 1 for every actor. Two authored attack
# poses preserve release as peak for all native profiles, then native recovery
# and idle take over. No invented in-between, recolour or synthetic body.
CLIPS={"idle":("idle",),"attack":("windup","release"),"death":("death",)}
FPS={"idle":5,"attack":8,"death":6}

def sha(path):return sha256(path.read_bytes()).hexdigest()
def raw_digest(p):return sha256(bytes(p)).hexdigest()
def json_load(path):return json.loads(path.read_bytes())
def canonical(data):return json.dumps(data,ensure_ascii=False,sort_keys=True,separators=(",",":")).encode("utf-8")
def fail(errors,label,detail):
    errors.append({"check":label,"detail":str(detail)})
def route_key(actor,row):return ROUTES[actor][row//2]+":"+str(row%2+1)

def edge_detail(p):
    mask=alpha_box(CELL,CELL,p,4)
    if not mask:raise ValueError("empty frame")
    margin=min(mask[0],mask[1],CELL-mask[2],CELL-mask[3])
    if margin<2:raise ValueError("nontransparent border "+str(mask))
    alpha=p[3::4];clear=sum(x==0 for x in alpha);opaque=sum(x>=128 for x in alpha)
    if opaque<180 or clear<1000:raise ValueError("not meaningful transparent silhouette")
    if any(0<x<4 for x in alpha):raise ValueError("unfiltered tiny alpha")
    if any(alpha[i]==0 and any(p[4*i:4*i+3]) for i in range(len(alpha))):raise ValueError("invisible RGB fringe")
    c,_=components(CELL,CELL,p,128);sizes=sorted([x["n"] for x in c],reverse=True)
    if not sizes or sizes[0]<.75*opaque:raise ValueError("fragmented main silhouette")
    return {"bbox":mask,"border_px":margin,"foot_bottom_delta":mask[3]-ANCHOR[1],"opaque_pixels":opaque,"clear_pixels":clear,"core_components":len(sizes),"top_core_pixels":sizes[:8],"raw_sha256":raw_digest(p)}

def resemblance(a,b):
    n_and=n_or=0;colour=0
    for i in range(0,len(a),4):
        both=a[i+3]>=128 and b[i+3]>=128
        either=a[i+3]>=128 or b[i+3]>=128
        if either:n_or+=1
        if both:
            n_and+=1;colour+=sum(abs(a[i+k]-b[i+k]) for k in (0,1,2))
    return {"alpha_iou":round(n_and/max(1,n_or),4),"core_rgb_delta":round(colour/max(1,n_and*3),3)}

def audit(provenance_path):
    issues=[];warnings=[];forms={};images={};source_records={};frame_hashes={};sources_seen={}
    try:provenance=json_load(provenance_path)
    except (ValueError,OSError) as e:provenance={};fail(issues,"provenance-file",e)
    if not isinstance(provenance,dict):provenance={};fail(issues,"provenance-file","expected actor dictionary")
    for actor in ROUTES:
        src=ROOT/"sources"/(actor+".png");cuts=ROOT/"cut-preview"/actor
        cut_audit=cuts/"cut-audit.json";pr=provenance.get(actor,{})
        if not src.is_file():fail(issues,actor+" source","missing: "+str(src));continue
        source_hash=sha(src)
        if source_hash in sources_seen:fail(issues,actor+" source","duplicate original "+sources_seen[source_hash])
        sources_seen[source_hash]=actor
        try:
            sw,sh,_=read_png(src)
            if sw<512 or sh<512:raise ValueError("source is not an original 4x4 sheet")
            meta=json_load(cut_audit)
            if meta["source_sha256"]!=source_hash or meta["source_size"]!=[sw,sh] or meta["canvas"]!=[CELL,CELL] or meta["anchor"]!=list(ANCHOR):
                raise ValueError("cut audit belongs to a different source or anchor")
            if [x["id"] for x in meta["rows"]]!=list(ROWS):raise ValueError("cut audit missing four form rows")
            if not isinstance(pr,dict) or any(not str(pr.get(k,"")).strip() for k in ("creator","source_kind","permission_basis","reference_scope")):
                raise ValueError("missing reviewed creator/source/permission provenance")
            if pr.get("sha256") and source_hash!=pr["sha256"]:raise ValueError("provenance source SHA mismatch")
            if pr.get("verified") is not True:raise ValueError("provenance pending or unreviewed")
            supplements={}
            extra_prov={x.get("path"):x for x in pr.get("supplemental_sources",[])}
            for e in meta.get("supplemental_sources",[]):
                rel=Path(e["path"])
                if rel.is_absolute() or ".." in rel.parts or rel.parts[:1]!=("source-variants",):raise ValueError("unapproved supplementary source path")
                f=ROOT/rel;record=extra_prov.get(e["path"],{})
                if record.get("verified") is not True or record.get("sha256")!=e["sha256"] or sha(f)!=e["sha256"]:raise ValueError("supplementary source not reviewed or SHA mismatch")
                ew,eh,_=read_png(f)
                if e["size"]!=[ew,eh] or record.get("size")!=[ew,eh]:raise ValueError("supplementary source size mismatch")
                if any(not str(record.get(k,"")).strip() for k in ("creator","source_kind","permission_basis","reference_scope")):raise ValueError("supplementary source provenance incomplete")
                supplements[e["path"]]={"path":"research/garden-guard/m8/"+e["path"],"sha256":e["sha256"],"size":e["size"],"cell_normalization":e["cell_normalization"],"provenance":record}
            if actor=="claude" and not supplements:raise ValueError("standing closed-eye cat isn't approved terminal art; true separate recumbent sheet required")
        except (OSError,ValueError,KeyError,TypeError) as e:
            fail(issues,actor+" source/cut/provenance",e);continue
        source_records[actor]={"path":"research/garden-guard/m8/sources/"+src.name,"sha256":source_hash,"size":[sw,sh],"cut_audit_sha256":sha(cut_audit),"provenance":{k:v for k,v in pr.items() if k not in ("sha256","supplemental_sources")},"supplemental_sources":supplements}
        for i,row in enumerate(meta["rows"]):
            key=route_key(actor,i)
            try:
                factor=float(row["uniform_scale"])
                if not 0<factor<=1 or [v["pose"] for v in row["poses"]]!=list(POSES):raise ValueError("not a reviewed uniform-scale four-pose row")
                result={"actor":actor,"row":ROWS[i],"route":key.rsplit(":",1)[0],"tier":i%2+1,"source_sha256":source_hash,"cell":[CELL,CELL],"foot":int(FOOT),"scale_per_row":factor,"frames":{},"clips":{},"source_art":source_records[actor]["path"]}
                pixels={}
                for pose,detail in zip(POSES,row["poses"]):
                    expected=ROWS[i]+"_"+pose+".png"
                    f=cuts/expected
                    if detail["file"]!=expected or not f.is_file():raise ValueError("missing authored pose "+expected)
                    if len(detail["source_foot"])!=2 or not all(isinstance(k,(int,float)) for k in detail["source_foot"]):raise ValueError("missing measured source feet")
                    x0,y0,x1,y1=detail["source_alpha_bounds"]
                    source_record=source_records[actor]
                    alternate=detail.get("alternate_source",{})
                    if actor=="claude" and pose=="death" and not alternate:raise ValueError("cat death must come from real recumbent supplementary source")
                    if alternate:
                        if actor!="claude" or pose!="death":raise ValueError("unexpected per-pose alternate source")
                        source_record=supplements.get(alternate.get("path"),{})
                        if alternate.get("sha256")!=source_record.get("sha256","invalid") or alternate.get("size")!=source_record.get("size"):raise ValueError("per-pose alternate source mismatch")
                    width,height=source_record["size"]
                    if not (0<=x0<x1<=width and 0<=y0<y1<=height):raise ValueError("invalid original connected bounds")
                    px,py=detail["source_foot"]
                    if not (x0<px<x1 and y0<py<=y1):raise ValueError("source foot outside connected bounds")
                    norm=float(detail.get("source_normalization",1.))
                    if norm<=0 or norm>1 or abs(float(detail.get("actual_pixel_scale",factor*norm))-factor*norm)>1e-8:raise ValueError("inconsistent row scale")
                    if alternate and abs(norm-float(source_record["cell_normalization"]))>1e-8:raise ValueError("supplementary cell normalization mismatch")
                    fw,fh,p=read_png(f)
                    if (fw,fh)!=(CELL,CELL):raise ValueError("incorrect cut canvas "+expected)
                    check=edge_detail(p)
                    if check["bbox"]!=detail["pixel_bounds"]:raise ValueError("cut alpha bounds no longer match audit")
                    if not -4<=check["foot_bottom_delta"]<=9:
                        raise ValueError("bottom is far from intended common gameplay foot")
                    tag=actor+"/"+expected
                    if check["raw_sha256"] in frame_hashes:
                        raise ValueError("not an independent authored pose: "+tag+" repeats "+frame_hashes[check["raw_sha256"]])
                    frame_hashes[check["raw_sha256"]]=tag
                    check.update({"source_file":"research/garden-guard/m8/cut-preview/"+actor+"/"+expected,"png_sha256":sha(f),"source_bounds":detail["source_alpha_bounds"],"source_foot":detail["source_foot"],"detached_source_pieces":detail.get("detached",[]),"removed_source_projectiles":detail.get("removed_source_projectiles",[]),"source_sheet":source_record["path"],"source_sheet_sha256":source_record["sha256"],"source_sheet_size":source_record["size"],"actual_pixel_scale":factor*norm})
                    result["frames"][pose]=check;pixels[pose]=p
                # A distinct release and windup are gameplay-relevant, not FPS.
                pose_diff=resemblance(pixels["windup"],pixels["release"])
                if pose_diff["alpha_iou"]>=.985 and pose_diff["core_rgb_delta"]<2:raise ValueError("near duplicate attack poses")
                result["attack_pose_difference"]=pose_diff
                images[key]=pixels;forms[key]=result
            except (ValueError,KeyError,TypeError,OSError) as e:fail(issues,key,e)
        keys=[route_key(actor,j) for j in range(4)]
        for a,b in combinations(keys,2):
            if a not in images or b not in images:continue
            d=resemblance(images[a]["idle"],images[b]["idle"])
            compare={"forms":[a,b],**d}
            if d["alpha_iou"]>=.985:
                warnings.append({"review":"near-identical idle silhouette; ensure genuine form change","comparison":compare})
                if d["core_rgb_delta"]<2:fail(issues,"near-duplicate form",compare)
            forms[a].setdefault("compare_other_forms",[]).append(compare)
    return {"schema":"m8.art-offline-audit/1","complete":len(forms)==32 and len(frame_hashes)==128 and len(source_records)==8 and not issues,"expected":{"source_sheets":8,"forms":32,"authored_poses":128,"atlases":96},"actual":{"source_records":len(source_records),"forms":len(forms),"distinct_poses":len(frame_hashes)},"sources":source_records,"forms":forms,"failures":issues,"visual_review_warnings":warnings},images

def make_atlas(path,poses):
    frame_count=len(poses);width=CELL*frame_count;p=bytearray(width*CELL*4)
    for n,frame in enumerate(poses):
        for y in range(CELL):
            start=(y*width+n*CELL)*4
            p[start:start+CELL*4]=frame[y*CELL*4:(y+1)*CELL*4]
    write_png(path,width,CELL,p)
    return sha(path)

def assemble(result,images):
    if not result["complete"]:raise ValueError("Refuse partial assembly")
    source_fingerprint=sha256(canonical({a:{"main":v["sha256"],"supplemental":{k:o["sha256"] for k,o in v["supplemental_sources"].items()}} for a,v in result["sources"].items()})).hexdigest()
    cut_fingerprint=sha256(canonical({key:{pose:p["raw_sha256"] for pose,p in form["frames"].items()} for key,form in result["forms"].items()})).hexdigest()
    build_fingerprint=sha256(canonical({"source":source_fingerprint,"cut":cut_fingerprint,"builder":sha(Path(__file__)),"cut_builder":sha(ROOT/"cut_sprite_sheet.py"),"provenance":result["sources"]})).hexdigest()
    destination=ROOT/"assembly-ready"/("m8-forms-"+build_fingerprint[:16])
    if destination.exists():raise FileExistsError("immutable batch already present: "+str(destination))
    temp=destination.with_name(".pending-"+destination.name+"-"+str(os.getpid()))
    temp.mkdir(parents=True,exist_ok=False)
    manifest={"schema":"m8.forms/1","scope":"isolated experimental guard art","source_fingerprint":source_fingerprint,"cut_fingerprint":cut_fingerprint,"build_fingerprint":build_fingerprint,"sources":result["sources"],"forms":{}}
    for key,item in result["forms"].items():
        route,tier=key.split(":")
        spec={k:item[k] for k in ("actor","route","tier","cell","foot","row","source_art","source_sha256","scale_per_row")}
        spec["idle_opaque_pixels"]=item["frames"]["idle"]["opaque_pixels"]
        spec["idle_alpha_bounds"]=item["frames"]["idle"]["bbox"]
        spec["foot_anchor"]=list(ANCHOR)
        spec["art_motion_note"]="one authored terminal pose; native animation drives transition/fade"
        spec["clips"]={}
        for pose,order in CLIPS.items():
            filename=route+"_"+tier+"_"+pose+".png"
            d=make_atlas(temp/filename,[images[key][k] for k in order])
            spec["clips"][pose]={"path":"res://tests/m8_forms/"+filename,"frames":len(order),"fps":FPS[pose],"sha256":d,"authored_poses":list(order),"source_frame_sha256":[item["frames"][name]["png_sha256"] for name in order],"source_frame_origins":[{"path":item["frames"][name]["source_sheet"],"sha256":item["frames"][name]["source_sheet_sha256"],"bounds":item["frames"][name]["source_bounds"],"foot":item["frames"][name]["source_foot"],"actual_pixel_scale":item["frames"][name]["actual_pixel_scale"]} for name in order]}
            result["forms"][key]["clips"][pose]=spec["clips"][pose]
        manifest["forms"][key]=spec
    if len(manifest["forms"])!=32 or len(list(temp.glob("*.png")))!=96:raise RuntimeError("No partial final publication")
    for form in manifest["forms"].values():
        for clip in form["clips"].values():
            path=temp/Path(clip["path"]).name;w,h,_=read_png(path)
            if (w,h)!=(CELL*clip["frames"],CELL) or sha(path)!=clip["sha256"]:raise ValueError("atlas validation fails: "+str(path))
    result["assembled"]={"build_fingerprint":build_fingerprint,"atlas_files":96,"manifest_sha256":sha256(canonical(manifest)).hexdigest(),"installation":"not installed; research staging only"}
    (temp/"art-offline-audit.json").write_bytes(canonical(result))
    (temp/"manifest.json").write_bytes(canonical(manifest))
    # Publish only a complete immutable directory. Any aborted pending staging
    # is ignored rather than overwritten or recursively deleted.
    temp.rename(destination)
    return destination

def verify_install(manifest_path):
    # Read-only runtime asset identity gate. Check every actual atlas, not only
    # existence of the manifest, and distinguish it from combat source identity.
    issues=[];files={};manifest={}
    expected={route_key(actor,i) for actor in ROUTES for i in range(4)}
    try:
        manifest=json_load(manifest_path)
        forms=manifest.get("forms",{})
        if manifest.get("schema")!="m8.forms/1" or set(forms)!=expected:raise ValueError("not the complete signed 32-form manifest")
        if set(manifest.get("sources",{}))!=set(ROUTES):raise ValueError("original source records incomplete")
        for name,spec in sorted(forms.items()):
            route,tier=name.split(":")
            if spec["route"]!=route or spec["tier"]!=int(tier) or spec["cell"]!=[CELL,CELL] or spec["foot"]!=int(FOOT):raise ValueError("form metadata: "+name)
            if set(spec["clips"])!=set(CLIPS):raise ValueError("incomplete clips: "+name)
            for pose,item in sorted(spec["clips"].items()):
                filename=route+"_"+tier+"_"+pose+".png"
                expected_path="res://tests/m8_forms/"+filename
                if item["path"]!=expected_path or item["frames"]!=len(CLIPS[pose]) or item["authored_poses"]!=list(CLIPS[pose]) or item["fps"]<=0:raise ValueError("clip metadata: "+str(item))
                atlas=manifest_path.parent/filename
                if not atlas.is_file() or atlas.is_symlink():raise ValueError("missing or linked atlas "+filename)
                h=sha(atlas)
                if h!=item["sha256"] or filename in files:raise ValueError("atlas SHA or duplicate file "+filename)
                w,hp,p=read_png(atlas)
                if (w,hp)!=(CELL*item["frames"],CELL):raise ValueError("atlas dimensions "+filename)
                for i in range(item["frames"]):
                    cut=bytearray(CELL*CELL*4)
                    for y in range(CELL):
                        j=(y*w+i*CELL)*4;cut[y*CELL*4:(y+1)*CELL*4]=p[j:j+CELL*4]
                    edge_detail(cut)
                files[filename]=h
        if len(files)!=96 or {p.name for p in manifest_path.parent.glob("*.png")}!=set(files):raise ValueError("96 exact registered PNG files required; no stale/extra sheet")
    except (ValueError,OSError,KeyError,TypeError) as e:fail(issues,"asset-verification",e)
    result={"complete":len(files)==96 and not issues,"registered_forms":len(manifest.get("forms",{})),"verified_atlases":len(files),"manifest_sha256":sha(manifest_path) if manifest_path.is_file() else None,"build_fingerprint":manifest.get("build_fingerprint"),"asset_sha256":sha256(canonical(files)).hexdigest(),"failures":issues}
    return result

def main():
    parser=argparse.ArgumentParser();parser.add_argument("--provenance",type=Path,default=ROOT/"source-provenance.json");parser.add_argument("--assemble",action="store_true");parser.add_argument("--verbose",action="store_true")
    parser.add_argument("--verify-manifest",type=Path,help="only read and verify complete 32-form asset batch, staged or installed")
    a=parser.parse_args()
    if a.verify_manifest:
        result=verify_install(a.verify_manifest)
        print(json.dumps(result,ensure_ascii=False,indent=2))
        return 0 if result["complete"] else 2
    result,images=audit(a.provenance)
    overview={k:result[k] for k in ("complete","expected","actual","failures","visual_review_warnings")}
    print(json.dumps(result if a.verbose else overview,ensure_ascii=False,indent=2))
    if not result["complete"]:return 2
    if a.assemble:print("RESEARCH ONLY",assemble(result,images))
    return 0
if __name__=="__main__":sys.exit(main())
