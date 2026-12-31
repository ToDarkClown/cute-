"""M21 formal, exact delta over the immutable M20 approval. No export or player I/O."""
from pathlib import Path, PurePosixPath
import hashlib, json, re, struct, zlib
import m20_player_delta as m20
from m19r_player_delta import webp_shape

ROOT=m20.ROOT
POLICY="tools/policy_m21_player_delta.json"
INTAKE="design/garden-guard/m21/evidence/resource-intake-ac9facd8.json"
INTAKE_SHA="016a6140d75bbf80dc7abe32ca4add9878a45cb07d50487b771b99c318b68dc1"
# Pinned after all independently selected content, provenance and native imports are reviewed.
APPROVAL="166af6077ecebaaf135915f0bb4ead94d4612ffefc3cce0eacdd5bdd2c74bc6a"
SHARED_POLICY="tools/policy_m21_shared_player_delta.json"
SHARED_APPROVAL="36f3b407c72e0110b89f4d24798f33843a0a8c1a1cb5addec91623f3079812b3"
FOLLOWUP_POLICY="tools/policy_m21_shared_followup.json"
FOLLOWUP_APPROVAL="921ac2b55cdddfeacf3d543c35d35485dc40cc376432b64bf1979b036991deed"
FOLLOWUP_SCRIPT="scripts/garden_guard/campaign.gd"
FOLLOWUP_EVIDENCE="design/garden-guard/m21/evidence/cross/20261231-002512-life-0a11c6e1/20261231-002512-life-23db555e/receipt.json"
SHARED_ART="design/garden-guard/m21/art_source/shared-first-origins.json"
PHASE_SHARED="shared-81-no-gift"
PHASE_FULL="complete-83"
# The performance owner nominated this exact implementation after intake; original Git and disk agree.
SECONDARY_BASE={"scripts/garden_guard/m14/render_view.gd":"1b062b2b36f57f0fa83a939d27a123f63d88581c8677b68dfcb3498c4ccd81c4"}
M20_NAME_SHA="32d1cc986ee594cbcb5d8632c9ba2b70046eddaecbd0bff2db1290c329b2f771"
M20_POLICY_SHA="201d25ab5c93558382e069ce6b972cbd10b009161154e76d3d5cec548ae3ccf6"
STICK=frozenset(("m18_skin_corgi_stickdog","m18_skin_chicken_stick","m18_skin_cat_neon",
    "m18_skin_healer_neon","m18_skin_fog_neon","m18_skin_mushroom_neon","m18_skin_bell_neon",
    "m18_skin_longneck_neon","m18_skin_chicken_neon","m18_plot_neon","m18_cart_neon",
    "m18_basket_neon","m18_seed_neon","m18_comp_copy","m18_wing_tube"))
NEON="assets/garden_guard_m21/neon/"
HOME="assets/garden_guard_m21/home_neon/"
GIFT="assets/m21/gift/"
HONOR="assets/garden_guard/m21_honor/cabinet.webp"
ART_MANIFEST="design/garden-guard/m21/art_source/m21_art_sources.json"
CODE={m20.PREFIX+"m21/"+s+".gd" for s in ("online_gift","gift_rules","honor_materials")}
require=m20.require
sha=m20.sha
read=m20.read

def regular(root,n):
    q=PurePosixPath(n)
    require(n==q.as_posix() and q.parts and ".." not in q.parts and not q.is_absolute()
            and not re.search(r'[:*?\\\[\];"\x00-\x1f]',n),"Unsafe source path "+n)
    f=root/n
    require(f.is_file() and f.resolve()==f.absolute(),"Missing or redirected file "+n)
    return f

def intake(root):
    require(sha(regular(root,INTAKE))==INTAKE_SHA,"M21 intake evidence differs")
    return read(root,INTAKE)

