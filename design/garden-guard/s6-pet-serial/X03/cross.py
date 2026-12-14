from pathlib import Path
import os,subprocess,sys,time,json
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[3]
sys.path.insert(0,str(ROOT/'tools'))
from native import idle,dump,read,sha,BASE

def invoke(out,script,args):
    idle()
    result=subprocess.run([sys.executable,'-B','-X','utf8',str(script),*args],cwd=ROOT,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
    (out/'console.log').write_bytes(result.stdout)
    idle()
    text=result.stdout.decode('utf8',errors='replace')
    print(text[-750:],flush=True)
    if result.returncode:raise SystemExit('STOP '+str(out))
    loc=Path(text.splitlines()[0])
    if loc.name in ('native_pet','native_typing'):loc=loc.parent
    assert loc.is_relative_to(BASE)
    return loc

def main():
    assert sys.flags.optimize==0 and sys.argv[1:]==['--test-user']
    out=BASE/('S6-X03-cross-'+str(time.time_ns()))
    out.mkdir()
    print(out,flush=True)
    rows={}
    for card in ['X01','X02']:
        for mode in ['logic','native']:
            slug=card+'-'+mode
            stage=out/slug
            stage.mkdir()
            if mode=='logic':
                loc=invoke(stage,HERE.parent/card/'verify.py',['logic'])
                logic=loc.name
            else:
                loc=invoke(stage,HERE/'native.py',[card,logic,'--test-user'])
            reports={}
            for result in loc.glob('*/result.json'):
                info=read(result)
                assert not info.get('failures') and not info.get('worker_live')
                reports[result.parent.name]={'assertions':info['assertions'],'sha256':sha(result),
                        'images':{p.name:sha(p) for p in sorted(result.parent.glob('*.png'))}}
                if mode=='native':
                    life=read(result.with_name('lifetime.json'))
                    assert life['desktop_closed'] and life['engine_exited'] and life['exit_code']==0
            assert len(reports)=={'X01-logic':6,'X02-logic':3,'X01-native':2,'X02-native':3}[slug]
            print(slug,loc.name,sum(r['assertions'] for r in reports.values()),flush=True)
            rows[slug]={'folder':loc.name,'reports':reports}
            dump(out/'cross.json',rows)
if __name__=='__main__':main()
