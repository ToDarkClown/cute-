"""M20 source-only admission. Expected paths come from reviewed SKU/route contracts,
locked art receipts and explicit code ownership, never from scanning the live folder.
No staging/export, no policy refresh. See design/garden-guard/m20.
"""
from pathlib import Path, PurePosixPath
import hashlib, json, re, struct
from m14_pck_inventory import forbidden

ROOT = Path(__file__).resolve().parents[1]
POLICY = "tools/policy_m20_player_delta.json"
APPROVED_MANIFEST_SHA = "201d25ab5c93558382e069ce6b972cbd10b009161154e76d3d5cec548ae3ccf6"
# These are independently reviewed inputs, not values generated on a verifier run.
DEPENDENCIES = {
    "tools/policy_m15_player_inputs.txt":"be8ee27c0372d9a149de27a3e3d484c271dd1459e2a3f0f377bb0765754e7d8e",
    "tools/policy_m16_player_delta.json":"a40a8ab76502562ce55c116639f0af58481f4db7ebe42bc45ca28ccd36f2937b",
    "tools/policy_m16r_player_delta.json":"b130db1dced01fdafa827a0c99355119214847eceb72f92e72b9c2091286e641",
    "tools/policy_m19_player_delta.json":"a075acca4ac19bff35485ac2359292b3383ba1d9bb208aefd78566669c11643e",
    "tools/policy_m19r_player_delta.json":"b4d2842592f1b92e02f25d2b588f2d2772836edeaf907c354d434d3b0a553ae3",
    "tools/policy_garden_guard_m18_evolution.json":"1dd5e6cb3904759eb5687127b286d5b8e09573c616fb32099b105581eb503ff2",
    "tools/policy_garden_guard_m18r_qa_repair.json":"ea5dbce53d5b7d7d41d16e12bfabe7e6fefecf9601f6aefc1f303e0d34e8b45d",
    "tools/policy_garden_guard_s5_marble_v2.json":"690c6aecda2aa461955f43352f4fa14b97b081f83f8e44d868e536f1d0f07012",
    "design/garden-guard/m18-qa-repair/evidence/final-20261230-140438-121031/before.json":
    "5136a3cebabfa310a89faf9c37e8324b215f5042aad5b71d0e37e112085435fb",
    "tools/policy_m20_retired_assets.json":"a0f21ed30e547ccf7baf633bf6192130b78d2220539843ec60ba80ed5a768df0",
    "game/data/m18_fun_shop.json":"20e74a83e31cc83e06aad46223b393ba12ce788cd04fc771fb7bab968c97615f",
}
WITNESS = next(k for k in DEPENDENCIES if k.endswith("/before.json"))
CAT = "data/m18_fun_shop.json"
EV = "tools/policy_garden_guard_m18_evolution.json"
MARBLE = "tools/policy_garden_guard_s5_marble_v2.json"
M19 = "tools/policy_m19_player_delta.json"
M19R = "tools/policy_m19r_player_delta.json"
M18 = "assets/garden_guard_m18_shop/"
PREFIX = "scripts/garden_guard/"
CODE = {PREFIX+n+".gd" for n in (
    "m18_abstract_skins","m18_accessory_motion","m18_battle_flair","m18_desktop_fit",
    "m18_dynamic_fx","m18_fun_shop","m18_pet_landmarks","m18_shader_finishes","m18_sound_packs",
    "s8_craft_frame","m20/graduation_show",
)} | {PREFIX+"shaders/"+n+".gdshader" for n in ("s5_bubble_dew_v3","s5_marble_orb","s5_marble_track")}
M19_EDITS = {PREFIX+"m19/"+n+".gd" for n in ("collection_navigation","honor_book","honor_model")}
# The historic source exists only in the explicitly separate M14 candidate stage.
# Formal verifies player_media.bin instead; the independent M15 gate pins both function bodies.
HISTORICAL_EDGE = (PREFIX+"m14/resource_catalog.gd","data/m14/deployed.json")
def require(value,message):
    if not value: raise ValueError(message)
def sha(p):
    with p.open("rb") as f:return hashlib.file_digest(f,"sha256").hexdigest()
def namesig(paths):
    return hashlib.sha256(("\n".join(sorted(paths))+"\n").encode()).hexdigest()
def read(root,p):return json.loads((root/p).read_bytes())
def pinned(root,p):
    require(sha(root/p)==DEPENDENCIES[p],"Changed historical authority: "+p)
    return read(root,p)

