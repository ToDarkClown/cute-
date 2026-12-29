"""Integration smoke checks against an isolated resource-only Godot fixture."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, str(Path(__file__).resolve().parent / "tests"))
from fixtures import create_game_fixture, workspace_fixture
from check_assets import Checker
from check_garden_guard import GardenChecker
from s1_fixture import install_s1_runtime
from s2_fixture import install_s2_runtime


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--headless-only", action="store_true", help="skip the native S1 window regression")
    args = parser.parse_args()
    temporary, root = workspace_fixture()
    try:
        game = create_game_fixture(root)
        good = Checker(root).run(require_game=True, godot=args.godot)
        assert good["ok"], json.dumps(good, ensure_ascii=False, indent=2)
        assert good["stages"]["godot"]["animations"] == 7
        assert good["stages"]["godot"]["frames"] == 25
        print("PASS: valid 7-clip / 25-frame resources accepted by Godot")
        p = game / "assets/animations/bunny_legacy.tres"
        original = p.read_text(encoding="utf8")
        cases = {
            "wrong slice height": original.replace('128, 64)', '128, 128)', 1),
            "wrong speed": original.replace('"speed": 4.0', '"speed": 99.0', 1),
            "wrong relative duration": original.replace('"duration": 1.0', '"duration": 2.0', 1),
            "wrong loop": original.replace('"loop": true', '"loop": false', 1),
            "wrong atlas source": original.replace('atlas = ExtResource("1")', 'atlas = ExtResource("2")', 1),
        }
        for label, broken in cases.items():
            assert broken != original
            p.write_text(broken, encoding="utf8")
            result = Checker(root).run(require_game=True, godot=args.godot)
            assert not result["ok"] and any(e["code"] == "godot_resource" for e in result["errors"]), (label, result)
            print("PASS: rejected " + label)
        # New profile: use separate approved S1 catalog and resources, preserving
        # the historical fixture and its expectations above.
        source = Path(__file__).resolve().parents[1]
        new_root = root / 's1'
        for directory in ['research/brown-bunny','research/garden-guard','research/shared-assets/fonts']:
            shutil.copytree(source/directory,new_root/directory)
        for path in ['tools/policy_garden_guard.json','tools/asset_policy.json','tools/check_godot_assets.gd','design/garden-guard/asset_plan.json','design/garden-guard/content_plan.json']:
            dest = new_root/path; dest.parent.mkdir(parents=True,exist_ok=True); shutil.copyfile(source/path,dest)
        install_s1_runtime(source,new_root)
        good = GardenChecker(new_root,'S1').run(True,args.godot)
        assert good['ok'], json.dumps(good,ensure_ascii=False,indent=2)
        assert good['stages']['godot']['animations']==21 and good['stages']['godot']['frames']==61
        print('PASS: new S1 21-clip / 61-frame resources and runtime accepted')
        regression=Path(os.environ.get('GARDEN_GUARD_REPORT_DIR') or source/'tmp/checks').resolve();regression.mkdir(parents=True,exist_ok=True)
        for script,headless,report in [('model_test.gd',True,'s1_model_regression.json'),('app_test.gd',False,'s1_app_regression.json')]:
            if args.headless_only and not headless:
                print('SKIP: frozen S1 native app test (--headless-only)')
                continue
            engine_env=dict(os.environ)
            environment=Path(tempfile.mkdtemp(prefix='s1-runtime-',dir=root))
            for variable in ['APPDATA','LOCALAPPDATA','TEMP','TMP']:
                directory=environment/variable.lower();directory.mkdir();engine_env[variable]=str(directory)
            command=[args.godot,'--path',str(new_root/'game'),'--script','res://tests/'+script,'--quit-after','1000']
            if headless:command.append('--headless')
            command+=['--']+([str(regression/report)] if headless else ['--preview','--report',str(regression/report)])
            command.append('--test-user')
            proc=subprocess.run(command,capture_output=True,text=True,encoding='utf8',errors='replace',env=engine_env,timeout=90)
            result=json.loads((regression/report).read_text('utf8'))
            assert proc.returncode==0 and not result['failures'],(script,proc.stdout,proc.stderr,result)
            print('PASS: frozen S1 '+script+' '+str(result['assertions'])+' assertions')
        p = new_root/'game/assets/animations/garden_guard/bunny.tres'
        original=p.read_text('utf8')
        cases={
            'S1 wrong idle/sleep mapping':original.replace('atlas = ExtResource("t0")','atlas = ExtResource("t1")',1),
            'S1 wrong slice':original.replace('128, 64)','128, 128)',1),
            'S1 wrong FPS':original.replace('"speed": 4.0','"speed": 99.0',1),
            'S1 wrong loop':original.replace('"loop": true','"loop": false',1),
        }
        for label,broken in cases.items():
            assert broken!=original
            p.write_text(broken,'utf8')
            result=GardenChecker(new_root,'S1').run(True,args.godot)
            assert not result['ok'] and any(e['code']=='godot_resource' for e in result['errors']), (label,result)
            print('PASS: rejected '+label)
        full_root=root/'s2'
        for directory in ['research/brown-bunny','research/garden-guard','research/shared-assets/fonts']:
            shutil.copytree(source/directory,full_root/directory)
        for path in ['tools/policy_garden_guard_full.json','tools/asset_policy.json','tools/check_godot_assets.gd','design/garden-guard/asset_plan.json','design/garden-guard/content_plan.json']:
            dest=full_root/path;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(source/path,dest)
        install_s2_runtime(source,full_root)
        good=GardenChecker(full_root,'S2').run(True,args.godot)
        assert good['ok'],json.dumps(good,ensure_ascii=False,indent=2)
        assert good['stages']['godot']['animations']==29 and good['stages']['godot']['frames']==75
        print('PASS: full S2 29-clip / 75-frame resources and runtime accepted')
        p=full_root/'game/assets/animations/garden_guard/fog.tres';original=p.read_text('utf8')
        for label,broken in {
            'S2 wrong aura source':original.replace('atlas = ExtResource("t3")','atlas = ExtResource("t0")',1),
            'S2 wrong cell':original.replace('128, 128)','128, 64)',1),
            'S2 wrong FPS':original.replace('"speed": 4.0','"speed": 90.0',1),
            'S2 wrong loop':original.replace('"loop": true','"loop": false',1),
        }.items():
            assert broken!=original;p.write_text(broken,'utf8');result=GardenChecker(full_root,'S2').run(True,args.godot)
            assert not result['ok'] and any(e['code']=='godot_resource' for e in result['errors']),(label,result)
            print('PASS: rejected '+label)
        return 0
    finally:
        temporary.cleanup()


if __name__ == "__main__":
    sys.exit(main())
