"""M4/M5 batch 3 receipts. Only the actual manual launcher creates each isolated game.
Run the listed IDs, not a synthetic substitute. A failed/partial run remains in its own directory.
"""
from __future__ import annotations
import argparse, hashlib, json, re, shutil, subprocess, sys, time
from pathlib import Path
from m45_contract import ROOT, FROZEN, verify
from play_m3 import idle

CHECKS=ROOT/'tmp/checks'
def dump(path,data):
    temp=path.with_suffix('.new')
    temp.write_text(json.dumps(data,ensure_ascii=False,indent=2),encoding='utf8')
    temp.replace(path)
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def read(p):return json.loads(p.read_bytes())
def fail(errors,condition,message):
    if not condition:errors.append(message)

def check_model(d,c,mode):
    errors=[];runs=[];builds=d.get('builds',[])
    if len(builds)!=1:return {'errors':['missing unique actual model build']}
    b=builds[0];q=b.get('qualification',{});entries=q.get('entries',[])
    expected=len(c['wave']['waves'])
    fail(errors,b.get('candidate_id')==c['candidate_id'],'different candidate_id')
    fail(errors,len(entries)==expected,'missing actual per-wave receipts')
    for j,e in enumerate(entries):
        fail(errors,e.get('wave')==j+1 and e.get('actual',-1)==e.get('queue') and e['actual']>=15,'actual-wave-count/W'+str(j+1))
        fail(errors,e['same_tick']==0 and not e['unforced_pairs'] and not e['unforced_frames'],'entrance-overlap/W'+str(j+1))
    if c['brief']['goal_kind']=='dual':
        fail(errors,q.get('home',[{}])[0].get('kind')=='dual','independent basket goals')
    else:
        homes=q.get('home',[])
        fail(errors,len(homes)==(6 if c['brief']['region']=='snow' else 5) and all(x.get('valid') for x in homes),'per-region warehouse skins')
    if mode in ('models','original-range'):
        for r in d.get('natural',[]):
            phase=r['phase'];w=r['waves'];retry=r.get('retry',{})
            fail(errors,phase in ('victory','defeat'),'unresolved '+r['policy'])
            if phase=='defeat':
                fail(errors,retry.get('phase')=='prep' and retry.get('wave')==0 and retry.get('guards')==0,'retry after '+r['policy'])
            elif phase=='victory':fail(errors,len(w)==expected,'partial victory')
            runs.append({'policy':r['policy'],'phase':phase,'hp':r['hp'],'retry':retry,'reason':(w[-1].get('goal',{}).get('result') or ('warehouse_lost' if phase=='defeat' and r['hp']<=0 else phase)) if w else 'no wave','defeat_wave':w[-1]['wave'] if phase=='defeat' and w else None,'start_food':r['start_food'],'ending_food':r['grain'],'guard_impact':r.get('guard_impact',{}),'first_guard_hits':r.get('first_real_guard_hits',{}),'treasure_breaks':r.get('real_chest_breaks',{}),'actions':[[a for a in wave['actions'] if a and a[0] in ('recruit','open','evolve')] for wave in w]})
        fail(errors,any(r['phase']=='victory' for r in runs),'no verified normal-grain winning strategy')
    return {'errors':errors,'waves':len(entries),'direct':sum(x['actual'] for x in entries),'same_tick':sum(x['same_tick'] for x in entries),'unforced_pairs':sum(len(x['unforced_pairs']) for x in entries),'external_frames':sum(x['external_frames'] for x in entries),'region':c['brief']['region'],'kind':c['brief']['goal_kind'],'home':q.get('home'),'effective_guard_ranges':q.get('real_guard_stats'),'special':list(q.get('special_checks',{})),'normal':runs}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('mode',choices=['models','build','original-range','protected','window','special','treasure','pressure18','pressure24'])
    p.add_argument('ids',nargs='+');p.add_argument('--stage',type=Path)
    p.add_argument('--published',action='store_true',help='exercise actually selected public menu via its stdin')
    opt=p.parse_args()
    if opt.stage and opt.published:p.error('staging is not published')
    keys=[]
    for key in opt.ids:
        if not re.fullmatch(r'Q(?:0[1-9]|[12][0-9]|30)(?:-[ABC])?',key):p.error('invalid candidate name '+key)
        keys.extend([key+'-'+k for k in 'ABC'] if '-' not in key else [key])
    if len(set(keys))!=len(keys):p.error('duplicate runs in one suite')
    src=opt.stage.resolve() if opt.stage else FROZEN
    if opt.stage and (CHECKS.resolve() not in src.parents or not src.is_dir()):p.error('stage must be an existing isolated evidence subdirectory')
    out=CHECKS/('m45-batch3-'+opt.mode+'-'+str(time.time_ns()));out.mkdir()
    review=CHECKS/'m45-reviewed';review.mkdir(exist_ok=True)
    rows=[]
    print(out,flush=True)
    args=({'models':['--battle','--qualify'],'build':['--build','--qualify'],'original-range':['--battle','--qualify','--original-range'],'protected':['--battle','--outpost-policy'],'window':['--check','batch3'],'special':['--check','special'],'treasure':['--check','large-treasure']}|{i:['--check',i] for i in ('pressure18','pressure24')})[opt.mode]
    for key in keys:
        if not idle():raise RuntimeError('another game is running; leave it alone')
        path=src/(key+'.json')
        if opt.stage and not path.is_file():path=src/key.split('-')[0]/(key+'.json')
        if not path.is_file():raise ValueError('authorized frozen file not found: '+str(path))
        c=read(path);verify(c);h=sha(path)
        if c['id']!=key:raise ValueError('filename does not match frozen ID')
        qid=c['qid'];base=[sys.executable,'-B','-X','utf8',str(ROOT/'tools/play_m45.py')]
        if opt.stage:
            imported=review/(key+'-batch3-'+h[:16]+'.json')
            if not imported.exists():shutil.copyfile(path,imported)
            if sha(imported)!=h:raise ValueError('stage collision')
            base+=['--candidate-file',str(imported)]
        elif not opt.published:base.append(key)
        before={p.name for p in CHECKS.glob('m45-'+qid+'-*')}
        started=time.monotonic()
        with (out/(key+'.log')).open('wb') as stream:
            cp=subprocess.run(base+args,cwd=ROOT,input=(key+'\n').encode() if opt.published else None,stdout=stream,stderr=subprocess.STDOUT)
        new=[p for p in CHECKS.glob('m45-'+qid+'-*') if p.name not in before]
        if len(new)!=1:
            raise RuntimeError('expected one fresh launcher evidence directory: '+str([p.name for p in new]))
        run=new[0];record=run/('m45_battle.json' if ('--qualify' in args or '--outpost-policy' in args) else 'm45_play.json')
        d=read(record) if record.is_file() else {}
        exited=idle();errors=list(d.get('failures',[]))
        fail(errors,record.is_file() and d.get('complete'),'no completed engine receipt')
        fail(errors,cp.returncode==0,'launcher exit '+str(cp.returncode))
        fail(errors,sha(run/'candidate.json')==h,'exact source SHA mismatch')
        fail(errors,exited,'engine still running')
        info={}
        if '--qualify' in args and d:info=check_model(d,c,opt.mode);errors+=info.pop('errors')
        elif opt.mode=='protected' and d:
            trials=d.get('natural',[])
            good=next((n for n in trials if n.get('protected_win') and n['phase']=='victory' and n['hp']>0 and n['outpost_hp']>0),None)
            fail(errors,bool(good),'no verified full-run win with surviving scout in tried legal policies')
            info={'kind':'outpost','tries':[{k:n.get(k) for k in ('policy','phase','start_food','hp','outpost_hp','protected_win','opening')} for n in trials]}
        else:
            images=sorted(f.name for f in run.glob('*.png'));ready=d.get('ready',{})
            fail(errors,len(images)>0 and ready.get('native') and ready.get('candidate_id')==c['candidate_id'],'no native capture of exact candidate')
            info={'screenshots':images,'kind':c['brief']['goal_kind']}
            if opt.mode=='window':
                info['native_actions']=ready.get('batch3_window')
                fail(errors,bool(info['native_actions'] and info['native_actions'].get('roles') and info['native_actions'].get('frames')),'no real recruit and enemy capture')
            if opt.mode=='treasure':
                info['large_treasure']=ready.get('large_treasure',{})
                t=info['large_treasure'];fail(errors,t.get('real_arrow') is True and len(t.get('feet',[]))==4 and t.get('hp',0)>=50,'four actual feet and a visible paid-guard arrow')
            if opt.mode.startswith('pressure'):
                info['pressure']={k:v for k,v in ready.get('pressure',{}).items() if k not in ('frames','profile_live_frames')}
                pr=info['pressure']
                fail(errors,pr.get('within_threshold') is True and len(pr.get('transactions',[]))==int(opt.mode[-2:]),'rich pressure: P95/real roster failed')
        row={'id':key,'mode':opt.mode,'source_sha256':h,'candidate_id':c['candidate_id'],'trace':run.relative_to(ROOT).as_posix(),'runtime_s':round(time.monotonic()-started,2),'assertions':sum(isinstance(x,dict) and 'ok' in x for x in d.get('steps',[])),'exited':exited,'details':info,'errors':errors}
        rows.append(row)
        dump(out/'index.json',{'mode':opt.mode,'selected':keys,'actual_menu_stdin':opt.published,'runs':rows,'scope':'normal-grain model, native window, and rich pressure are separate; no project-owner playtest claimed'})
        print(key,round(time.monotonic()-started,1),'s',len(errors),'errors',errors[:2],row['trace'],flush=True)
        if not exited or not record.is_file() or not d.get('complete'):
            print('aborting queue after incomplete run; previous evidence preserved',flush=True);break
    return int(len(rows)!=len(keys) or any(r['errors'] for r in rows))
if __name__=='__main__':raise SystemExit(main())