def sku_images(root):
    catalog=pinned(root,"game/"+CAT);routes=pinned(root,EV)["routes"]
    images={}; ids=set()
    for sku in catalog["items"]:
        key=sku["id"]; kind=sku.get("asset_kind")
        require(re.fullmatch(r"m18_[a-z0-9_]+",key) and key not in ids,"Duplicate or foreign M18 ID "+key)
        ids.add(key)
        if kind=="actor_skin":
            actor,=sku["targets"];prefix="skins/"+key+"/";names=["battle","thumb"]
            if actor in routes:
                names+=["life"]+["evo_"+route+"_"+str(t) for route in routes[actor] for t in (1,2)]
        elif kind in ("scene_home","scene_seed","scene_prop"):
            target,=sku["targets"];prefix="scenes/"+key+"/";names=["thumb"]
            if target=="scene_seed":names+=["daikon","edamame","leafy"]
            else:
                require(target in ("scene_cart","scene_home","scene_basket","scene_plot"),"Unknown prop "+key)
                names+=["default"]+([] if target=="scene_plot" else ["damaged"])
        else:
            require(kind is None,"Unknown M18 asset role "+key);prefix="icons/";names=[key]
        for name in names:images[M18+prefix+name+".png"]=key
    require(len(ids)==105 and len(images)==252,"SKU projection no longer matches M20 review")
    return images

def image_facts(root):
    selected=sku_images(root)
    witness={k[5:]:v for k,v in pinned(root,WITNESS).items() if k.startswith("game/"+M18) and k.endswith(".png")}
    evo={k[5:]:v["sha256"] for k,v in pinned(root,EV)["files"].items()}
    require(len(witness)==180 and len(evo)==72 and not (witness.keys() & evo.keys())
            and set(selected)==witness.keys()|evo.keys(),"M18 independent evidence does not exhaust the SKU projection")
    revisions=pinned(root,"tools/policy_garden_guard_m18r_qa_repair.json")
    # The repair policy signs its predecessor (24 accessories) AND the new original artwork.
    for path_key,sha_key in (("original_policy","original_policy_sha256"),("art_manifest","art_manifest_sha256")):
        require(sha(root/revisions[path_key])==revisions[sha_key],"Untraced M18 original or repair manifest")
    acces=read(root,revisions["original_policy"])["files"]
    require(len(acces)==len(revisions["files"])==24 and len({x["file"] for x in acces})==24,"M18 accessory scope changed")
    repairs={x["path"]:x for x in revisions["revised_pngs"]}
    for a,z in zip(acces,revisions["files"]):
        name=a["file"];change=repairs.get(name)
        require(a["file"]==z["file"] and a["style"]==z["style"] and a["slot"]==z["slot"]
                and (change is None or change["original_sha256"]==a["sha256"])
                and z["sha256"]==(change["new_sha256"] if change else a["sha256"])==witness[name[5:]],
                "M18 accessory rights/repair chain differs: "+name)
    for x in revisions["revised_pngs"]:
        require(witness[x["path"][5:]]==x["new_sha256"],"Conflict in M18R repair receipt "+x["path"])
    marble={"assets/garden_guard_s5_marble_v2/"+k:v for k,v in pinned(root,MARBLE)["images"].items()}
    require(len(marble)==10,"Incomplete marble V2 selection")
    return {**witness,**evo,**marble}

def art_registration(root):
    if not (root/"game"/CAT).exists() and not (root/POLICY).exists():return {},[]
    try:
        facts=image_facts(root)
        for n,digest in facts.items():
            require(sha(root/"game"/n)==digest,"Unapproved M20 image bytes: "+n)
        return {n:v for n,v in facts.items() if n.startswith(M18)},[]
    except (OSError,ValueError,KeyError,TypeError) as exc:return {},[str(exc)]

def source_product(game,n):
    f=game/(n+".import")
    s=f.read_text("utf8").split("[params]")[0]
    uri="res://"+n
    path=".godot/imported/"+PurePosixPath(n).name+"-"+hashlib.md5(uri.encode(),usedforsecurity=False).hexdigest()+".ctex"
    require(s.count('importer="texture"')==1 and s.count('type="CompressedTexture2D"')==1
        and re.findall(r'(?m)^source_file="([^"]+)"$',s)==[uri]
        and re.findall(r'(?m)^path(?:\.[\w.-]+)?="([^"]+)"$',s)==["res://"+path]
        and re.findall(r'(?m)^dest_files=\["([^"]+)"\]$',s)==["res://"+path]
        and len(re.findall(r'(?m)^uid="uid://[a-z0-9]+"$',s))==1,"Bad logical texture remap "+n)
    delivered=game/path
    with delivered.open("rb") as stream:header=stream.read(16)
    raw=(game/n).read_bytes()
    require(raw.startswith(b"\x89PNG\r\n\x1a\n") and header[:4]==b"GST2"
        and struct.unpack_from("<II",header,8)==struct.unpack_from(">II",raw,16),"Native texture has wrong size/format: "+n)
    return path,sha(delivered)

def expected_names(root):
    imgs=set(image_facts(root));return imgs|{n+".import" for n in imgs}|CODE|{n+".uid" for n in CODE}|{CAT}

