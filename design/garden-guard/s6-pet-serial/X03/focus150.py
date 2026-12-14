"""T15b focused evidence. Temporary render script pins to 150%; no tolerance or asset edits."""
import os, sys, time
from native import idle, dump, read, sha, BASE, HERE, EXE, ROOT, desktop_lock, launch

def main():
    assert not sys.flags.optimize and sys.argv[1:]==['--test-user']
    stage=BASE/('S6-X03-focus150-'+str(time.time_ns()))
    stage.mkdir()
    print(stage,flush=True)
    script=stage/'focus.gd'
    source=(HERE.parent/'T15b/native.gd').read_text('utf8')
    replacements=[
      ('get_script().resource_path.get_base_dir().path_join("../T14/outline.json")',
       '"'+(HERE.parent/'T14/outline.json').as_posix()+'"'),
      ('[100] if args[1]=="preview" else [100,50,75,150,200,300]','[150]'),
      ('if percent==100 or page==0:','if page in [0,3,4]:'),
      ('\t\tif index==0:', '''\t\tif row==0:
\t\t\tvar dump:=FileAccess.open(folder.path_join(PAGES[page]+"-"+id+".rgba"),FileAccess.WRITE)
\t\t\tdump.store_buffer(im.get_data())
\t\t\tdump.close()
\t\tif index==0:''')]
    for a,b in replacements:
        assert source.count(a)==1
        source=source.replace(a,b)
    script.write_bytes(source.encode('utf8'))
    env=dict(os.environ,GARDEN_GUARD_REPORT_DIR=str(stage))
    for k in ('APPDATA','LOCALAPPDATA','TEMP','TMP'):
        (stage/k.lower()).mkdir()
        env[k]=str(stage/k.lower())
    cmd=[EXE,'--path',str(ROOT/'game'),'--resolution','268x282','--audio-driver','Dummy',
         '--accessibility','disabled','--script',str(script),'--quit-after','900','--',str(stage),'native','--test-user']
    with desktop_lock():
        idle()
        try:
            code=launch(cmd,env,stage,95)
        finally:
            idle()
    log=(stage/'engine.log').read_text('utf8',errors='replace')
    print(log[-540:],code,flush=True)
    result=read(stage/'result.json')
    orig={a['case']:a for a in read(HERE.parent/'T15b/native-result.json')['samples']}
    diff=[v for v in result['samples'] if orig[v['case']]!=v]
    files={p.name:sha(p) for p in stage.glob('*.rgba')}
    assert len(files)==18 and len(result['samples'])==54
    for v in result['samples']:
        _,actor,page,desk=v['case'].split('/')
        if actor=='claude':
            assert files[page+'-'+desk+'.rgba']==v['sha256']
    dump(stage/'report.json',{'samples':len(result['samples']),'changed':diff,'sha256':files})
    if code or 'ERROR:' in log or 'WARNING:' in log or result['failures'] or diff:
        raise SystemExit('STOP '+str(stage))
if __name__=='__main__':main()
