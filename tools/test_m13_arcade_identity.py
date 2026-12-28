"""M13 sealed arcade contracts; no engine instance, RNG draw, wallet or save access."""
import json
import pathlib
import re
import subprocess
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
BASE = "d66c09c24f820e7a571c7701d8dd183df8d02c31"
S = "game/scripts/garden_guard/"
C = S + "s5_card_collection.gd"

def file(path):
    return (ROOT / path).read_text(encoding="utf-8-sig")

def old_file(path):
    return subprocess.check_output(["git", "show", f"{BASE}:{path}"], cwd=ROOT).decode("utf-8-sig").replace("\r\n","\n")

def funcs(text):
    blocks = re.findall(r"(?ms)^(?:static )?func (\w+)\([^\n]*:\s*\n(.*?)(?=^[^\t \n#]|\Z)", text)
    return {name: tuple(line.strip() for line in body.splitlines() if line.strip() and not line.lstrip().startswith("#")) for name, body in blocks}

class ArcadeIdentity(unittest.TestCase):
    def test_persisted_config_and_originals(self):
        paths = ["game/data/economy_v3.json", "game/data/fruit_v4.json",
                 "game/assets/garden_guard_s5/card_pack/", "game/assets/garden_guard_s7_lobby/",
                 "game/assets/garden_guard_s5_arcade/","game/tests/m12_corgi/f1_album.png",
                 "game/tests/m12_corgi/f1_idle_source.png"]
        changed = subprocess.check_output(["git","diff","--name-only",BASE,"--",*paths],cwd=ROOT,text=True)
        self.assertEqual(changed.strip(),"",changed)

    def test_runtime_credit_rules_are_unchanged(self):
        names = ["catalog","dex_pages","page_complete","valid","valid_pending","pending_record","pending_total",
                 "restore_pending","roll_pack_detail","roll_pack","pity_after","card_payout","collect"]
        for path, methods in [(C,names),(S+"s5_slot_rules.gd",None)]:
            old=funcs(old_file(path)); new=funcs(file(path))
            for name in methods or old.keys():
                self.assertIn(name,old); self.assertEqual(old[name],new[name],(path,name))

    def test_actual_branch_and_art_sources(self):
        cfg=json.loads(file("game/data/economy_v3.json")); fruit=json.loads(file("game/data/fruit_v4.json"))
        self.assertEqual(cfg["cabinets"]["reels"]["actors"],["bigmouth","shell_thrower","mushroom"])
        self.assertNotIn("bigmouth",fruit["actors"])
        self.assertEqual(len(fruit["actors"]),len(fruit["labels"]))
        lib=file("game/tests/m12_corgi_library.gd")
        self.assertIn("Identity13.active()",lib); self.assertIn("if id==\"bigmouth\"",lib)
        self.assertIn("shown_name(entry, art)",file(C))
        self.assertIn("Collection.shown_name(cell.entry, _current_art())",file(S+"s5_card_dex_book.gd"))
        self.assertIn("Rules.fruit_label(index, app.art)",file(S+"s5_slot_view.gd"))
        self.assertIn("rules.fruit_label(int(cell.actor), app.art)",file(S+"s5_menus.gd"))
        self.assertIn("rules.fruit_label(int(tile[0]), app.art)",file(S+"s5_menus.gd"))
        core=file("game/scripts/card_pack/card_view.gd")
        self.assertIn("card_back.png",core)
        self.assertIn("_title.text = data.display_name",core)
        self.assertIn("_art.texture = data.album_print if data.album_print != null else data.front_texture",core)

if __name__ == "__main__":
    unittest.main()
