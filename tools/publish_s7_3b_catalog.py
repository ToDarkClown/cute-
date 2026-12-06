"""Install the reviewed catalog after the recorded S7-3B acceptance gates pass."""
from pathlib import Path

from build_s7_3b_catalog import WORLD, copy_file
from campaign_s7 import content_path
from report_s7_3b_campaign import collect, digest
from run_s7_3b_campaign import CANDIDATE, EVIDENCE, BOSSES, ROSTERS
from run_s7_3a_campaign import revision
from run_s5_runtime import ROOT
from calibrate_s7_3a_campaign import read


def require(condition, reason):
    if not condition:
        raise SystemExit(reason)


def checked(relative):
    path = EVIDENCE / relative
    require(path.is_file(), f"Missing acceptance report: {relative}")
    report = read(path)
    require(report.get("assertions", 0) > 0 and report.get("failures") == [], f"Acceptance failed: {relative}")
    return report


def entries(world):
    return [row for region in world["regions"] for chapter in region["chapters"] for row in chapter["levels"]]


def install():
    gate = collect()
    require(len(gate["levels"]) == 300 and all(row["victory"] for row in gate["levels"]),
            "The candidate needs 300 C-profile wins for the final stage hashes.")
    require({row["victory"]["engine_inputs_sha256"] for row in gate["levels"]} == {revision()},
            "The formal battle attempts must use the current battle dependencies.")
    for side in ("before", "after"):
        received = {(row["level"], row["profile"], row["policy"]) for row in gate["bosses"][side]}
        expected = {(f"G{stage:03}", profile, roster) for stage in BOSSES for profile in ("A", "C", "D", "F") for roster in ROSTERS}
        require(expected <= received, f"Incomplete boss comparison: {side}")
    require(len(gate["fixed"]["after"]) == 51, "Incomplete fixed-opening sample.")
    require(len(gate["crops"]["after"]) == 4, "Incomplete G099 crop comparison.")
    checked("headless/s7_3b_battle_test.json")
    native = checked("native/s7_3b_battle_test.json")
    require(len(native.get("screenshots", [])) >= 15, "Native battle evidence is incomplete.")
    checked("native-large/s7_3b_battle_test.json")
    checked("native/s7_3a_escort_entry_test.json")
    checked("regression/s7_2_ui_test.json")
    checked("regression/s7_1c_g009_test.json")
    checked("regression/s7_3_formation_test.json")
    checked("regression/s7_campaign_core_test.json")
    formal = checked("formal/s7_3a_independent_qa.json")
    require(formal["world_sha256"].lower() == gate["candidate_world_sha256"], "Wallet and editor evidence uses another world.")
    asset_report = EVIDENCE / "regression/asset_check.json"
    require(asset_report.is_file() and read(asset_report).get("ok"), "The full resource check has not passed.")
    for label in ("after-g035", "after-g050", "after-g099", "after-g100", "after-g150", "after-g200",
                  "after-g250", "after-g300", "before-g100"):
        file = EVIDENCE / "workbench" / (label + ".json")
        require(file.is_file() and read(file).get("ready"), f"Workbench preview did not complete: {label}")

    game = ROOT / "game"
    target = game / WORLD
    current = entries(read(target))
    proposed = entries(read(CANDIDATE / WORLD))
    require([row["id"] for row in current] == [row["id"] for row in proposed[:len(current)]],
            "Formal stage identity or ordering changed.")
    require(len(proposed) == 300 and [row["id"] for row in proposed] == [f"G{i:03}" for i in range(1, 301)],
            "The reviewed world does not contain G001 through G300.")
    for old, new in zip(current, proposed):
        require(any((former["revision"], former["path"]) == (old["revision"], old["path"])
                    for former in [new, *new.get("history", [])]), f"{old['id']} lost its prior formal revision.")
    for entry in proposed:
        for item in [entry, *entry.get("history", [])]:
            resource = item["path"]
            destination = content_path(resource, game)
            path = Path(resource.removeprefix("res://"))
            source = CANDIDATE / path
            if source.is_file():
                copy_file(source, destination)
                require(digest(source) == digest(destination), f"Copy mismatch: {path}")
            else:
                require(destination.is_file(), f"Historical resource missing: {path}")
    replacement = target.with_suffix(".s7-3b")
    replacement.write_bytes((CANDIDATE / WORLD).read_bytes())
    replacement.replace(target)
    print(f"Formal S7-3B world contains {len(proposed)} stages. SHA-256 {digest(target)}")


if __name__ == "__main__":
    install()
