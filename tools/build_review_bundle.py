"""Deterministically rebuild tools/m45_review_ui/review.js from modules/*.js."""
from pathlib import Path

ORDER = [
    "01_core.js",
    "02_mock_specials.js",
    "02b_special_adapter.js",
    "02c_design_catalogs.js",
    "02d_runtime_rules.js",
    "02e_v5_ledger.js",
    "03_special_modes.js",
    "04_renderer.js",
    "05_quality_diff.js",
    "05b_batch_synthesis.js",
    "05c_wall_and_audits.js",
    "05d_campaign_planner.js",
    "05e_m67_production.js",
    "06_workbench.js",
]

ROOT = Path(__file__).resolve().parents[1]
MDIR = ROOT / "tools/m45_review_ui/modules"
OUT = ROOT / "tools/m45_review_ui/review.js"


def build():
    parts = [
        "/* M4/M5 Upgraded Map Review Workbench & 300-Level Pacing Planner Bundle (generated from tools/m45_review_ui/modules/*.js) */",
        "'use strict';",
    ]
    for name in ORDER:
        txt = (MDIR / name).read_text(encoding="utf-8").replace("\r\n", "\n")
        lines = txt.split("\n")
        cleaned = []
        for i, ln in enumerate(lines):
            if i < 15 and ln.strip() == "'use strict';":
                continue
            cleaned.append(ln)
        parts.append(f"\n/* ===== MODULE: {name} ===== */\n" + "\n".join(cleaned))
    OUT.write_text("\n".join(parts), encoding="utf-8")
    print(f"Built {OUT.relative_to(ROOT)} ({OUT.stat().st_size} bytes)")


if __name__ == "__main__":
    build()