def historical_art(root):
    """Select known SKU roles and 2 routes x 2 tiers from the already reviewed catalog."""
    require(sha(root/m20.POLICY)==M20_POLICY_SHA,"M20 predecessor approval changed")
    sku=m20.sku_images(root); old=m20.image_facts(root)
    require(set(sku.values()) >= STICK,"Known stick artwork source SKU missing")
    out={NEON+n[len(m20.M18):]:n for n,key in sku.items() if key in STICK}
    require(len(out)==77,"Expected 63 character, 12 scene and 2 accessory projections")
    out.update({HOME+s+".png":m20.M18+"scenes/m18_home_neon/"+s+".png"
                for s in ("default","damaged","thumb")})
    require(set(out.values())<=set(old),"Unknown historical artwork source")
    return out,old

def expected(root):
    derived,_=historical_art(root)
    images=set(derived)|{GIFT+"closed.png",GIFT+"ready.png",HONOR}
    names=images|CODE|{n+".import" for n in images}|{n+".uid" for n in CODE}
    return images,names

def selected(root,phase):
    all_images,all_names=expected(root)
    if phase==PHASE_FULL:return all_images,all_names,CODE,ART_MANIFEST
    require(phase==PHASE_SHARED,"Unrecognized M21 source stage")
    code={m20.PREFIX+"m21/honor_materials.gd"}
    pics=all_images-{GIFT+"closed.png",GIFT+"ready.png"}
    return pics,pics|code|{n+".import" for n in pics}|{n+".uid" for n in code},code,SHARED_ART

def active(root):
    return (root/POLICY).is_file() or (root/SHARED_POLICY).is_file()

def allowed_edits(root):
    return intake(root)["before_scripts"]|SECONDARY_BASE

def followup_rows(base,delta):
    require(delta["schema"]=="gg.m21-shared-followup/1" and delta["previous"]==SHARED_APPROVAL,
            "M21.0 cross-mode predecessor differs")
    require(set(delta["revision"])=={FOLLOWUP_SCRIPT},"M21.0 cross-mode changed unrelated script")
    original=base["revisions"][FOLLOWUP_SCRIPT]; row=delta["revision"][FOLLOWUP_SCRIPT]
    require(row["before"]==original["after"] and row["after"]!=row["before"] and
            re.fullmatch("[0-9a-f]{64}",row["after"]),"M21.0 cross-mode origin mismatch")
    closure=delta["runtime_scripts"]
    require(closure["before"]==base["runtime_scripts"] and
            closure["after"]["count"]==closure["before"]["count"]==606 and
            re.fullmatch("[0-9a-f]{64}",closure["after"]["sha256"]),"M21.0 cross-mode closure mismatch")
    result=base.copy();result["revisions"]=base["revisions"].copy()
    result["revisions"][FOLLOWUP_SCRIPT]={"before":original["before"],"after":row["after"]}
    result["runtime_scripts"]=closure["after"]
    return result

def verify_followup(root):
    require(sha(regular(root,FOLLOWUP_POLICY))==FOLLOWUP_APPROVAL,"M21 cross-mode independent approval changed")
    d=read(root,FOLLOWUP_POLICY);ev=d["receipt"]
    require(ev["file"]==FOLLOWUP_EVIDENCE and ev["checks"]==46 and
            sha(regular(root,FOLLOWUP_EVIDENCE))==ev["sha256"],"Unverified cross-mode evidence")
    receipt=read(root,FOLLOWUP_EVIDENCE)
    require(receipt["ok"] is True and receipt["source_verified"] is True and
            receipt["exited"] is True and receipt["exit"]==0 and receipt["checks"]==46 and
            receipt["errors"]==[] and receipt["failures"]==[],"Not a clean formal cross-mode result")
    return d

