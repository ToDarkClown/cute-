"""Independent, additive M19 runtime source + imported art registration.
M15/16 source and business-media manifests remain byte-for-byte untouched.
No exporter is ever invoked. Every art entry includes the actual native import.
"""
from pathlib import Path
from xml.etree import ElementTree as ET
import argparse,hashlib,json,re
ROOT=Path(__file__).resolve().parents[1]
POLICY='tools/policy_m19_player_delta.json'
ART='design/garden-guard/m19/art_source/'
SCRIPTS=tuple('scripts/garden_guard/m19/'+s+'.gd' for s in (
'album_marks','card_face','collection_book','collection_navigation','honor_book','honor_components','honor_illustration','honor_index','honor_model','honors'))+tuple('scripts/card_pack/m19_'+s+'.gd' for s in ('pack_notes','pack_view'))
IMAGES=tuple('assets/garden_guard/m19_album/'+s+'.svg' for s in ('field_note','garden_back','glasshouse','herbarium','linen_folio','rose_theatre','sun_observatory'))
def h(b):return hashlib.sha256(b).hexdigest()
def art_registration(root=ROOT):
    if not (root/'game'/IMAGES[0]).exists() and not (root/POLICY).exists():return {},[]
    try:
        src=json.loads((root/ART/'album_plates_manifest.json').read_bytes())+[json.loads((root/ART/'binding_manifest.json').read_bytes())]
        out={}
        for row in src:
            name=row['file'].removeprefix('res://')
            if name not in IMAGES or name in out or row['source'] not in {ART+'draw_album.py',ART+'draw_binding.py'} or not (root/row['source']).is_file() or not row['license'].startswith('Project-original'):raise ValueError('Invalid art authorship '+name)
            data=(root/'game'/name).read_bytes();doc=ET.fromstring(data)
            if row['sha256']!=h(data) or [int(doc.get(key)) for key in ['width','height']]!=row['canvas'] or doc.tag!='{http://www.w3.org/2000/svg}svg':raise ValueError('Source image dimension/hash mismatch '+name)
            for item in doc.iter():
                if item.tag.split('}')[-1] in {'script','image','foreignObject','iframe'} or any((k.split('}')[-1]=='href' and not v.startswith('#')) or ('url(' in v and re.search(r'url\(\s*[^#]',v)) or k.startswith('on') for k,v in item.attrib.items()):raise ValueError('Nonlocal SVG content '+name)
            out[name]=h(data)
        if set(out)!=set(IMAGES):raise ValueError('Missing reviewed M19 image')
        return out,[]
    except (OSError,ValueError,KeyError,TypeError,ET.ParseError) as e:return {},[str(e)]
def facts(root=ROOT):
    g=root/'game';im,err=art_registration(root)
    if err or len(im)!=7:raise ValueError('Art provenance: '+str(err))
    rows={};products={}
    for name in SCRIPTS:
        src=(g/name).read_bytes();sid=name+'.uid';label=(g/sid).read_text('ascii').strip()
        if not re.fullmatch(r'uid://[a-z0-9]+',label):raise ValueError('Invalid UID '+sid)
        rows[name]=h(src);rows[sid]=h((g/sid).read_bytes())
        # Hashes of mutable GDScript are also signed at final qualification; no test-only literal dependencies.
        for ref in re.findall(rb'["\']res://([^"\']+\.(?:gd|gdshader|tscn|tres|svg))["\']',src):
            r=ref.decode('utf8')
            if r.startswith(('tests/','tools/','design/')) or not (g/r).is_file():raise ValueError('Unresolvable runtime edge '+name+' -> '+r)
    for n in IMAGES:
        rows[n]=im[n];sid=n+'.import';b=(g/sid).read_bytes();rows[sid]=h(b)
        text=b.decode('utf8')
        relative='.godot/imported/'+Path(n).name+'-'+hashlib.md5(('res://'+n).encode(),usedforsecurity=False).hexdigest()+'.ctex'
        if ('path="res://'+relative+'"') not in text or ('source_file="res://'+n+'"') not in text or 'importer="texture"' not in text:raise ValueError('Incorrect or stale SVG import '+n)
        data=(g/relative).read_bytes()
        if not data.startswith(b'GST2'):raise ValueError('Invalid native texture '+relative)
        products[relative]=h(data)
    return dict(schema='gg.m19-player-delta/1',scope='Formal M19 host resources; not an exported build',inputs=dict(sorted(rows.items())),imports=dict(sorted(products.items())))
