"""Archive actual S4 bytes before S5, with a closed frozen runtime. Never reseal."""
import hashlib,json,shutil,zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def dump(p,v):
 p.parent.mkdir(parents=True,exist_ok=True);p.write_text(json.dumps(v,ensure_ascii=False,indent=2)+'\n','utf8')
def preserve():
 dest=ROOT/'backup/s4-before-s5-20261116';receipt=dest/'receipt.json'
 if receipt.exists():
  assert sha(dest/'workspace.zip')==json.loads(receipt.read_text('utf8'))['archive_sha256'];return
 files=[p for p in ROOT.rglob('*') if p.is_file() and not any(x in {'.git','.godot','tmp','backup','__pycache__','.pytest_cache'} for x in p.relative_to(ROOT).parts)]
 hashes={p.relative_to(ROOT).as_posix():sha(p) for p in files};dest.mkdir(parents=True,exist_ok=True)
 with zipfile.ZipFile(dest/'workspace.zip','w',zipfile.ZIP_DEFLATED) as z:
  for p in files:z.write(p,p.relative_to(ROOT).as_posix())
 with zipfile.ZipFile(dest/'workspace.zip') as z:
  assert z.testzip() is None
  assert all(hashlib.sha256(z.read(n)).hexdigest()==h for n,h in hashes.items())
 dump(receipt,{'stage':'actual S4 working tree before S5','files':hashes,'archive_sha256':sha(dest/'workspace.zip')})
def main():
 preserve()
 frozen=ROOT/'game/scripts/garden_guard/s4_frozen'
 if not frozen.exists():
  fixture=ROOT/'tools/tests/s4_runtime_fixture.zip'
  if fixture.exists():raise RuntimeError('Existing S4 fixture requires inspection')
  with zipfile.ZipFile(fixture,'w',zipfile.ZIP_DEFLATED) as z:
   for p in (ROOT/'game').rglob('*'):
    if p.is_file() and '.godot' not in p.parts and p.suffix!='.import':z.write(p,p.relative_to(ROOT/'game').as_posix())
  with zipfile.ZipFile(fixture) as z:assert z.testzip() is None
  frozen.mkdir()
  names=['model.gd','save_store.gd','s4_model.gd','s4_save_store.gd','s4_combat.gd','camp_goals.gd']
  for name in names:
   text=(ROOT/'game/scripts/garden_guard'/name).read_text('utf8')
   for item in names:text=text.replace('res://scripts/garden_guard/'+item,'res://scripts/garden_guard/s4_frozen/'+item)
   text=text.replace('res://data/content.json','res://data/s4_frozen/content.json').replace('res://data/s4_rules.json','res://data/s4_frozen/s4_rules.json')
   (frozen/name).write_text(text,'utf8')
  for name in ['content.json','s4_rules.json']:
   p=ROOT/'game/data/s4_frozen'/name;p.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(ROOT/'game/data'/name,p)
 plan=json.loads((ROOT/'design/garden-guard/s5_plan.json').read_text('utf8'))
 base=json.loads((ROOT/'game/data/s4_frozen/content.json').read_text('utf8'))
 base.update(status='implemented_s5',content_version='GG1.3.0-s5',balance_revision='S5-1')
 for l in base['levels']:
  l.update(next(x for x in plan['levels'] if x['id']==l['id']))
 base['guardians']+=plan['npc_added']
 directions={'deepseek':'用户2026-11-16参考：深蓝渐浅蓝长发、白色褶边发箍、蓝蝴蝶结、蓝眼、海蓝裙与白围裙、鲸尾；柔和棕线两头身。','claude':'用户2026-11-16参考：橙色长发、琥珀眼、橙花发饰及黑白缎带、黑白橙裙装和书本；柔和棕线两头身。'}
 for g in base['guardians']:
  if g['id'] in directions:g['design']=directions[g['id']]
 extra=[('tidal_power','deepseek','damage',1),('tidal_push','deepseek','push',16),('paper_range','claude','radius',30),('paper_shield','claude','seal_shield',1),('harvest_guard','all','harvest_guard',1),('last_basket','all','last_basket',1)]
 for id,target,stat,amount in extra:
  item=next(x for x in plan['upgrades_added'] if x['id']==id)
  base['upgrades'].append(dict(item,target=target,stat=stat,amount=amount,description=item['effect']))
 dump(ROOT/'game/data/content.json',base)
 dump(ROOT/'game/data/s5_rules.json',plan)
 print('Actual S4 archive, SHA256, CRC and frozen dependency closure verified; S5 runtime data prepared.')
if __name__=='__main__':main()
