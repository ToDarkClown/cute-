"""Current workbench navigation, signed catalog and isolation without real saves."""
import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import Mock, patch
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import workbench_formal as formal

ROOT=Path(__file__).resolve().parents[2]
class WorkbenchFormal(unittest.TestCase):
    def test_signed_all_300(self):
        levels,paths=formal.catalog(ROOT/"game")
        from m16r_player_delta import active
        revision=active(ROOT)
        self.assertEqual((len(levels),sum(len(x["waves"]) for x in levels.values()),
                          sum(x["direct_before_choices"] for x in levels.values())),(300,2651 if revision else 2652,52413 if revision else 52442))
        if revision:
            self.assertEqual([len(w["spawns"]) for w in levels["G003"]["waves"]],[5,5,5,7])
            self.assertEqual([len(w["spawns"]) for w in levels["G002"]["waves"]],[5,7])
            from check_m16r_frozen import check
            self.assertEqual(check()["errors"],[])
        self.assertEqual(set(levels),set(paths))
        self.assertEqual(levels["G143"]["name"],"芦苇摆尾")
        self.assertEqual(levels["G143"]["goal"],"sluice")
        self.assertTrue(levels["G143"]["recipe"]["wetland_cells"])
        self.assertEqual(len(levels["G291"]["waves"]),10)
        self.assertTrue(all(p.name.endswith(".map.bin") for p in paths.values()))

    def test_options_fail_closed(self):
        self.assertEqual(formal.preview_options({"level":"G134"})["action"],"formal_preview")
        for change in ({"wave":2},{"phase":"reward"},{"lineup":[1]},{"editor":True},
                       {"level":"L01"},{"level":"G301"},{"unlock":"fresh"},{"starting_coins":-1},
                       {"fruit_special_multiplier":99},{"mode":"invalid"}):
            with self.subTest(change=change), self.assertRaises(ValueError):
                formal.preview_options({"level":"G143",**change})

    def test_four_fresh_siblings(self):
        with tempfile.TemporaryDirectory() as d, patch.dict(os.environ,{"GG_M14_PROFILE_ROOT":"forbidden","GG_M15_DEV_LEVEL":"G300","M15_TEST":"1"}):
            root=Path(d).resolve()
            (root/"one").mkdir();(root/"two").mkdir()
            a=formal.environment(root/"one")
            b=formal.environment(root/"two")
            for item in (a,b):
                self.assertEqual(len({item[k] for k in ("APPDATA","LOCALAPPDATA","TEMP","TMP")}),4)
                self.assertEqual(len({Path(item[k]).parent for k in ("APPDATA","LOCALAPPDATA","TEMP","TMP")}),1)
                for key in ("GG_M14_PROFILE_ROOT","GG_M15_DEV_LEVEL","M15_TEST"):self.assertNotIn(key,item)
            self.assertNotEqual(a["APPDATA"],b["APPDATA"])

    @unittest.skipUnless(os.name=="nt","Windows workbench")
    def test_default_and_legacy_dispatch(self):
        import game_workbench as bench
        app=Mock()
        for options, expected in [
            ({"action":"preview","level":"G143"},"formal_preview"),
            ({"action":"preview","level":"G143","revision":"legacy"},"preview"),
            ({"action":"formal_preview","level":"G291"},"formal_preview"),
        ]:
            app.reset_mock()
            bench.Workbench.launch_runtime(app,"test",options)
            self.assertEqual(app.start.call_args.kwargs["runtime"]["action"],expected)
        app.reset_mock()
        app.levels={"G143":{}}
        bench.Workbench.launch_preview(app,"主战场","G143","1280×720",True)
        self.assertEqual(app.launch_runtime.call_args.args[1]["revision"],"signed-player")

if __name__=="__main__":unittest.main()
