"""Run the shipped editor/catalog validator once against many immutable JSON levels."""
from pathlib import Path
import argparse,os,json,time
from run_s7_campaign_curve_audit import ROOT,PROJECT,sha,check_empty
from studio_guard import desktop_lock
from run_s5_runtime import run
WORK=ROOT/'tmp/checks/campaign-curve-20261220'
def main():
    p=argparse.ArgumentParser()
    p.add_argument('--label',required=True);p.add_argument('--groups',nargs='*',default=[]);p.add_argument('--all-prototypes',action='store_true');p.add_argument('--manifest',type=Path);p.add_argument('--strict',action='store_true');a=p.parse_args()
    rows=[]
    def add(group,id,path):rows.append({'group':group,'id':id,'path':str(path.resolve()),'sha':sha(path)})
    world=json.loads((PROJECT/'data/campaign_s7/world.json').read_text('utf-8-sig'))
    for region in world['regions']:
        for chapter in region['chapters']:
            for e in chapter['levels']:add('baseline-v2',e['id'],PROJECT/e['path'][6:])
    groups=set(a.groups)
    if a.all_prototypes:groups.update(z.name for z in WORK.iterdir() if (z/'maps').is_dir())
    for group in sorted(groups):
        folder=WORK/group/'maps'
        if not folder.is_dir():raise RuntimeError('Missing candidate maps: '+str(folder))
        for path in sorted(folder.glob('G*.json')):add(group,path.stem.upper(),path)
    if a.manifest:
        for e in json.loads(a.manifest.read_text('utf-8-sig')):add(e['group'],e['id'],Path(e['path']))
    dest=WORK/a.label;dest.mkdir(parents=True,exist_ok=True)
    src=dest/('inputs-'+str(time.time_ns())+'.json');src.write_text(json.dumps(rows,ensure_ascii=False),encoding='utf8')
    os.environ['GARDEN_GUARD_REPORT_DIR']=str(dest)
    with desktop_lock():
        check_empty();run('s7_curve_catalog_audit',extra=[str(src)],timeout=150);check_empty()
    data=json.loads((dest/'s7_curve_catalog_audit.json').read_text('utf8'))
    assert len(rows)==len(data['rows'])
    groups={}
    for item in data['rows']:
        counts=groups.setdefault(item['group'],[0,0]);counts[bool(item['error'])]+=1
    print('Counts [valid, invalid] by group: '+json.dumps(groups,ensure_ascii=False),flush=True)
    if groups.get('baseline-v2')!=[300,0] or (a.strict and data['invalid']):raise SystemExit(3)
if __name__=='__main__':main()
