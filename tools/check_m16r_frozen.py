"""Compare actual M16R gzip payloads to pre-revision evidence, not just outer stamps."""
import argparse,json,gzip,hashlib
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
BASE=ROOT/'design/garden-guard/m16/revision/evidence/baseline'
def canon(v):return json.dumps(v,ensure_ascii=False,sort_keys=True,separators=(',',':')).encode()
def sha(b):return hashlib.sha256(b).hexdigest()
def h(v):return sha(canon(v))
def check():
    pre=json.loads((BASE/'pre-revision-business-hashes.json').read_bytes());norm=json.loads((BASE/'normalized-business.json').read_bytes());rows={};errors=[]
    idx=json.loads((ROOT/'game/data/m14/index.json').read_bytes());direct=0;waves=0
    for gid,previous in pre['levels'].items():
        mo={};row={}
        for part in ('map','packet'):
            b=(ROOT/f'game/data/m14/levels/{gid}.{part}.bin').read_bytes();mo[part]=json.loads(gzip.decompress(b));row[part]=[k for k in sorted(set(previous[part]['keys'])|set(mo[part])) if previous[part]['keys'].get(k)!=h(mo[part][k]) if k in mo[part]] if set(previous[part]['keys'])<=set(mo[part]) else ['removed keys']
            if any(k not in mo[part] for k in previous[part]['keys']):errors.append(gid+' removed top-level '+part)
            row[part+'_bytes_changed']=sha(b)!=previous[part]['raw']
        m,p=mo['map'],mo['packet'];d=dict(p);d.pop('effective_id')
        for group,key in norm['ancestors'].items():d[group]=dict(d[group]);d[group].pop(key)
        counts=[len(w['spawns']) for w in m['wave']['waves']];waves+=len(counts);direct+=sum(counts)
        if idx['maps'][gid]['direct_before_choices']!=sum(counts) or idx['maps'][gid]['waves']!=len(counts):errors.append(gid+' index count differs')
        if gid!='G003':
            if h(m)!=previous['map']['canonical']:errors.append(gid+' map changed')
            if h(d)!=norm['maps'][gid]:errors.append(gid+' non-ancestry packet business changed')
        else:
            if set(row['map'])!={'wave','hashes'}:errors.append('G003 unapproved map fields '+str(row['map']))
            hashes=dict(m['hashes']);hashes.pop('wave')
            if h(hashes)!=norm['G003_other_map_hashes']:errors.append('G003 non-wave map hashes changed')
            preserve={k:v for k,v in d.items() if k not in ('wave','source_candidate_digest','m9','m11','trial_v5','native','m16_tutorial')};preserve['native_static']={k:v for k,v in d['native'].items() if k!='wave_spawns'};preserve['m9_static']={k:v for k,v in d['m9'].items() if k!='rhythm'};preserve['m11_static']={k:v for k,v in d['m11'].items() if k!='waves'};preserve['v5_static']={k:v for k,v in d['trial_v5'].items() if k not in ('source_digest','wave_counts')}
            if h(preserve)!=norm['G003_unchanged_fields_sha256']:errors.append('G003 unrelated business fields changed')
            if counts!=[5,5,5,7] or p['native']['wave_spawns']!=[w['spawns'] for w in m['wave']['waves']] or p['wave']['waves']!=m['wave']['waves']:errors.append('G003 actual queue mismatch')
        rows[gid]={**row,'counts':counts}
    if direct!=52413 or waves!=2651:errors.append('unexpected total')
    protect={k:sha((ROOT/k).read_bytes())==v for k,v in pre['preexisting_protected'].items()}
    return {'schema':'gg.m16r-frozen-contract/1','errors':errors,'maps':len(rows),'business_unchanged_except_G003':not errors,'waves':waves,'direct_before_choices':direct,'preexisting_file_bytes_identical':protect,'rows':rows}
if __name__=='__main__':
    ap=argparse.ArgumentParser();ap.add_argument('--evidence',action='store_true');args=ap.parse_args();r=check()
    if args.evidence:(BASE.parent/'frozen-comparison.json').write_bytes(canon(r))
    print(json.dumps({k:v for k,v in r.items() if k!='rows'},ensure_ascii=False));raise SystemExit(bool(r['errors']))