def source_facts(root):
    # A newly observed path must be independently registered, not learned by walking game/.
    images=image_facts(root);game=root/"game"; inputs={};products={}; seen_uids={}
    for n in sorted(images):
        require(sha(game/n)==images[n],"Unapproved image SHA: "+n)
        path,digest=source_product(game,n)
        require(path not in products,"Native remap collision: "+n)
        products[path]=digest
    for n in sorted(expected_names(root)):
        p=game/n
        require(p.is_file() and p.resolve()==p.absolute() and not forbidden(n),"Missing/unsafe player input: "+n)
        if n.endswith((".uid",".import")):
            text=p.read_text("utf8").strip()
            uid=text if n.endswith(".uid") else re.search(r'(?m)^uid="(uid://[a-z0-9]+)"$',text)[1]
            require(re.fullmatch(r"uid://[a-z0-9]+",uid) and uid not in seen_uids,"Invalid/duplicate UID "+n)
            seen_uids[uid]=n
        inputs[n]=sha(p)
    require(len(products)==len(images),"Two logical textures resolved to one product")
    return inputs,dict(sorted(products.items()))

def historical_m19_view(root,original,live):
    if not (root/POLICY).is_file():return live
    require(sha(root/POLICY)==APPROVED_MANIFEST_SHA,"M20 cross-version approval differs")
    d=read(root,POLICY)["revisions"]; old=pinned(root,M19R)
    require(set(d)==M19_EDITS,"Unapproved prior-script override scope")
    values=live.copy()
    for n,x in d.items():
        expected=old["changes"].get(n,{}).get("after",original["inputs"][n])
        require(x["before"]==expected and x["after"]==live[n] and x["after"]!=expected,"Wrong M19->M20 bytes: "+n)
        values[n]=expected
    return values

def uid_owners(game,names):
    owners={}
    for name in names:
        if not name.endswith((".import",".uid")):continue
        data=(game/name).read_text("utf8").strip()
        match=re.search(r'(?m)^uid="(uid://[a-z0-9]+)"$',data) if name.endswith(".import") else re.fullmatch(r"(uid://[a-z0-9]+)",data)
        if match:owners.setdefault(match[1],[]).append(name)
    return owners

def extend(root,prior):
    if not (root/POLICY).exists():
        require(not (root/"game"/PREFIX/"m20/graduation_show.gd").is_file(),"M20 active but independent approval missing")
        return prior
    require(sha(root/POLICY)==APPROVED_MANIFEST_SHA,"M20 approval document changed without independent review")
    original=read(root,POLICY)
    require(original["schema"]=="gg.m20-formal-delta/1" and original["authorities"]==DEPENDENCIES,"Unreviewed M20 policy schema/authority")
    for p,digest in DEPENDENCIES.items():
        require(sha(root/p)==digest,"Historical authority changed: "+p)
    require(len(prior)==7803 and namesig(prior)=="92cdad82448579c424c5d437724250321bd2d986bf048e76b868838e72432067","Prior M19R membership changed")
    ins,products=source_facts(root)
    from m21_player_delta import reverse as pre_m21
    ins=pre_m21(root,ins)
    require(ins==original["inputs"],"Unsigned added, missing or changed M20 source/sidecar")
    require(products==original["imports"],"Unsigned missing or changed native texture payload")
    require(not {p.casefold() for p in prior}&{p.casefold() for p in ins},"Overlapping M20 addition")
    retired=set(original["retired"])
    approved=pinned(root,"tools/policy_m20_retired_assets.json")["retired_inputs"]
    require(retired==set(approved) and len(retired)==100,"Retirement scope differs from independently reviewed consumer closure")
    require(retired<=set(prior) and not retired&set(ins),"M20 retirement outside previous registration")
    require(not any((root/"game"/p).exists() for p in retired),"Retired source/sidecar reappeared in live game")
    old_uids=uid_owners(root/"game",set(prior)-retired)
    new_uids=uid_owners(root/"game",ins)
    conflicting=sorted(set(old_uids)&set(new_uids))
    require(len(new_uids)==276 and not conflicting,"New registered UID collides with an inherited resource: "+str(conflicting[:3]))
    return sorted((set(prior)-retired)|set(ins))

def strict_literals(game,names):
    # All literal code and data-file types, including comments with literal res paths (conservative).
    selected=set(names); count=0
    for n in sorted(selected):
        if PurePosixPath(n).suffix not in {".gd",".gdshader",".tscn",".tres"}:continue
        text=(game/n).read_text("utf8")
        for value in re.findall(r"""["']res://([^"'\n]+?\.(?:gd|gdshader|tscn|tres|json|bin|png|svg|mp3|ogg|wav|webp|ttf|otf))["']""",text):
            if "%" in value:continue
            if (n,value)==HISTORICAL_EDGE:continue
            require(value in selected,"Unregistered literal dependency "+n+" -> "+value)
            count+=1
    return count