def gift_successor(shared,full):
    """M21.0 remains a verifiable predecessor, never a disposable replacement snapshot."""
    require(shared["stage"]==PHASE_SHARED and full["stage"]==PHASE_FULL,
            "Wrong online-gift predecessor stage")
    additions={GIFT+r+".png"+suffix for r in ("closed","ready") for suffix in ("",".import")}
    additions.update(m20.PREFIX+"m21/"+r+".gd"+suffix for r in ("gift_rules","online_gift") for suffix in ("",".uid"))
    require(set(full["inputs"])==set(shared["inputs"])|additions and
            all(full["inputs"][n]==v for n,v in shared["inputs"].items()),
            "Gift replaced an existing input or added an unexpected source")
    gift_native={".godot/imported/"+PurePosixPath(n).name+"-"+_md5(("res://"+n).encode())+".ctex"
                 for n in (GIFT+"closed.png",GIFT+"ready.png")}
    require(set(full["imports"])==set(shared["imports"])|gift_native and
            all(full["imports"][n]==v for n,v in shared["imports"].items()),
            "Gift disturbed an M21.0 native product or admitted a different texture")
    old,new=shared["revisions"],full["revisions"]
    require(set(old)<=set(new) and all(new[n]["before"]==r["before"] for n,r in old.items()),
            "Gift lost the origin of a signed M21.0 revision")
    touched={n for n in set(old)|set(new) if old.get(n)!=new.get(n)}
    integration={FOLLOWUP_SCRIPT,m20.PREFIX+"economy/wallet.gd",m20.PREFIX+"m14/save_store.gd"}
    require(touched==integration,"Gift integration differs from the three reviewed runtime hosts")
    require(shared["runtime_scripts"]["count"]==606 and full["runtime_scripts"]["count"]==608,
            "Gift source closure must add exactly two runtime scripts")
    return full

def approval(root):
    if (root/POLICY).is_file() or not APPROVAL.startswith("pending-"):
        path,seal,phase=POLICY,APPROVAL,PHASE_FULL
    else:path,seal,phase=SHARED_POLICY,SHARED_APPROVAL,PHASE_SHARED
    f=regular(root,path)
    require(sha(f)==seal,"M21 approval document differs from independent seal")
    d=read(root,path)
    require(d["stage"]==phase,"M21 phase and signed scope disagree")
    if phase==PHASE_FULL and not SHARED_APPROVAL.startswith("pending-"):
        require(sha(regular(root,SHARED_POLICY))==SHARED_APPROVAL,"M21 partial predecessor drift")
    require(d["schema"]=="gg.m21-formal-delta/1" and d["previous"]==M20_POLICY_SHA
            and d["intake"]==INTAKE_SHA,"M21 predecessor identity differs")
    next_delta=verify_followup(root)
    if phase==PHASE_SHARED:
        return followup_rows(d,next_delta)
    # Preserve the independent no-gift revision chain when a later full-stage approval is added.
    return gift_successor(followup_rows(read(root,SHARED_POLICY),next_delta),d)

def reverse(root,values):
    """Verify exact live after and predecessor before; project only the historical caller's keys."""
    if not active(root): return values
    return reverse_rows(values,approval(root)["revisions"],allowed_edits(root))

def reverse_rows(values,changes,allowed):
    require(set(changes)<=set(allowed),"Non-approved script revision")
    result=values.copy()
    for n,row in changes.items():
        require(row["before"]==allowed[n] and row["before"]!=row["after"]
                and re.fullmatch("[0-9a-f]{64}",row["after"]),"Wrong revision origin "+n)
        if n in values:
            require(values[n]==row["after"],"Unsigned revision content: "+n)
            result[n]=row["before"]
    return result

def _md5(b):
    return hashlib.md5(b,usedforsecurity=False).hexdigest()

