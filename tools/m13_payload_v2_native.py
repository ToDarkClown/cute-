"""Short real M13 native payload decoder check; browser/game code remains unaffected."""
from pathlib import Path
import play_m13 as P
def run():
    if not P.play_m3.idle():raise RuntimeError('Godot active')
    orig=P.rt.run_guarded
    def guarded(cmd,**kwargs):
        args=list(cmd);i=args.index('--script')+1
        if args[i]!='res://tests/m13_play.gd' or '--test-user' not in args or '--m13' not in args:raise RuntimeError('unexpected host')
        args[i]='res://tests/m13_payload_v2_probe.gd';return orig(args,**kwargs)
    try:
        P.rt.run_guarded=guarded
        for gid in ['G001','G143']:
            if P.main([gid,'--check','opening'])!=0:raise RuntimeError(gid)
            if not P.play_m3.idle():raise RuntimeError('Godot did not exit')
    finally:P.rt.run_guarded=orig
if __name__=='__main__':run()
