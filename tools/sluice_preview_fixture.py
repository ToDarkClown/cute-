"""Stage the original, manifest-pinned S7 water preview assets for two archival tests only."""
import hashlib
import json
from pathlib import Path

NAMES = frozenset(f"water-{n}{suffix}.png" for n in range(1, 6) for suffix in ("", "-snow"))

def stage(source: Path, fresh_temp: Path) -> Path:
    styles = json.loads((source / "manifest.json").read_text(encoding="utf-8"))["styles"]
    samples = {}
    for entry in styles:
        for name, digest in entry["native_material_files"].items():
            if name not in NAMES or name in samples:
                raise ValueError(f"Unexpected or duplicate water fixture {name!r}")
            data = (source / name).read_bytes()
            if hashlib.sha256(data).hexdigest() != digest:
                raise ValueError(f"Water fixture SHA-256 mismatch: {name}")
            samples[name] = data
    if set(samples) != NAMES:
        raise ValueError("Incomplete water fixture set")
    out = fresh_temp / "s7-sluice-flow-fixture"
    out.mkdir(exist_ok=False)
    for name, data in samples.items():
        (out / name).write_bytes(data)
    return out
