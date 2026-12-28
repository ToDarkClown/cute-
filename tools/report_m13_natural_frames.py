"""Archive native normal-grain raster evidence without promoting context to an action."""
from __future__ import annotations
import argparse
from hashlib import sha256
import json
from pathlib import Path
import shutil
import struct


def hx(path: Path) -> str:
    return sha256(path.read_bytes()).hexdigest()


def read(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def archive(runs: list[Path], out: Path) -> dict:
    entries = []
    for run in runs:
        raw = read(run / "m13_play.json")
        start = read(run / "start.json")
        assert start["mode"] == "C" and start["scope"] == "synthetic-isolation"
        assert len(start["projection_sha256"]) == 64
        assert start["candidate_sha256"] == hx(run / "candidate.json")
        assert start["effective_sha256"] == hx(run / "effective.json")
        assert raw["complete"] and not raw["failures"], f"incomplete: {run}"
        ready = raw["ready"]
        assert ready["mode"] == "m13-isolated" and ready["profile"] == "C" and ready["id"] == start["level"]
        actions = ready["m13_natural_actions"]
        assert all(p["actual_cost"] == 4 for p in actions["purchases"])
        shots = actions["screenshots"]
        assert len(shots) == actions["raster_count"]
        leaf = run.name
        assert run.is_dir() and leaf.startswith("m13-live-")
        dest = out / leaf
        dest.mkdir(parents=True, exist_ok=True)
        log = (run / "m13_play.engine.log").read_text(encoding="utf-8", errors="replace")
        assert "SCRIPT ERROR" not in log and "ERROR:" not in log and "ObjectDB instances leaked" not in log
        names = {"m13_play.json", "start.json", "m13_play.engine.log", actions["end_screenshot"]}
        for pose, shot in shots.items():
            assert shot["clip"] in {"hurt", "death", "recover", "m12_bump"} and shot["frame"] >= 0
            assert pose == f"{shot['route']}:{shot['stage']}/{shot['event']}"
            assert any(p["uid"] == shot["unit_id"] and p["route"] == shot["route"] and p["tier"] == shot["stage"] for p in actions["purchases"])
            assert shot["model_event_at"][0] + 1 == shot["wave"]
            assert 0 <= shot["tick"] - shot["model_event_at"][1] <= 14
            names.add(shot["file"])
        files = {}
        for name in sorted(names):
            assert name and Path(name).name == name
            src, dst = run / name, dest / name
            h = hx(src)
            if src.suffix == ".png":
                b = src.read_bytes()
                assert b[:8].hex() == "89504e470d0a1a0a" and min(struct.unpack(">II", b[16:24])) > 100
            if dst.exists():
                assert hx(dst) == h, f"historical receipt differs: {dst}"
            else:
                shutil.copyfile(src, dst)
            assert hx(dst) == h
            files[name] = h
        entries.append({"source": run.as_posix(), "archive": dest.name,
                        "projection_sha": start["projection_sha256"], "level": ready["id"],
                        "effective_id": ready["effective_id"], "target": actions["route"],
                        "purchases": actions["purchases"], "witnesses": shots,
                        "final_wave": actions["final_wave"], "phase": actions["final_phase"],
                        "warehouse": actions["warehouse"], "elapsed_ms": actions["elapsed_ms"],
                        "observed_evolved_sprites": actions["known_evolved_sprites"],
                        "unobserved": actions["unobserved"], "context_only": actions["end_screenshot"],
                        "sha256_files": files})
    assert len({e["source"] for e in entries}) == len(entries)
    return {"schema": "m13.natural-native-evidence/1",
            "scope": "C normal-grain native gameplay under a directed policy, no human QA. End frames are context only.",
            "count_runs": len(entries), "true_raster_witnesses": sum(len(e["witnesses"]) for e in entries), "runs": entries}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("runs", nargs="+", type=Path)
    parser.add_argument("--out", required=True, type=Path)
    args = parser.parse_args()
    data = archive(args.runs, args.out)
    dest = args.out / "m13-natural-native.json"
    baked = json.dumps(data, ensure_ascii=False, indent=2) + chr(10)
    if dest.exists() and dest.read_text(encoding="utf-8") != baked:
        raise RuntimeError("Existing evidence differs, use a new output directory")
    dest.write_text(baked, encoding="utf-8")
    print(json.dumps({k: v for k, v in data.items() if k != "runs"}, ensure_ascii=False))


if __name__ == "__main__":
    main()
