"""Repackage only tested G175 with a clearer W2 label. No formal write or Godot."""
import argparse
import copy
import json
from collections import Counter
from pathlib import Path
from argparse import Namespace

from audit_s7_campaign_ease import WORLD, HARNESS, dig
from calibrate_s7_campaign_ease import canonical, directory, exclusive, shadow, tag
from catalog_s7_curve_legality import errors
from probe_s7_campaign_cadence import WEIGHT

LABEL = "phase6-g175-official-candidate"
ID = "G175"
WORLD_SHA = "a82e61d9eca1699af408d762b427bc0ae7b8beeeb3b8e4e7d66cadaecbc2937a"
OLD_SHA = "82440cfc00a3d1bcd4a2ff8f31fa44ae0359b1d721b2d06b936917eb0034b0a3"
PASS_SHA = "348169b4ce082b8c21fb5a60539b50913f60a0bc4a8b54c2ca11cf613d85cb7e"
NEW_SHA = "cfeaf61898569ace8c32efda31f49b472cc000ee663116097eb4770d151c1907"
TITLE = "\u5357\u5cb8\u62a4\u9001\u6295\u624b"
PROTECTED = {"shell_thrower", "burrow_mole", "frost_moth", "chestnut_slinger", "herb_snail", "sprout_slime"}
ROLE_CHANGES = (
    (3, 25, 1, "armadillo", 0, 1),
    (3, 38, 1, "armadillo", 22, 1),
    (3, 112, 0, "shell_slime", 16, 0),
    (3, 149, 0, "armadillo", 45, 0),
    (4, 56, 1, "wind_hare", 109, 0),
    (4, 103, 1, "roller", 107, 1),
    (4, 116, 0, "shell_slime", 70, 1),
    (4, 148, 0, "armadillo", 130, 0),
)

def row_key(row):
    return json.dumps(row, ensure_ascii=True, sort_keys=True, separators=(",", ":"))

def scoped(label, id, b, a, changes):
    if label != LABEL or id != ID or b.get("id") != id or a.get("id") != id:
        return False
    original_path = next((WORLD.parents[0] / "s7_3").glob("region-*/g175.json"))
    old_raw = original_path.read_bytes()
    if dig(old_raw) != OLD_SHA or json.loads(old_raw) != b or dig(canonical(a)) != NEW_SHA:
        return False
    if dig(WORLD.read_bytes()) != WORLD_SHA or errors(a):
        return False
    test = tag("phase6-wide-mid")
    src = (test / "maps/G175.json").read_bytes()
    if dig(src) != PASS_SHA:
        return False
    tested = json.loads(src)
    name_old = tested["waves"][1]["name"]
    tested["waves"][1]["name"] = TITLE
    if a != tested or a["content_revision"] != b["content_revision"] + 1:
        return False
    if {k for k in a.keys() | b.keys() if a.get(k) != b.get(k)} != {"content_revision", "waves", "threat_budget"}:
        return False

    label_change = {"kind": "wave_label", "wave": 2, "old": {"name": name_old}, "new": {"name": TITLE}}
    original_changes = next(x["changes"] for x in json.loads((test / "batch.json").read_bytes())["stages"] if x["id"] == id)
    if changes != original_changes + [label_change]:
        return False
    moves = [q for q in changes if q.get("kind") == "cohort_transfer"]
    actual = tuple((q["from_wave"], q["old"]["at_tick"], q["old"]["lane"], q["old"]["enemy"],
                    q["new"]["at_tick"], q["new"]["lane"]) for q in moves)
    if actual != ROLE_CHANGES:
        return False
    for q in moves:
        if q["wave"] != 2 or set(q["old"]) != {"enemy", "lane", "at_tick"} or set(q["new"]) != set(q["old"]):
            return False
        if q["old"]["enemy"] != q["new"]["enemy"] or q["old"]["enemy"] in PROTECTED:
            return False
    retimes = [q for q in changes if q.get("kind") == "authored_early_encounter"]
    if retimes != [{"kind": "authored_early_encounter", "wave": 2,
                    "old": {"enemy": "shell_thrower", "lane": 1, "at_tick": 114, "throw_damage": 10},
                    "new": {"enemy": "shell_thrower", "lane": 1, "at_tick": 45, "throw_damage": 10}}]:
        return False
    expected = [Counter(map(row_key, w["spawns"])) for w in b["waves"]]
    for q in moves + retimes:
        expected[q.get("from_wave", q["wave"]) - 1][row_key(q["old"])] -= 1
        expected[q["wave"] - 1][row_key(q["new"])] += 1
    if any(n < 0 for w in expected for n in w.values()):
        return False
    transfer_delta = [0.0] * len(b["waves"])
    for q in moves:
        weight = WEIGHT[q["old"]["enemy"]]
        transfer_delta[q["from_wave"] - 1] -= weight
        transfer_delta[q["wave"] - 1] += weight
    if a["threat_budget"] != [round(x + d, 3) for x, d in zip(b["threat_budget"], transfer_delta, strict=True)]:
        return False
    for i, (old, new) in enumerate(zip(b["waves"], a["waves"], strict=True)):
        if Counter(map(row_key, new["spawns"])) != +expected[i]:
            return False
        old_meta = {k: v for k, v in old.items() if k != "spawns"}
        new_meta = {k: v for k, v in new.items() if k != "spawns"}
        if i == 1:
            old_meta["name"] = TITLE
        if "resolved_threat" in old_meta:
            old_meta["resolved_threat"] = round(old_meta["resolved_threat"] + transfer_delta[i], 3)
        if old_meta != new_meta or old["spawns"][-1]["at_tick"] != new["spawns"][-1]["at_tick"]:
            return False
    return a["waves"][0] == b["waves"][0] and [len(w["spawns"]) for w in a["waves"]] == [6, 16, 5, 8]

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--shadow", action="store_true")
    args = parser.parse_args()
    _, b, raw = directory()[ID]
    assert dig(raw) == OLD_SHA
    test = tag("phase6-wide-mid")
    test_map = (test / "maps/G175.json").read_bytes()
    assert dig(test_map) == PASS_SHA
    a = json.loads(test_map)
    old_title = a["waves"][1]["name"]
    a["waves"][1]["name"] = TITLE
    d = next(x for x in json.loads((test / "batch.json").read_bytes())["stages"] if x["id"] == ID)
    changes = copy.deepcopy(d["changes"])
    changes.append({"kind": "wave_label", "wave": 2, "old": {"name": old_title}, "new": {"name": TITLE}})
    assert scoped(LABEL, ID, b, a, changes)
    out = tag(LABEL)
    exclusive(out / "maps/G175.json", canonical(a))
    d.update(target=7.0, after_sha=NEW_SHA, changes=changes, prior_tested_sha=PASS_SHA,
             disposition="single scoped candidate, not promoted; fresh native result and four arms required")
    exclusive(out / "batch.json", canonical(dict(scope="G175 only, precisely tested data plus W2 label",
        world=WORLD_SHA, harness=HARNESS, stages=[d], rerun="exact native scope + C0/C1/A0/A1; optional C2/C3/D confirmation")))
    print(LABEL, OLD_SHA, NEW_SHA, WORLD_SHA, flush=True)
    if args.shadow:
        shadow(Namespace(output=LABEL))

if __name__ == "__main__":
    main()
