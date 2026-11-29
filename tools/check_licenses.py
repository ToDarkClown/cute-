"""Check third-party license registration and release staging.

Examples:
    python -X utf8 tools/check_licenses.py
    python -X utf8 tools/check_licenses.py --allow-blocked --report tmp/checks/license_check.json
    python -X utf8 tools/check_licenses.py --staged builds/garden_guard_s5
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from license_registry import (  # noqa: E402
    LicenseError,
    check_staged,
    load_manifest,
    validate_manifest,
)


def print_report(report: dict) -> None:
    if report.get("ok"):
        print("OK  third-party licenses")
    else:
        print("FAIL  third-party licenses")
    print(f"  components: {report.get('components', 0)}")
    print(f"  cleared:    {report.get('cleared', 0)}")
    print(f"  blockers:   {report.get('blockers', 0)}")
    print(f"  review:     {report.get('review_items', 0)}")
    for warning in report.get("warnings", []):
        print(f"  WARN  {warning}")
    for error in report.get("errors", []):
        print(f"  ERROR {error}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--staged", type=Path, help="verify an already staged release folder")
    parser.add_argument(
        "--allow-blocked",
        action="store_true",
        help="report blockers without failing; only for internal test builds",
    )
    parser.add_argument("--report", type=Path, help="write the JSON report to this path")
    args = parser.parse_args()

    try:
        if args.staged:
            report = check_staged(args.staged, commercial=not args.allow_blocked)
        else:
            manifest = load_manifest()
            report = validate_manifest(manifest)
            blockers = manifest.get("blockers", [])
            report["blockers"] = len(blockers)
            if blockers and not args.allow_blocked:
                report["ok"] = False
                report.setdefault("errors", []).extend(
                    f"blocked: {item['id']} — {item['required_action']}" for item in blockers
                )
            if blockers:
                for item in blockers:
                    print(f"BLOCKED [{item.get('risk', '?')}] {item['name']}")
                    print(f"  {item['reason']}")
                    print(f"  action: {item['required_action']}")
    except (LicenseError, KeyError) as exc:
        report = {"ok": False, "errors": [str(exc)]}

    print_report(report)
    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", "utf8")
    return 0 if report.get("ok") else 1


if __name__ == "__main__":
    raise SystemExit(main())
