"""M20 immutable campaign structure audit. No generation, save access or export."""
from pathlib import Path
import argparse, gzip, hashlib, json
ROOT=Path(__file__).resolve().parents[1]
EXPECTED_INDEX='0fa0e5a2d36f93447ca1a0e050c32ef331332ce2d86f468e9ebc2830e5f309e4'

def verify(root=ROOT):
    game=root/'game'
    index=(game/'data/m14/index.json').read_bytes()
    digest=hashlib.sha256(index).hexdigest()
    if digest!=EXPECTED_INDEX:raise ValueError('M20 must preserve approved campaign data identity')
    obj=json.loads(index)
    if set(obj['maps'])!={f'G{i:03d}' for i in range(1,301)}:raise ValueError('not all 300 approved maps')
    rows=[]
    for gid,row in sorted(obj['maps'].items()):
        actual={}
        for kind in ('map','packet'):
            meta=row[kind];uri=meta['path']
            if not uri.startswith('res://data/m14/levels/'):raise ValueError('unexpected catalog path '+uri)
            path=(game/uri[6:]).resolve()
            if not path.is_relative_to((game/'data/m14/levels').resolve()):raise ValueError('outside level root')
            raw=path.read_bytes()
            if (len(raw),hashlib.sha256(raw).hexdigest())!=(meta['bytes'],meta['sha256']):raise ValueError('changed '+gid+' '+kind)
            unpacked=gzip.decompress(raw)
            if len(unpacked)!=meta['expanded']:raise ValueError('wrong expanded size '+gid+' '+kind)
            actual[kind]=json.loads(unpacked)
        packet=actual['packet']; waves=packet['wave']['waves']; counts=[len(w['spawns']) for w in waves]
        if packet['id']!=gid or packet['candidate_id']!=row['candidate_id'] or len(counts)!=row['waves'] or sum(counts)!=row['direct_before_choices']:raise ValueError('wrong real packet identity or direct count '+gid)
        if gid>='G004' and min(counts)<15:raise ValueError('wave below approved floor '+gid)
        rows.append({'gid':gid,'candidate':row['candidate_id'],'waves':counts,'map_sha256':row['map']['sha256'],'packet_sha256':row['packet']['sha256']})
    waves=sum(len(r['waves']) for r in rows); direct=sum(sum(r['waves']) for r in rows)
    if (waves,direct)!=(2651,52413) or rows[2]['waves']!=[5,5,5,7]:raise ValueError('M20 must not change approved wave baseline')
    return {'schema':'m20.campaign-contract/1','index_sha256':digest,'map_count':len(rows),'waves':waves,'direct_before_choices':direct,'g003':rows[2]['waves'],'rows':rows,'scope':'Exact signed gzip map/packet bytes, actual scheduled direct rows. Not a playthrough or a count after legal nest choices.'}

def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--report',type=Path);args=parser.parse_args();r=verify()
    if args.report:
        args.report.parent.mkdir(parents=True,exist_ok=True);args.report.write_text(json.dumps(r,ensure_ascii=False,indent=2)+'\n','utf8')
    print({k:v for k,v in r.items() if k!='rows'})
if __name__=='__main__':main()
