"""Preserve the actual uncommitted S3 delivery, then prepare S4 data. Never reseal audits."""
import hashlib
import json
import shutil
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def dump(p, v):
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(json.dumps(v, ensure_ascii=False, indent=2)+'\n', encoding='utf8')

def preserve():
    dest=ROOT/'backup/s3-before-s4-20261112'
    receipt=dest/'receipt.json'
    if receipt.exists():
        r=json.loads(receipt.read_text('utf8'))
        assert sha(dest/'workspace.zip')==r['archive_sha256']
        return
    dest.mkdir(parents=True,exist_ok=True)
    files=[]
    for p in ROOT.rglob('*'):
        rel=p.relative_to(ROOT)
        if any(s in {'.git','.godot','tmp','backup','__pycache__','.pytest_cache'} for s in rel.parts): continue
        if p.is_file(): files.append(p)
    hashes={p.relative_to(ROOT).as_posix():sha(p) for p in files}
    with zipfile.ZipFile(dest/'workspace.zip','w',zipfile.ZIP_DEFLATED) as z:
        for p in files:z.write(p,p.relative_to(ROOT).as_posix())
    with zipfile.ZipFile(dest/'workspace.zip') as z:
        assert z.testzip() is None
        assert all(hashlib.sha256(z.read(n)).hexdigest()==h for n,h in hashes.items())
    dump(receipt,{'stage':'actual S3 working tree before S4','files':hashes,'archive_sha256':sha(dest/'workspace.zip'),'restore':'Extract workspace.zip into a separate directory; includes actual game, releases, licenses and audits, not Git HEAD.'})

def main():
    preserve()
    frozen=ROOT/'game/scripts/garden_guard/s3_frozen'
    if not frozen.exists():
        frozen.mkdir()
        for name in ['model.gd','save_store.gd']:
            text=(ROOT/'game/scripts/garden_guard'/name).read_text('utf8')
            text=text.replace('res://data/content.json','res://data/s3_frozen/content.json')
            if name=='save_store.gd':text=text.replace('res://scripts/garden_guard/model.gd','res://scripts/garden_guard/s3_frozen/model.gd')
            (frozen/name).write_text(text,encoding='utf8')
        d=ROOT/'game/data/s3_frozen'; d.mkdir()
        shutil.copy2(ROOT/'game/data/content.json',d/'content.json')
        with zipfile.ZipFile(ROOT/'tools/tests/s3_runtime_fixture.zip','w',zipfile.ZIP_DEFLATED) as z:
            for p in (ROOT/'game').rglob('*'):
                if p.is_file() and '.godot' not in p.parts and p.suffix not in {'.import'}:z.write(p,p.relative_to(ROOT/'game').as_posix())
    base=json.loads((ROOT/'game/data/s3_frozen/content.json').read_text('utf8'))
    plan=json.loads((ROOT/'design/garden-guard/s4_plan.json').read_text('utf8'))
    base.update(status='implemented_s4',content_version='GG1.2.0-s4',balance_revision='S4-1',levels=plan['levels'])
    base['enemies']+=plan['enemy_definitions_added']
    dump(ROOT/'game/data/content.json',base)
    dump(ROOT/'game/data/s4_rules.json',plan)
    print('S3 snapshot verified; frozen dependency closure + isolated fixture preserved; S4 data prepared.')

if __name__=='__main__':main()
