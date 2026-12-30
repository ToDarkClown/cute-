"""Import the SIX original M19 album plates using the native Godot SVG importer.
Project-local temporary clone contains only these six paths. Never scans production,
M18 files or account data, and never calls any export function. Existing sidecars
are preserved as the importer settings; conflicting outputs are not overwritten.
"""
from pathlib import Path
from xml.etree import ElementTree as ET

import argparse,hashlib,os,re,uuid
from m19_acceptance import GAME,ROOT,checked,isolation,new_run,write,sha
from studio_guard import desktop_lock,run_guarded,native_engine
from play_level import idle
from play_m14 import engine
from check_assets import engine_errors
ARTS=tuple('assets/garden_guard/m19_album/'+n+'.svg' for n in ('field_note','herbarium','glasshouse','rose_theatre','sun_observatory','garden_back'))
def main():
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument('--apply',action='store_true');ap.add_argument('--binding-only',action='store_true');ap.add_argument('--new-folio',action='store_true',help='Import only three reviewed M19R folio raster assets');a=ap.parse_args()
    if a.new_folio and a.binding_only:ap.error('Choose one art set')
    inputs=('assets/garden_guard/m19_album/linen_folio.svg',) if a.binding_only else ARTS
    if a.new_folio:
        from m19r_player_delta import IMAGES, art_registration
        registered,err=art_registration(ROOT)
        if err or set(registered)!=set(IMAGES):raise ValueError('M19R image source not approved '+str(err))
        inputs=IMAGES
    # Create-only, whole-pass preflight before writing any production metadata.
    with desktop_lock():
        if not idle():raise RuntimeError('Existing game/editor: nothing started')
        run=new_run('folio-raster-import' if a.new_folio else ('binding-import' if a.binding_only else 'six-art-import'));env,iso=isolation(run)
        project=checked(ROOT/'tmp/checks'/('m19-import-'+uuid.uuid4().hex))
        project.mkdir(parents=True,exist_ok=False)
        (project/'project.godot').write_text('config_version=5\n[application]\nconfig/name="M19 Art Import"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n','utf8')
        for rel in inputs:
            p=checked(GAME/rel)
            if a.new_folio:
                from m19r_player_delta import webp_shape
                webp_shape(p)
            else:
                doc=ET.fromstring(p.read_bytes())
                if not doc.tag.endswith('svg') or any(x.tag.split('}')[-1] in {'image','script','foreignObject','use_external'} for x in doc.iter()):raise ValueError('Unreviewed SVG input '+rel)
            target=checked(project/rel);target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes(p.read_bytes())
            existing=checked(GAME/(rel+'.import'))
            if existing.exists():(project/(rel+'.import')).write_bytes(existing.read_bytes())
        cmd=[native_engine(engine()),'--headless','--path',str(project),'--import','--log-file',str(run/'godot.log'),'--','--test-user']
        write(run/'input.json',dict(command=cmd,isolation=iso,inputs={n:sha(GAME/n) for n in inputs},scope='bounded standalone native importer; no production project scan'))
        rc=run_guarded(cmd,env=env,cwd=project,logfile=run/'engine.log',timeout=110,import_idle=45)
        errors,_=engine_errors((run/'engine.log').read_text('utf8',errors='replace'))
        if rc or errors or not idle():raise RuntimeError('Unclean importer; do not retry automatically: '+str(run))
        items={};facts={}
        for rel in inputs:
            source=project/rel;sid=rel+'.import';side=project/sid;text=side.read_text('utf8')
            uri='res://'+rel;digest=hashlib.md5(uri.encode(),usedforsecurity=False).hexdigest()
            stem=source.name+'-'+digest
            target='.godot/imported/'+stem+'.ctex';md5=target[:-5]+'.md5'
            if not all(x in text for x in ['importer="texture"','type="CompressedTexture2D"','source_file="'+uri+'"','path="res://'+target+'"']):raise ValueError('Foreign native remap '+sid)
            if not re.search(r'(?m)^uid="uid://[a-z0-9]+"$',text):raise ValueError('Missing engine importer UID')
            if not (project/target).read_bytes().startswith(b'GST2'):raise ValueError('Missing CTEX image: '+target)
            if source.read_bytes()!=(GAME/rel).read_bytes():raise ValueError('Source changed during import')
            for key in [sid,target,md5]:
                dst=checked(GAME/key);src=checked(project/key)
                if dst.exists() and dst.read_bytes()!=src.read_bytes():raise ValueError('Would overwrite differing project output; retain both and inspect '+key)
                items[key]=src
            facts[rel]={'source_sha256':sha(source),'sidecar_sha256':sha(side),'ctex_sha256':sha(project/target),'import_md5_sha256':sha(project/md5),'target':target}
        if a.apply:
            for n,src in items.items():
                f=checked(GAME/n)
                if f.exists():continue
                f.parent.mkdir(exist_ok=True,parents=True)
                with f.open('xb') as out:out.write(src.read_bytes())
        write(run/'result.json',dict(ok=True,installed=a.apply,products=facts,engine_exited=True,scope='named native SVG imports only; not gameplay/visual approval'))
        print(run,'native products',len(items),'install',a.apply)
if __name__=='__main__':main()