def native_texture(game,n):
    """Require the exact source/UID/remap, binary shape, and BOTH independent Godot importer hashes."""
    uri="res://"+n; s=regular(game,n+".import").read_text("utf8").split("[params]")[0]
    rel=".godot/imported/"+PurePosixPath(n).name+"-"+_md5(uri.encode())+".ctex"
    require(s.count('importer="texture"')==1 and s.count('type="CompressedTexture2D"')==1
        and re.findall(r'(?m)^source_file="([^"]+)"$',s)==[uri]
        and re.findall(r'(?m)^path(?:\.[\w.-]+)?="([^"]+)"$',s)==["res://"+rel]
        and re.findall(r'(?m)^dest_files=\["([^"]+)"\]$',s)==["res://"+rel]
        and len(re.findall(r'(?m)^uid="uid://[a-z0-9]+"$',s))==1,"Bad M21 texture remap "+n)
    p=regular(game,n); raw=p.read_bytes(); target=regular(game,rel); data=target.read_bytes()
    if n.endswith(".png"):
        require(len(raw)>=33 and raw[:8]==b"\x89PNG\r\n\x1a\n" and raw[12:16]==b"IHDR","Invalid PNG "+n)
        dims=struct.unpack_from(">II",raw,16)
    else:
        require(n==HONOR,"Unapproved texture format "+n)
        dims=tuple(webp_shape(p)[0])
    require(len(data)>24 and data[:4]==b"GST2" and min(dims)>0 and
            struct.unpack_from("<II",data,8)==dims,"Native texture shape/format mismatch "+n)
    stamp=regular(game,rel[:-5]+".md5").read_text("ascii")
    require(re.findall(r'(?m)^source_md5="([a-f0-9]{32})"$',stamp)==[_md5(raw)]
            and re.findall(r'(?m)^dest_md5="([a-f0-9]{32})"$',stamp)==[_md5(data)],
            "Stale native import (source or output changed): "+n)
    return rel,hashlib.sha256(data).hexdigest()

def original_png(path,alpha_required=False):
    # Read the complete source rather than treating a partially copied image/header as an original.
    raw=path.read_bytes()
    require(raw[:8]==bytes.fromhex("89504e470d0a1a0a"),"Invalid generated PNG "+str(path))
    pos=8;seen=[];dimensions=None
    while pos+12<=len(raw):
        length=int.from_bytes(raw[pos:pos+4],"big");kind=raw[pos+4:pos+8];end=pos+8+length
        require(end+4<=len(raw) and zlib.crc32(raw[pos+4:end])==int.from_bytes(raw[end:end+4],"big"),
                "Truncated/invalid PNG chunk in "+str(path))
        if not seen:
            require(kind==b"IHDR" and length==13,"Missing generated-source PNG header")
            dimensions=struct.unpack_from(">II",raw,pos+8)
            require(min(dimensions)>0 and (not alpha_required or raw[pos+17] in (4,6)),
                    "Gift art lost alpha or invalid canvas")
        seen.append(kind);pos=end+4
        if kind==b"IEND":break
    require(bool(seen) and seen[-1]==b"IEND" and b"IDAT" in seen and seen.count(b"IHDR")==1
            and length==0 and pos==len(raw),"Incomplete generated image "+str(path))
    return dimensions

def audited_art(root):
    return audit_rows(root,expected(root)[0],read(root,ART_MANIFEST))

def audit_rows(root,images,d):
    derived,old=historical_art(root)
    require(d["schema"]=="gg.m21-art-origins/1" and set(d["images"])==images,
            "Unregistered/missing M21 art role")
    witnesses={"design/garden-guard/m21/neon-assets-v1.json","design/garden-guard/m21/evidence/home-production/authored-panes.json"}
    require(set(d["sources"])==witnesses and all(sha(regular(root,p))==v for p,v in d["sources"].items()),
            "Authored resource producer authority differs")
    out={}
    for n,row in d["images"].items():
        target=regular(root/"game",n); source=row["source"]; digest=sha(regular(root,source))
        require(row["source_sha256"]==digest and row["sha256"]==sha(target) and
                isinstance(row["origin"],str) and bool(row["origin"].strip()),"M21 art origin or bytes differ: "+n)
        if n in derived:
            require(source=="game/"+derived[n] and digest==old[derived[n]] and row["sha256"]!=digest,
                    "Wrong M18 original or unmodified art "+n)
        else:
            require(source.startswith("design/garden-guard/m21/art_source/") and
                    source.endswith(".png") and "openai" in row["origin"].lower(),
                    "Missing independent generation original "+n)
            original_png(root/source,n.startswith(GIFT))
            if n.startswith(GIFT):
                role=PurePosixPath(n).name
                require(source=="design/garden-guard/m21/art_source/gift/"+role,"Mismatched original gift role: "+n)
                original_png(target,True)
        out[n]=row["sha256"]
    if GIFT+"closed.png" in images:
        pair=[d["images"][GIFT+role+".png"] for role in ("closed","ready")]
        require(pair[0]["source_sha256"]!=pair[1]["source_sha256"] and
                pair[0]["sha256"]!=pair[1]["sha256"],"Two gift states cannot share a substituted picture")
    return out

