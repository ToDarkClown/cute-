"""Bind a separate M14 candidate stage to the actual Godot engine-imported media.
Run AFTER headless import and BEFORE export. Never writes to the canonical checkout.
Does not import, export or grant any asset licence. New stage only.
"""
import argparse,configparser,hashlib,json,re
from pathlib import Path
from m14_resources import GAME,canon,h
def media_bytes(game):
    """Read-only scan of REAL native importer remaps and payloads."""
    ix=json.loads((game/'data/m14/index.json').read_bytes())
    want=set(a['path'] for a in ix['runtime'].values())|set(ix.get('world_assets',[]))
    checks={};media={};missing=[];checkedraw=0
    for path in sorted(want):
        if not path.startswith('res://') or '..' in path:raise ValueError(path)
        p=game/path[6:];side=p.with_suffix(p.suffix+'.import')
        if not p.is_file():missing.append(path);continue
        if p.suffix.lower() in {'.png','.svg','.wav','.ogg','.mp3','.webp','.ttf','.otf'}:
            if not side.is_file():missing.append(str(side.relative_to(game)));continue
            ss=side.read_text('utf8'); lines=ss.split('[deps]')[0]
            dest=re.findall(r'(?m)^path(?:\.[\w-]+)?="(res://\.godot/imported/[^"]+)"$',lines)
            if not dest:missing.append('import remap: '+path);continue
            for d in sorted(set(dest)):
                f=game/d[6:]
                if not f.is_file():missing.append(d);continue
                b=f.read_bytes();checks[d]=[len(b),h(b)]
            media[path]=sorted(set(dest))
        elif p.suffix.lower() in {'.json','.bin'}:
            b=p.read_bytes();checks[path]=[len(b),h(b)];checkedraw+=1
        elif p.suffix.lower() not in {'.gdshader'}:raise ValueError(('unknown asset import contract',path))
    if missing:raise ValueError(('missing required registered asset',len(missing),missing[:12]))
    if not media or not checks:raise ValueError('No imported deployment media found')
    b=canon({'schema':'m14.packed-media/1','media':media,'bytes':checks})
    return b,media,checks,checkedraw

def stage_stamp(stage,write=False):
    game=stage.resolve()
    if game==GAME.resolve() or GAME.resolve().is_relative_to(game) or not(game/'project.godot').is_file():raise ValueError('A separate candidate stage with project.godot is required, NEVER canonical game/')
    b,media,checks,checkedraw=media_bytes(game)
    dest=game/'data/m14/deployed.json'
    stamp=game/'scripts/garden_guard/m14/deployment_stamp.gd'
    text=('extends RefCounted\n## Stage signature produced after real engine import.\nconst BUILT := true\nconst SIZE := %d\nconst SHA := "%s"\n'%(len(b),h(b))).encode()
    for f,v in ((dest,b),(stamp,text)):
        if write:f.write_bytes(v)
        elif not f.is_file() or f.read_bytes()!=v:raise ValueError(('staged identity differs',f))
    return {'imported_logical_resources':len(media),'actual_packed_items':len(checks),'actual_bytes':sum(x[0] for x in checks.values()),'raw_tables':checkedraw,'sha256':h(b),'stage':str(stage)}
if __name__=='__main__':
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument('--stage',type=Path,required=True);ap.add_argument('--write',action='store_true')
    a=ap.parse_args();print(json.dumps(stage_stamp(a.stage,a.write)))
