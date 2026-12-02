"""Real-engine S3 fault injection for new actors and effect slices."""
import argparse
import json
import shutil
import tempfile
from pathlib import Path
from check_s3 import S3Checker
from tests.fixtures import prune_scratch
ROOT=Path(__file__).resolve().parents[1]
def main():
    prune_scratch()
    parser=argparse.ArgumentParser();parser.add_argument('--godot',required=True);args=parser.parse_args()
    scratch=ROOT/'tmp/checker-tests';scratch.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='s3-',dir=scratch) as tmp:
        root=Path(tmp)
        for folder in ['game','research/garden-guard','research/brown-bunny','research/shared-assets/fonts','design/garden-guard']:
            shutil.copytree(ROOT/folder,root/folder,ignore=shutil.ignore_patterns('.godot','*.pdf'))
        (root/'tools').mkdir()
        (root/'tools/tests').mkdir()
        shutil.copyfile(ROOT/'tools/tests/s2_runtime_fixture.zip',root/'tools/tests/s2_runtime_fixture.zip')
        for name in ['asset_policy.json','policy_garden_guard.json','policy_garden_guard_full.json','policy_garden_guard_s3.json','check_godot_assets.gd']:
            shutil.copyfile(ROOT/'tools'/name,root/'tools'/name)
        good=S3Checker(root).run(True,args.godot)
        assert good['ok'],json.dumps(good,ensure_ascii=False)
        assert good['stages']['godot']['animations']==39 and good['stages']['godot']['frames']==115
        print('PASS: S3 39 clips / 115 frames accepted',flush=True)
        path=root/'game/assets/animations/garden_guard/s3/mushroom.tres';original=path.read_text('utf8')
        cases={
            'new actor source':original.replace('/actors/mushroom/attack.png','/actors/bell/attack.png'),
            'new actor slice':original.replace('128, 128)','128, 64)',1),
            'new actor speed':original.replace('"speed": 8.0','"speed": 99.0',1),
        }
        for name,broken in cases.items():
            assert broken!=original;path.write_text(broken,'utf8');result=S3Checker(root).run(True,args.godot)
            assert not result['ok'] and any(e['code']=='godot_resource' for e in result['errors']),(name,result)
            print('PASS: rejected '+name,flush=True)
        path.write_text(original,'utf8')
        path=root/'game/assets/animations/garden_guard/s3/fx_bell_wave.tres';original=path.read_text('utf8')
        for name,broken in {'effect source':original.replace('bell_wave.png','spore_burst.png'),'effect cell':original.replace('128, 128)','64, 128)',1),'effect loop':original.replace('"loop": false','"loop": true',1)}.items():
            path.write_text(broken,'utf8');result=S3Checker(root).run(True,args.godot)
            assert not result['ok'] and any(e['code']=='godot_resource' for e in result['errors']),(name,result)
            print('PASS: rejected '+name,flush=True)
if __name__=='__main__':main()