def art_registration(root):
    if not active(root) and not (root/"game"/GIFT/"closed.png").exists() and not (root/"game"/NEON).exists() and not (root/"game"/HOME).exists() and not (root/"game"/HONOR).exists():return {},[]
    try:
        a=approval(root)
        pics,_,_,origin=selected(root,a["stage"])
        require(sha(regular(root,origin))==a["art_manifest"],"Unapproved M21 art origin document")
        arts=audit_rows(root,pics,read(root,origin))
        require(all(a["inputs"].get(n)==h for n,h in arts.items()),"Art approval and inputs disagree")
        return arts,[]
    except (OSError,ValueError,TypeError,KeyError) as e:return {},[str(e)]

def check_new_namespace(game,expected_names):
    # Directory walking is ONLY used to reject extra inputs; it never determines what is admitted.
    found=set()
    for group in ("assets/garden_guard_m21","assets/m21/gift","assets/garden_guard/m21_honor","scripts/garden_guard/m21"):
        base=game/group
        if not base.exists(): continue
        require(base.resolve()==base.absolute(),"Redirected M21 namespace "+group)
        for f in base.rglob("*"):
            require(f.resolve()==f.absolute(),"Redirected M21 object "+str(f))
            if f.is_file():found.add(f.relative_to(game).as_posix())
    extra=found-set(expected_names);missing=set(expected_names)-found
    require(not extra and not missing,"Unregistered or missing M21 namespace object: extra="+str(sorted(extra)[:4])+", missing="+str(sorted(missing)[:4]))

def code_inventory(game,before,changes,added):
    # Reading the directory only rejects unexpected additions. It cannot grant approval.
    on_disk={p.relative_to(game).as_posix() for p in (game/"scripts").rglob("*.gd")}
    require(on_disk==set(before)|set(added),"Unregistered or missing production GDScript: "+
            str(sorted(on_disk^(set(before)|set(added)))[:8]))
    actual={n:sha(regular(game,n)) for n in sorted(on_disk)}
    for n,old in before.items():
        row=changes.get(n,{})
        require(not row or row["before"]==old,"Unexpected prior source digest: "+n)
        require(actual[n]==row.get("after",old),"Unapproved change outside the signed revision: "+n)
    return {"count":len(actual),"sha256":hashlib.sha256(json.dumps(actual,sort_keys=True,
                separators=(",",":")).encode()).hexdigest()}

def code_history(root):
    i=intake(root);f=regular(root,i["historic_receipt"])
    require(sha(f)==i["historic_receipt_sha256"],"Historical source signature is not the approved receipt")
    before={n[5:]:h for n,h in read(root,i["historic_receipt"])["files"].items()
            if n.startswith("game/scripts/") and n.endswith(".gd")}
    for n,row in i["upstream"].items():
        if n[5:] in before:
            require(before[n[5:]]==row["m20_receipt"],"Existing M18 authority mismatch: "+n)
            before[n[5:]]=row["at_m21_intake"]
    require(len(before)==605,"Unexpected historic game script closure")
    return before

