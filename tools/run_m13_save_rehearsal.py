"""Run Python synthetic rehearsals; optional --native serial Godot in 4 new OS dirs.
All outputs scoped to repository scratch; no override to import/export real profiles.
"""
import argparse,base64,datetime,io,json,os,sqlite3,time,unittest
from pathlib import Path
from m13_migration import CASES,ROOT,PINNED,Journal,blob,build_rehearsal,digest,synthetic_source
from m13_economy_sim import projection
import test_m13_migration as checks

def run(native=False):
    run_id='m13-save-'+str(time.time_ns());d=ROOT/'tmp/checks'/run_id;d.mkdir(parents=True)
    ev=ROOT/'design/garden-guard/m13/evidence/save';ev.mkdir(parents=True,exist_ok=True)
    def write(p,x):p.write_text(json.dumps(x,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    rows=[];results=[];j=Journal(d)
    for c in CASES:
        src=synthetic_source(c)
        if c in ('new','tutorial'):
            raw=(ROOT/'tools/fixtures/m13'/('s5_model_fresh.json' if c=='new' else 'm12_tutorial.json')).read_bytes()
        else:raw=blob(src)
        p,r=build_rehearsal(c);s=j.import_bytes(c,raw);r['original_bytes_sha256']=digest(raw)
        r['roundtrip_bytes_identical']=j.rollback_bytes(c)==raw;r['matches_playable_import']=s==p
        if not (r['roundtrip_bytes_identical'] and r['matches_playable_import']):raise RuntimeError(c)
        rows.append({'case':c,'source_sha256':digest(raw),'source_b64':base64.b64encode(raw).decode(),'progress':p})
        results.append(r)
    j.close()
    # A real disk-close/reopen rather than a second SQL query on the same connection.
    j=Journal(d);ok=all(j.read(r['case'])==r['progress'] and digest(j.rollback_bytes(r['case']))==r['source_sha256'] for r in rows);j.close()
    if not ok:raise RuntimeError('reopen')
    write(d/'synthetic-bundle.json',{'schema':'m13.synthetic-rehearsal/1','rows':rows})
    suites=unittest.defaultTestLoader.loadTestsFromModule(checks);log=io.StringIO()
    rr=unittest.TextTestRunner(stream=log,verbosity=2).run(suites)
    (d/'unittest.txt').write_text(log.getvalue(),encoding='utf8')
    audit={'run':str(d.relative_to(ROOT)),'utc':datetime.datetime.now(datetime.timezone.utc).isoformat(),
           'test_count':rr.testsRun,'passed':rr.wasSuccessful(),'disk_reopen_7':ok,'fixtures':PINNED,
           'rows':results,'python_test_log':log.getvalue(),'scope':'offline synthetic sqlite + mappings, NOT an original Godot save validation'}
    write(d/'save-economy-tests.json',audit)
    e=projection();write(d/'economy-300.json',e)
    if not rr.wasSuccessful():raise RuntimeError(log.getvalue())
    write(ev/'save-economy-tests.json',audit);write(ev/'economy-300.json',e)
    print(run_id,rr.testsRun,'Python tests; 7 disk reopen + exact rollback; godot_requested:',native,flush=True)
    if native:
        from run_s5_runtime import run as native_run
        prev=os.environ.get('GARDEN_GUARD_REPORT_DIR');os.environ['GARDEN_GUARD_REPORT_DIR']=str(d)
        try:
            native_run('m13_migration_validation',timeout=75)
            rep=d/'m13_migration_validation.json';raw=json.loads(rep.read_text('utf8'))
            if not raw.get('assertions',0) or raw.get('failures'):raise RuntimeError('native migration check failed')
            write(ev/'m13-native-save.json',{'run':str(d.relative_to(ROOT)),**raw})
        finally:
            if prev is None:os.environ.pop('GARDEN_GUARD_REPORT_DIR',None)
            else:os.environ['GARDEN_GUARD_REPORT_DIR']=prev
    return d
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--native',action='store_true');run(p.parse_args().native)