def extend_names(root,prior):
    if not (root/POLICY).exists():return prior
    obj=json.loads((root/POLICY).read_bytes());actual=facts(root)
    from m19r_player_delta import POLICY as revision_policy,extend
    if (root/revision_policy).is_file():return extend(root,prior,obj)
    if obj!=actual:raise ValueError('M19 signed formal inputs stale; compare changes then explicitly resign')
    if set(x.casefold() for x in obj['inputs'])&set(x.casefold() for x in prior):raise ValueError('M19 additions overlap prior signed inputs')
    return sorted(prior+list(obj['inputs']))
def apply_uids(root):
    g=root/'game';owners={}
    for top in ('scripts','tests','scenes','addons'):
        for p in (g/top).rglob('*.uid'):
            if not p.is_symlink():owners.setdefault(p.read_text('utf8').strip(),[]).append(p)
    for name in SCRIPTS:
        f=g/(name+'.uid')
        if f.exists():
            if len(owners.get(f.read_text('utf8').strip(),[]))!=1:raise ValueError('UID conflict '+name)
            continue
        if not (g/name).is_file():raise ValueError('Missing script '+name)
        u='uid://m'+''.join(chr(97+b%24) for b in hashlib.sha256(('m19/player/'+name).encode()).digest()[:10])
        if u in owners:raise ValueError('UID conflict '+name)
        with f.open('x',encoding='ascii',newline='\n') as out:out.write(u+'\n')
        owners[u]=[f]
def main():
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument('--create-uids',action='store_true');ap.add_argument('--sign',action='store_true');ap.add_argument('--prior-policy-sha');ap.add_argument('--apply-preset',action='store_true');a=ap.parse_args()
    if a.create_uids:apply_uids(ROOT)
    d=facts();p=ROOT/POLICY;encoded=(json.dumps(d,indent=2,ensure_ascii=False,sort_keys=True)+'\n').encode()
    if a.sign:
        if not p.exists():
            with p.open('xb') as out:out.write(encoded)
        elif p.read_bytes()!=encoded:
            if not a.prior_policy_sha or h(p.read_bytes())!=a.prior_policy_sha:raise ValueError('Current policy changed. Inspect changes, then pass previous M19 digest.')
            p.write_bytes(encoded)
    if a.apply_preset:
        from opentracks_release import main_preset,selected_paths
        from m15_export_policy import source_preset,split
        import m16_player_delta as m16
        names=m16.current_names(ROOT)
        if not p.exists() or not set(d['inputs'])<=set(names):raise ValueError('New M19 input list not activated')
        r,raw=split(names);preset=ROOT/'game/export_presets.cfg';old=preset.read_bytes();text=old.decode('utf-8-sig').replace('\r\n','\n')
        # Restrict this write to a single positive resource row. Refuse unknown additions and any change to existing filters/options.
        expected=source_preset(text,r,raw)
        oldrow=re.search(r'(?m)^export_files=.*$',text)[0];newrow=re.search(r'(?m)^export_files=.*$',expected)[0]
        if text.replace(oldrow,newrow)!=expected:raise ValueError('Unexpected changes outside the exact resource row; no write')
        oldres=set(re.findall(r'"(res://[^"]+)"',oldrow));newres=set(r)
        if (oldres-newres) or (newres-oldres)-set('res://'+x for x in SCRIPTS+IMAGES):raise ValueError('Would alter another project input. No write.')
        if oldrow!=newrow:
            if old!=preset.read_bytes():raise ValueError('Concurrent preset change')
            prior=oldrow.encode();new=newrow.encode()
            if old.count(prior)!=1:raise ValueError('Cannot preserve preset encoding')
            preset.write_bytes(old.replace(prior,new))
    print(json.dumps(dict(inputs=len(d['inputs']),native_imports=len(d['imports']),scope=d['scope'],policy_sha256=h(encoded),signed=p.exists() and p.read_bytes()==encoded)))
if __name__=='__main__':main()