def actual(root,edited,phase=PHASE_FULL):
    images,names,code,origin=selected(root,phase);g=root/"game";arts=audit_rows(root,images,read(root,origin))
    require(set(arts)==images,"Selected art and review differ")
    allowed=allowed_edits(root)
    require(set(edited)<=set(allowed),"Non-reviewed existing game script modification")
    revisions={}
    for n,before in allowed.items():
        after=sha(regular(g,n))
        if before!=after:
            require(n in edited,"Unregistered production script change: "+n)
            revisions[n]={"before":before,"after":after}
    require(set(edited)==set(revisions),"Claimed revision absent from live source")
    check_new_namespace(g,names)
    closure=code_inventory(g,code_history(root),revisions,code)
    inputs={n:sha(regular(g,n)) for n in sorted(names)}
    products=dict(native_texture(g,n) for n in sorted(images))
    require(len(products)==len(images),"Native remap collision")
    return dict(schema="gg.m21-formal-delta/1",stage=phase,previous=M20_POLICY_SHA,intake=INTAKE_SHA,
            art_manifest=sha(regular(root,origin)),runtime_scripts=closure,revisions=revisions,inputs=inputs,imports=products)

def dynamic_business_dependencies(root,names):
    catalog=m20.pinned(root,"game/"+m20.CAT)["items"]
    finishes={r["shader_id"] for r in catalog if r["kind"]=="shader_finish"}
    sounds={r["id"] for r in catalog if r["kind"]=="sfx_pack"}
    require(finishes=={"holo","gold","missing","glitch","mosaic","fakepng"} and
            sounds=={"m18_sfx_muyu","m18_sfx_keyboard","m18_sfx_cartoon"},
            "Dynamic finish/audio catalog membership changed")
    require(all(m20.PREFIX+n+".gd" in names for n in
                ("m18_shader_finishes","m18_sound_packs","s5_cosmetic_visuals","audio_service")),
            "Missing formal audio or paint module")
    game=root/"game"
    for host,module in (("audio_service","m18_sound_packs"),("s5_cosmetic_visuals","m18_shader_finishes")):
        txt=(game/(m20.PREFIX+host+".gd")).read_text("utf8")
        require('"res://'+m20.PREFIX+module+'.gd"' in txt,"Dynamic provider missing from "+host)
    skin=(game/(m20.PREFIX+"m18_abstract_skins.gd")).read_text("utf8")
    match=re.search(r"const\s+TUBE_SKUS\s*:?=\s*\[([^]]*)\]",skin)
    ids=re.findall(r'["\x27](m18_\w+)["\x27]',match[1]) if match else []
    require(len(ids)==len(set(ids)) and set(ids)==STICK
            and "res://"+NEON in skin and "res://"+HOME in skin,
            "Actual dynamic texture dispatcher differs from approved SKU membership")
    # The sixth finish is a real painted checkerboard-plate, not a missing shader.
    fx=m20.PREFIX+"m18_dynamic_fx.gd"
    require(fx in names and "_draw_fakepng_plate(" in (game/fx).read_text("utf8"),"Missing transparent checkerboard finish provider")
    sound=(game/(m20.PREFIX+"m18_sound_packs.gd")).read_text("utf8")
    require(all(('"'+k+'"') in sound for k in sounds) and "AudioStreamWAV.new()" in sound,
            "Procedural sound provider does not serve catalog")
    return {"sku_count":len(catalog),"actor_finish_ids":sorted(finishes),"procedural_sound_packs":sorted(sounds)}

def extend(root,prior):
    if not active(root):
        require(not any((root/"game"/n).exists() for n in (*CODE,HONOR,NEON,HOME,GIFT+"closed.png")),
                "M21 runtime is present but exact approval is missing")
        return prior
    require(len(prior)==8256 and m20.namesig(prior)==M20_NAME_SHA,"M20 prior membership changed")
    d=approval(root)
    pics,_,code,_=selected(root,d["stage"])
    now=actual(root,d["revisions"],d["stage"])
    require(d==now,"M21 source, inputs, remaps, native products or revisions differ")
    require(not {n.casefold() for n in prior}&{n.casefold() for n in now["inputs"]},
            "M21 addition replaces an existing source")
    old=m20.uid_owners(root/"game",prior);new=m20.uid_owners(root/"game",now["inputs"])
    require(len(new)==len(pics)+len(code) and all(len(v)==1 for v in new.values()) and not set(old)&set(new),
            "M21 duplicate, invalid or conflicting UID")
    final=sorted(set(prior)|set(now["inputs"]))
    dynamic_business_dependencies(root,final)
    return final

