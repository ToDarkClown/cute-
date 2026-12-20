from pathlib import Path
import argparse,json,hashlib
W=Path('tmp/checks/campaign-curve-20261220')
def rd(p):return json.loads(p.read_text(encoding='utf-8-sig'))
def canon(d):return json.dumps(d,ensure_ascii=False,sort_keys=True,separators=(',',':')).encode()
def main():
 ap=argparse.ArgumentParser();ap.add_argument('--label',required=True);ap.add_argument('--mapping',nargs='+',required=True,help='GNNN:reference-label');ap.add_argument('--allow-level-signature-only',action='store_true');ap.add_argument('--out-name',default='exact-candidates-reproduced.json');args=ap.parse_args()
 dest=W/args.label;rows={};ids=dict(s.split(':',1) for s in args.mapping);worlds={rd(p.parent/'input.json')['world_sha'] for p in (dest/'batches').glob('*/verified.json')}
 assert len(worlds)==1
 for id,label in ids.items():
  assert any(id in rd(p)['ids'] for p in (W/label/'batches').glob('*/verified.json')),id
  rows[id]=[]
  for profile in ('A','C'):
   for style in (0,1):
    n=f'{id}-{profile}-{style}.json';o=dest/'raw'/n;q=W/label/'raw'/n;x=rd(o);y=rd(q);x.pop('compute_ms');y.pop('compute_ms');new_sha=x['level_sha'];old_sha=y['level_sha']
    if args.allow_level_signature_only:x.pop('level_sha');y.pop('level_sha')
    delta=[k for k in x.keys()|y.keys() if x.get(k)!=y.get(k)];assert not delta,(n,delta)
    rows[id].append({'group':profile,'style':style,'official_raw':str(o.relative_to(W)),'trial_raw':str(q.relative_to(W)),'source_level_sha':new_sha,'reference_level_sha':old_sha,'gameplay_json_sha':hashlib.sha256(canon(x)).hexdigest()})
 ignored=['compute_ms']+(['level_sha'] if args.allow_level_signature_only else [])
 (dest/args.out_name).write_text(json.dumps({'ignored_fields':ignored,'no_other_exclusions':True,'official_world':next(iter(worlds)),'matched':4*len(rows),'rows':rows},indent=2,ensure_ascii=False),encoding='utf-8')
 print('Exact combat rows',4*len(rows),'ignored',ignored)
if __name__=='__main__':main()
