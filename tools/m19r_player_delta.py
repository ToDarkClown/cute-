"""Narrow, independently signed M19 album revision. No export; old M19/18 stays intact."""
from __future__ import annotations
from pathlib import Path
import argparse,hashlib,json,re
import struct
from m19_acceptance import ROOT, sha
import m19_player_delta as base
POLICY="tools/policy_m19r_player_delta.json"
ART_DIR="design/garden-guard/m19r/art_source"
MANIFEST=ART_DIR+"/album_art_manifest.json"
ORIGINAL="a075acca4ac19bff35485ac2359292b3383ba1d9bb208aefd78566669c11643e"
IMAGES=tuple("assets/garden_guard/m19r_album/"+n+".webp" for n in ("open_album","botanical_seal","closed_album"))
SCRIPTS=("scripts/card_pack/m19_album_entry.gd","scripts/garden_guard/m19/folio_craft.gd")
EDITABLE={"scripts/garden_guard/m19/"+n+".gd" for n in ("collection_book","collection_navigation","honor_book")}|{"scripts/card_pack/m19_pack_view.gd"}
def webp_shape(f):
    b=f.read_bytes()
    if len(b)<30 or b[:4]!=b'RIFF' or b[8:12]!=b'WEBP' or int.from_bytes(b[4:8],'little')!=len(b)-8:raise ValueError('Invalid WEBP container '+str(f))
    chunks={};offset=12
    while offset+8<=len(b):
        kind=b[offset:offset+4];size=int.from_bytes(b[offset+4:offset+8],'little');start=offset+8
        if start+size>len(b):raise ValueError('Truncated WEBP chunk '+str(f))
        chunks.setdefault(kind,[]).append(b[start:start+size]);offset=start+size+(size%2)
    if offset!=len(b) or b'ANMF' in chunks or b'ANIM' in chunks:raise ValueError('Animated/invalid album artwork')
    if b'VP8L' in chunks and len(chunks[b'VP8L'])==1:
        data=chunks[b'VP8L'][0]
        if len(data)<6 or data[0]!=47:raise ValueError('Invalid lossless WEBP')
        word=int.from_bytes(data[1:5],'little')
        w,h,alpha=(word&0x3fff)+1,((word>>14)&0x3fff)+1,bool((word>>28)&1)
    elif b'VP8 ' in chunks and len(chunks[b'VP8 '])==1:
        data=chunks[b'VP8 '][0]
        if len(data)<10 or data[3:6]!=b'\x9d\x01\x2a':raise ValueError('Invalid lossy WEBP image')
        w,h=struct.unpack('<HH',data[6:10]);w&=16383;h&=16383;alpha=b'ALPH' in chunks
    else:raise ValueError('Missing single WEBP payload')
    if b'VP8X' in chunks:
        v=chunks[b'VP8X'][0]
        if len(v)!=10 or (int.from_bytes(v[4:7],'little')+1,int.from_bytes(v[7:10],'little')+1)!=(w,h):raise ValueError('Contradictory WEBP canvas')
        alpha=alpha or bool(v[0]&16)
    return [w,h],alpha
def art_registration(root=ROOT):
    if not (root/MANIFEST).exists() and not (root/POLICY).exists() and not (root/'game'/IMAGES[0]).exists():return {},[]
    try:
        manifest=json.loads((root/MANIFEST).read_bytes());images={}
        for item in manifest['images']:
            n=item['file'].removeprefix('res://');f=root/'game'/n
            orig=root/item['source']
            if n not in IMAGES or n in images or orig.resolve()!=orig.absolute() or not orig.is_relative_to(root/ART_DIR) or 'openai' not in str(item['origin']).lower():raise ValueError('Missing exact project art origin: '+n)
            if not orig.is_file() or sha(orig)!=item['source_sha256'] or sha(f)!=item['sha256']:raise ValueError('Artwork bytes/source mismatch: '+n)
            size,alpha=webp_shape(f)
            if size!=item['canvas'] or min(size)<128:raise ValueError('Invalid raster dimensions: '+n)
            if n.endswith(('closed_album.webp','botanical_seal.webp')) and not alpha:raise ValueError('Icon transparency lost: '+n)
            images[n]=sha(f)
        if set(images)!=set(IMAGES):raise ValueError('Did not find three approved project images')
        return images,[]
    except (OSError,ValueError,TypeError,KeyError) as e:return {},[str(e)]
def ensure_uids(root):
    existing={}
    for sub in ('scripts','tests','scenes','addons'):
        for f in (root/'game'/sub).rglob('*.uid'):
            if f.is_file() and not f.is_symlink():existing.setdefault(f.read_text('utf8').strip(),[]).append(f)
    for n in SCRIPTS:
        f=root/'game'/(n+'.uid')
        if f.exists():
            if len(existing.get(f.read_text('utf8').strip(),[]))!=1:raise ValueError('Conflicting UID '+n)
            continue
        if not (root/'game'/n).is_file():raise ValueError('Script absent '+n)
        uid='uid://m'+''.join(chr(97+b%24) for b in hashlib.sha256(('album.revision/'+n).encode()).digest()[:10])
        if uid in existing:raise ValueError('UID collision '+n)
        with f.open('x',encoding='ascii',newline='\n') as w:w.write(uid+'\n')
        existing[uid]=[f]
