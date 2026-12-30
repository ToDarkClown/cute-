"""Version/entry policy, including fail-closed legacy cases; never start Godot or open a save."""
import json, os, sys, subprocess, tempfile, unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import m20_source_gate as gate
from m20_legacy_entry import require_legacy

class FormalSource(unittest.TestCase):
    def test_real_config_not_runtime_qualification(self):
        pre=gate.preflight()
        self.assertEqual(pre["main"],gate.SCENE)
        self.assertIs(pre["configured_only"],True)
        with self.assertRaises(ValueError):gate.verify_live(pre)
    def test_old_default_unchanged_title_namespace_rejected(self):
        with tempfile.TemporaryDirectory() as t:
            d=Path(t);s=(gate.GAME/"project.godot").read_text("utf-8-sig")
            (d/"project.godot").write_text(s.replace(gate.SCENE,"res://scenes/garden_guard/app.tscn"),"utf8")
            with self.assertRaisesRegex(ValueError,"incorrect project default"):gate.preflight(d)
    def test_registered_but_unbound_player_script_is_rejected(self):
        with tempfile.TemporaryDirectory() as t:
            d=Path(t);(d/"project.godot").write_bytes((gate.GAME/"project.godot").read_bytes())
            scene=d/gate.SCENE[6:];scene.parent.mkdir(parents=True)
            scene.write_text((gate.GAME/gate.SCENE[6:]).read_text("utf-8-sig").replace('script = ExtResource("1")','script = ExtResource("2")'),encoding="utf8")
            with self.assertRaisesRegex(ValueError,"root is not bound"):gate.preflight(d)
    def test_legacy_wrapper_not_formal_or_inherited_projection(self):
        self.assertNotIn("m20_legacy_scene",(gate.GAME/gate.SCENE[6:]).read_text("utf-8-sig"))
        self.assertNotIn("m20_legacy_scene",(gate.GAME/"scripts/garden_guard/app.gd").read_text("utf-8-sig"))
        self.assertIn("res://tests/m20_legacy_scene.gd",(gate.GAME/"scenes/garden_guard/app.tscn").read_text("utf-8-sig"))
    def test_legacy_cli_requires_specific_intent(self):
        for a in [[],["G134"],["G143","--profile","C"],["--preview"],["--check-nothing"]]:
            with self.subTest(a=a),self.assertRaises(SystemExit):require_legacy("old",["old"]+a)
        a=["old","--legacy-test","G143"]
        require_legacy("old",a);self.assertEqual(a,["old","G143"])
        for a in [["Q18-A","--v4","--build","--qualify"],["--check=pressure24"]]:require_legacy("historic automated check",["old"]+a)
    def test_only_approved_clickable_play_shortcuts(self):
        expect={"play_fresh.cmd","play_level.cmd","play_m16r_corgi.cmd","play_m19_honors.cmd","play_m19_collection.cmd"}
        self.assertEqual({p.name for p in (gate.ROOT/"tools").glob("play*.cmd")},expect)
        self.assertTrue((gate.ROOT/"play.cmd").is_file())
        inventory=json.loads((gate.ROOT/"design/garden-guard/m20/entry-deleted.json").read_bytes())
        self.assertTrue(all(not (gate.ROOT/r["path"]).exists() and len(r["sha256"])==64 and len(r["git_blob"])==40 for r in inventory["files"]))
    def test_legacy_processes_exit_before_any_window(self):
        for name in ("play_m14","play_m45","play_m67","play_rework"):
            r=subprocess.run([sys.executable,"-B","-X","utf8",str(gate.ROOT/"tools"/(name+".py")),"G001"],capture_output=True,text=True,encoding="utf8",timeout=15)
            self.assertNotEqual(r.returncode,0)
            self.assertIn("Retired player entry",r.stderr)
    def test_controlled_scene_cannot_sign_natural(self):
        for s in ["controlled-level","controlled-workbench"]:
            with self.assertRaises(ValueError):gate.verify_live({"schema":"gg.formal-source/1","scope":s,"ok":True,"issues":[]})
if __name__=="__main__":unittest.main()
