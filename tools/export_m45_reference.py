"""Export accepted B2/N floor queues using one isolated, headless game process."""
import json, os, time, sys
from pathlib import Path
import play_m3
import run_s5_runtime as rt


def main():
    exe=next((p for p in (Path(rt.GODOT),Path('D:/godot/Godot_v4.7.2-stable_win64_console.exe')) if p.is_file()),None)
    if not exe: raise RuntimeError('Godot 4.7.2 console required')
    if not play_m3.idle(): raise RuntimeError('Another Godot instance is running. Not started.')
    rt.GODOT=str(exe)
    out=rt.ROOT/'tmp/checks'/('m45-reference-'+str(time.time_ns()))
    os.environ['GARDEN_GUARD_REPORT_DIR']=str(out)
    batch2='--batch2' in sys.argv
    try: rt.run('m45_reference_test',False,['--preview','--rework']+(['--batch2'] if batch2 else []),timeout=90)
    finally:
        if not play_m3.idle():raise RuntimeError('Godot process has not exited')
    result=json.loads((out/'m45_reference_test.json').read_text(encoding='utf-8'))
    if result['failures'] or len(result['references'])!=(5 if batch2 else 3) or not result['assertions']:raise RuntimeError('Reference export failed')
    dest=rt.ROOT/'game/tests/m45_reference';dest.mkdir(exist_ok=True)
    for name,ref in result['references'].items():
        assert name in (('Q04','Q05','Q06','Q07','Q08') if batch2 else ('Q01','Q02','Q03')) and all(len(w['spawns'])>=15 for w in ref['waves'])
        (dest/(name+'.json')).write_text(json.dumps(ref,ensure_ascii=False,indent=1)+'\n',encoding='utf-8')
    print(out)

if __name__=='__main__':main()