def facts(root=ROOT):
    if sha(root/base.POLICY)!=ORIGINAL:raise ValueError('Historical M19 policy not byte-identical; refuse to rebase silently')
    previous=json.loads((root/base.POLICY).read_bytes());live=base.facts(root)
    if previous.keys()!=live.keys() or previous['imports']!=live['imports'] or previous['inputs'].keys()!=live['inputs'].keys():raise ValueError('Original M19 inventory/texture products changed')
    # Compare the exact historical M19R bytes while checking BOTH sides of every
    # approved later M20 edit against its independently signed transition.
    from m20_player_delta import historical_m19_view
    from m21_player_delta import reverse as pre_m21
    live['inputs']=historical_m19_view(root,previous,pre_m21(root,live['inputs']))
    changes={n:{'before':v,'after':live['inputs'][n]} for n,v in previous['inputs'].items() if v!=live['inputs'][n]}
    if set(changes)-EDITABLE:raise ValueError('Unapproved historical M19 change '+str(set(changes)-EDITABLE))
    media,errors=art_registration(root)
    if errors or set(media)!=set(IMAGES):raise ValueError('Missing derived art: '+str(errors))
    game=root/'game';inputs=dict(media);products={}
    for n in SCRIPTS:
        f=game/n;uid=game/(n+'.uid')
        if not re.fullmatch(r'uid://[a-z0-9]+',uid.read_text('ascii').strip()):raise ValueError('Unusable UID '+n)
        for ref in re.findall(r'["\']res://([^"\']+\.(?:webp|svg|gd|png|tscn|tres|otf))["\']',f.read_text('utf8')):
            if ref.startswith(('tests/','tools/','design/')) or not (game/ref).is_file():raise ValueError('Unresolved formal dependency: '+n+' -> '+ref)
        inputs[n]=sha(f);inputs[n+'.uid']=sha(uid)
    for n in IMAGES:
        side=game/(n+'.import');text=side.read_text('utf8')
        uri='res://'+n;rel='.godot/imported/'+Path(n).name+'-'+hashlib.md5(uri.encode(),usedforsecurity=False).hexdigest()+'.ctex'
        if ('path="res://'+rel+'"' not in text or 'source_file="'+uri+'"' not in text or 'importer="texture"' not in text or not re.search(r'(?m)^uid="uid://[a-z0-9]+"$',text)):raise ValueError('Foreign texture remap '+n)
        product=game/rel
        if not product.read_bytes().startswith(b'GST2'):raise ValueError('Invalid native raster texture '+rel)
        inputs[n+'.import']=sha(side);products[rel]=sha(product)
    return dict(schema='gg.m19r-player-delta/1',predecessor=ORIGINAL,changes=changes,inputs=inputs,imports=products,art_manifest_sha=sha(root/MANIFEST))
def extend(root,prior,old):
    current=facts(root)
    if current!=json.loads((root/POLICY).read_bytes()):raise ValueError('M19R exact input seal stale')
    new=list(old['inputs'])+list(current['inputs'])
    if len({v.casefold() for v in prior+new})!=len(prior)+len(new):raise ValueError('M19R positive inputs overlap prior signed additions')
    return sorted(prior+new)
def update_preset():
    from m15_export_policy import source_preset,split
    import m16_player_delta as initial
    files=initial.current_names(ROOT);res,raw=split(files)
    f=ROOT/'game/export_presets.cfg';old=f.read_bytes()
    original=old.decode('utf-8-sig').replace('\r\n','\n');new=source_preset(original,res,raw)
    left=re.search(r'(?m)^export_files=.*$',original)[0];right=re.search(r'(?m)^export_files=.*$',new)[0]
    if original.replace(left,right)!=new:raise ValueError('Cannot touch other export options')
    oldres=set(re.findall(r'"(res://[^"]+)"',left));add={'res://'+n for n in SCRIPTS+IMAGES}
    if (oldres-set(res)) or (set(res)-oldres)-add:raise ValueError('Would touch unrelated author additions in preset')
    if left!=right:
        if old!=f.read_bytes() or old.count(left.encode())!=1:raise ValueError('Concurrent preset edits')
        f.write_bytes(old.replace(left.encode(),right.encode()))
def main():
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument('--uids',action='store_true');ap.add_argument('--sign',action='store_true');ap.add_argument('--prior-policy-sha');ap.add_argument('--apply-preset',action='store_true');a=ap.parse_args()
    if a.uids:ensure_uids(ROOT); print('M19R two independent UIDs verified/created');return
    actual=facts();dest=ROOT/POLICY;data=(json.dumps(actual,sort_keys=True,ensure_ascii=False,indent=2)+'\n').encode()
    if a.sign:
        if not dest.exists():
            with dest.open('xb') as f:f.write(data)
        elif data!=dest.read_bytes():
            if not a.prior_policy_sha or sha(dest)!=a.prior_policy_sha:raise ValueError('Existing revision policy changed; compare and supply exact prior hash')
            dest.write_bytes(data)
    if not dest.exists() or data!=dest.read_bytes():raise ValueError('Unsigned or stale M19R policy')
    if a.apply_preset:update_preset()
    print(json.dumps(dict(policy=sha(dest),native=len(actual['imports']),inputs=len(actual['inputs']),modified=list(actual['changes']))))
if __name__=='__main__':main()

