"""Scoped compatibility for Dec20's render-only sluice rollout; never certifies a mixed batch."""
from pathlib import Path
from hashlib import sha256
import json,inspect,sys,re,difflib
from run_s7_campaign_curve_audit import ROOT,PROJECT,bundle,sha
W=ROOT/'tmp/checks/campaign-curve-20261220'
OLD=W/'v2-legal-001/project/scripts/garden_guard'
NEW=PROJECT/'scripts/garden_guard'
EXPECTED_OLD='e746035ae9a8712d32c0048a246df1aa35102af1ead73b97553d178bfedfd382'
IDS=['G014','G152','G292']
def rd(p):return json.loads(p.read_text('utf-8-sig'))
def blocks(p):
    groups={'preamble':[]}; current='preamble'
    for line in p.read_text('utf-8-sig').splitlines():
        m=re.match(r'^(?:static )?func (\w+)\(',line)
        if m:current=m[1];groups[current]=[]
        if line.lstrip().startswith('#') or not line.strip():continue
        groups[current].append(line)
    return groups
def main():
    o=bundle(OLD.glob('*.gd'));n=bundle(NEW.glob('*.gd'));assert o==EXPECTED_OLD
    old={p.name:p for p in OLD.glob('*.gd')};new={p.name:p for p in NEW.glob('*.gd')}
    assert set(new)-set(old)=={'s7_sluice_river.gd'} and not set(old)-set(new)
    files=[k for k in sorted(set(new)&set(old)) if sha(old[k])!=sha(new[k])]
    assert set(files)=={'s5_main_view.gd','s7_sluice_inset_art.gd','s7_sluice.gd'},files
    scopes={}
    for k in files:
        a,b=blocks(old[k]),blocks(new[k]);scopes[k]=sorted(x for x in set(a)|set(b) if a.get(x)!=b.get(x))
    assert set(scopes['s7_sluice.gd'])=={'uses_inset_art','uses_contiguous_water','paint_auto_water','paint_pool'},scopes
    assert set(scopes['s7_sluice_inset_art.gd'])<={'preamble','ready','paint_water'},scopes
    assert set(scopes['s5_main_view.gd'])=={'_process','build_battlefield','preamble','refresh','refresh_sluice_river'},scopes
    proofs=[];post=W/'render-switch-post';prior=W/'baseline-v2'
    for k in IDS:
        for pro in ['A','C']:
            for st in [0,1]:
                f=f'{k}-{pro}-{st}.json';xs=[rd(z/'raw'/f) for z in [prior,post]]
                diffs=[p for p in set(xs[0])|set(xs[1]) if p!='compute_ms' and xs[0].get(p)!=xs[1].get(p)]
                assert not diffs,(k,pro,st,diffs)
                proofs.append([f,sha(prior/'raw'/f),sha(post/'raw'/f)])
    vb=list((post/'batches').glob('*/verified.json'))
    matched={i for p in vb for i in rd(p)['ids'] if rd(p.parent/'input.json')['guard_code']==n}
    assert set(IDS)<=matched
    source_folder=W/'render-only-source-diff';source_folder.mkdir(exist_ok=True)
    for k in files:
        (source_folder/(k+'.diff')).write_text(''.join(difflib.unified_diff(old[k].read_text('utf-8-sig').splitlines(True),new[k].read_text('utf-8-sig').splitlines(True),k+' old',k+' new')),encoding='utf8')
    entry={'old_guard_code':o,'current_guard_code':n,'world_sha':sha(PROJECT/'data/campaign_s7/world.json'),'config_sha':rd(vb[0].parent.joinpath('input.json'))['configuration_sha'],'old_source_project':str(OLD),'change_scope':scopes,'new_visual_only_files':['s7_sluice_river.gd','s7_sluice_contiguous_surface.gdshader'],'paired_identical_except_compute_ms':proofs,'affected_run':'G150-G158-1797755526008553200 not certified; all its raw battles are archived and rerun after switch','matched_ids':IDS}
    (W/'render-equivalence.json').write_text(json.dumps(entry,ensure_ascii=False,indent=2),encoding='utf8')
    print('render switch certified',n,len(proofs),'identical fights',scopes)
if __name__=='__main__':main()
