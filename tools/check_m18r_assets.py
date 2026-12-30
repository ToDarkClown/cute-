"""Verify the M18 repair's exact asset set and historical source hashes."""
from pathlib import Path
import hashlib
import json
import struct
import subprocess

ROOT = Path(__file__).resolve().parents[1]
POLICY = ROOT / "tools/policy_garden_guard_m18r_qa_repair.json"

def sha(data):
    return hashlib.sha256(data).hexdigest()

def data(path):
    p = ROOT / path
    if not p.resolve().is_relative_to(ROOT) or not p.is_file():
        raise ValueError("Invalid asset or manifest: " + path)
    return p.read_bytes()

def png_size(raw):
    if raw[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("Not a PNG")
    return tuple(struct.unpack(">2I", raw[16:24]))

def main():
    p = json.loads(POLICY.read_bytes())
    historic = data(p["original_policy"])
    manifest = data(p["art_manifest"])
    assert sha(historic) == p["original_policy_sha256"]
    assert sha(manifest) == p["art_manifest_sha256"]
    base, revision = json.loads(historic), json.loads(manifest)
    assert p["baseline_commit"] == revision["baseline_commit"]
    assert p["revised_pngs"] == revision["art_files"]
    changed = {x["path"]: x for x in p["revised_pngs"]}
    assert len(changed) == 16
    prior = {r["file"]: r for r in base["files"]}
    current = {r["file"]: r for r in p["files"]}
    assert len(prior) == len(current) == 24 and prior.keys() == current.keys()
    assert set(changed) & set(current) == {
        "game/assets/garden_guard_m18_shop/icons/m18_wing_bags.png",
        "game/assets/garden_guard_m18_shop/icons/m18_over_power.png",
    }
    for path, row in changed.items():
        assert path.startswith("game/assets/garden_guard_m18_shop/")
        original = subprocess.check_output(["git", "show", p["baseline_commit"] + ":" + path], cwd=ROOT)
        raw = data(path)
        assert sha(original) == row["original_sha256"] and sha(raw) == row["new_sha256"]
        assert png_size(original) == png_size(raw)
    for path, row in current.items():
        expected = dict(prior[path])
        if path in changed:
            assert expected["sha256"] == changed[path]["original_sha256"]
            expected["sha256"] = changed[path]["new_sha256"]
        assert row == expected
        raw = data(path)
        assert png_size(raw) == (256, 256) and sha(raw) == row["sha256"]
    for name, digest in revision["source_sha256"].items():
        folder = Path(p["art_manifest"]).parent
        assert sha(data((folder / name).as_posix())) == digest
    print(json.dumps({"ok": True, "revised_pngs": 16, "accessory_policy": 24,
                      "historical_hashes_unchanged": True, "overrides": 2}))

if __name__ == "__main__":
    main()

