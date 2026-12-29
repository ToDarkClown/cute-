"""Third-party license registry, staging and release checks.

The machine-readable source of truth is licenses/manifest.json. This module is
deliberately dependency-free so it can run in the project's bundled Python.
"""

from __future__ import annotations

import fnmatch
import hashlib
import json
import re
import shutil
from pathlib import Path
from typing import Iterable


ROOT = Path(__file__).resolve().parents[1]
MANIFEST_PATH = ROOT / "licenses" / "manifest.json"
NOTICES_PATH = ROOT / "THIRD-PARTY-NOTICES.txt"
REFERENCES_PATH = ROOT / "THIRD-PARTY-REFERENCES.md"
PRESET_PATH = ROOT / "game" / "export_presets.cfg"

REQUIRED_COMPONENT_FIELDS = (
    "id",
    "name",
    "category",
    "author",
    "copyright",
    "source",
    "version",
    "license",
    "license_file",
    "scope",
    "local_files",
    "obligations",
    "status",
)
VALID_CATEGORIES = {"A", "B", "C"}
VALID_STATUS = {"cleared", "review", "blocked"}

# Upstream identifiers that must never appear in runtime code without a
# matching registry entry. Keep this list broader than the current manifest so
# a future copy/paste is caught even if the author forgets to register it.
KNOWN_MARKERS = (
    "CadanoX",
    "Godot-Slot-Machine",
    "GandalfDG",
    "Pinhead",
    "BennyTheHeal",
    "Skill Tree Kit",
    "KuroCat",
    "LeanEntropy",
    "Civax",
    "mads-fs",
    "Shapita",
    "Haiyoooo",
    "sweet_shade",
    "the_slow_art_of_becoming",
    "dappled_afternoon.mp3",
    "margaret.mp3",
    "AquaBaby",
    "codevogel",
    "thebasdagger",
)

FORBIDDEN_RUNTIME_MARKERS = (
    "GNU General Public License",
    "GPL-3.0",
    "AGPL",
    "CC BY-NC",
    "CC-BY-NC",
)

SCAN_ROOTS = (
    ROOT / "game" / "scripts",
    ROOT / "game" / "data",
)
SCAN_SUFFIXES = {".gd", ".gdshader", ".json", ".cfg", ".tscn", ".tres"}


class LicenseError(RuntimeError):
    """Raised when the license registry cannot satisfy a release gate."""


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def load_manifest(path: Path = MANIFEST_PATH) -> dict:
    if not path.exists():
        raise LicenseError(f"missing manifest: {path}")
    data = json.loads(path.read_text("utf8"))
    if data.get("schema") != 1:
        raise LicenseError(f"unsupported manifest schema: {data.get('schema')!r}")
    return data


def _resolve(relative: str) -> Path:
    return (ROOT / relative).resolve()


def _path_exists(relative: str) -> bool:
    path = _resolve(relative)
    if any(char in relative for char in "*?["):
        return any(ROOT.glob(relative))
    return path.exists()


def _read_export_filter() -> list[str]:
    if not PRESET_PATH.exists():
        raise LicenseError(f"missing export preset: {PRESET_PATH}")
    for line in PRESET_PATH.read_text("utf8").splitlines():
        if line.startswith("include_filter="):
            value = line.split("=", 1)[1].strip()
            if value.startswith('"') and value.endswith('"'):
                value = value[1:-1]
            return [item.strip() for item in value.split(",") if item.strip()]
    raise LicenseError("export preset has no include_filter line")


def _iter_runtime_text() -> Iterable[tuple[Path, str]]:
    for root in SCAN_ROOTS:
        if not root.exists():
            continue
        for path in root.rglob("*"):
            if not path.is_file() or path.suffix.lower() not in SCAN_SUFFIXES:
                continue
            if ".godot" in path.parts:
                continue
            try:
                yield path, path.read_text("utf8", errors="ignore")
            except OSError:
                continue


def validate_manifest(manifest: dict | None = None) -> dict:
    """Validate structure, files and export wiring. Returns a report dict."""

    data = manifest or load_manifest()
    errors: list[str] = []
    warnings: list[str] = []

    components = data.get("components", [])
    blockers = data.get("blockers", [])
    reviews = data.get("review_items", [])

    if not isinstance(components, list) or not components:
        errors.append("manifest has no components")

    seen_ids: set[str] = set()
    license_files: set[str] = set()

    for component in components:
        cid = str(component.get("id", "<missing>"))
        for field in REQUIRED_COMPONENT_FIELDS:
            if field not in component or component[field] in (None, "", []):
                errors.append(f"{cid}: missing field {field}")
        if cid in seen_ids:
            errors.append(f"{cid}: duplicate component id")
        seen_ids.add(cid)

        category = component.get("category")
        if category not in VALID_CATEGORIES:
            errors.append(f"{cid}: category must be A/B/C, got {category!r}")
        status = component.get("status")
        if status not in VALID_STATUS:
            errors.append(f"{cid}: invalid status {status!r}")

        license_file = component.get("license_file")
        if license_file:
            if not _path_exists(license_file):
                errors.append(f"{cid}: license_file does not exist: {license_file}")
            else:
                license_files.add(license_file)
                archived = _resolve(license_file)
                pck_path = component.get("pck_path")
                if pck_path:
                    pck_file = ROOT / "game" / pck_path
                    if not pck_file.exists():
                        errors.append(f"{cid}: pck_path does not exist: game/{pck_path}")
                    elif sha256(archived) != sha256(pck_file):
                        warnings.append(
                            f"{cid}: archived license differs from in-PCK copy "
                            f"({license_file} vs game/{pck_path})"
                        )

        for local in component.get("local_files", []) or []:
            if not _path_exists(local):
                errors.append(f"{cid}: local file does not exist: {local}")

        for local in component.get("local_files_optional", []) or []:
            if not _path_exists(local):
                warnings.append(f"{cid}: optional local file absent (expected in a fresh clone): {local}")

        for local in component.get("optional_godot_imports", []):
            source = _resolve(local)
            sidecar = source.with_name(source.name + ".import")
            if not source.is_file():
                if sidecar.exists():
                    errors.append(f"{cid}: Godot import has no source: {local}")
                else:
                    warnings.append(f"{cid}: optional audio absent from this checkout: {local}")
            elif not sidecar.is_file():
                errors.append(f"{cid}: run Godot import for optional audio: {local}")
            else:
                resource_path = "res://" + source.relative_to(ROOT / "game").as_posix()
                if f'source_file="{resource_path}"' not in sidecar.read_text("utf8").splitlines():
                    errors.append(f"{cid}: Godot import points at a different source: {local}")

        if not component.get("source", "").startswith(("http://", "https://")):
            errors.append(f"{cid}: source must be an http(s) URL")

    # Export filter wiring: every in-PCK license must be covered by a pattern.
    try:
        patterns = _read_export_filter()
    except LicenseError as exc:
        errors.append(str(exc))
        patterns = []
    for component in components:
        pck_path = component.get("pck_path")
        if not pck_path:
            continue
        if not any(fnmatch.fnmatchcase(pck_path, pattern) for pattern in patterns):
            errors.append(
                f"{component['id']}: game/{pck_path} is not covered by export_presets include_filter"
            )

    # Blockers must point at real local files and carry an action.
    for blocker in blockers:
        bid = str(blocker.get("id", "<missing>"))
        if not blocker.get("required_action"):
            errors.append(f"blocker {bid}: missing required_action")
        if blocker.get("status") != "blocked":
            errors.append(f"blocker {bid}: status must be blocked")
        for local in blocker.get("local_files", []) or []:
            if not _path_exists(local):
                errors.append(f"blocker {bid}: local file does not exist: {local}")

    for item in reviews:
        rid = str(item.get("id", "<missing>"))
        if not item.get("required_action"):
            errors.append(f"review item {rid}: missing required_action")

    # Runtime marker checks: a known upstream name in code must be registered.
    registered_markers = {
        marker
        for component in components
        for marker in (component.get("code_markers") or [])
    }
    found_markers: dict[str, list[str]] = {}
    forbidden_hits: list[str] = []
    for path, text in _iter_runtime_text():
        relative = path.relative_to(ROOT).as_posix()
        for marker in KNOWN_MARKERS:
            if marker in text:
                found_markers.setdefault(marker, []).append(relative)
        for marker in FORBIDDEN_RUNTIME_MARKERS:
            if marker in text:
                forbidden_hits.append(f"{relative}: {marker}")

    for marker, files in found_markers.items():
        if marker not in registered_markers:
            errors.append(
                "unregistered third-party marker "
                f"{marker!r} in {', '.join(sorted(files)[:5])}"
            )
    for hit in forbidden_hits:
        errors.append(f"copyleft/non-commercial marker in runtime content: {hit}")

    for path in (NOTICES_PATH, REFERENCES_PATH):
        if not path.exists():
            errors.append(f"missing required document: {path.relative_to(ROOT)}")

    import opentracks_release
    errors.extend(opentracks_release.problems(data))
    supporting = data.get("supporting_files", []) or []
    for relative in supporting:
        if not _path_exists(relative):
            errors.append(f"supporting file does not exist: {relative}")

    if NOTICES_PATH.exists():
        notices = NOTICES_PATH.read_text("utf8")
        for component in components:
            name = component.get("name", "")
            # Check the distinctive first token, not the full marketing name.
            token = name.split("（")[0].split("—")[0].strip()
            if token and token not in notices:
                errors.append(f"THIRD-PARTY-NOTICES.txt does not mention {token!r}")

    return {
        "ok": not errors,
        "errors": errors,
        "warnings": warnings,
        "components": len(components),
        "cleared": sum(1 for c in components if c.get("status") == "cleared"),
        "blockers": len(blockers),
        "review_items": len(reviews),
        "license_files": sorted(license_files),
        "markers_found": {k: sorted(v) for k, v in sorted(found_markers.items())},
        "export_patterns": patterns,
    }


def _blocker_lines(blockers: list[dict]) -> list[str]:
    lines = []
    for blocker in blockers:
        lines.append(f"- [{blocker.get('risk', '?')}] {blocker.get('name')}: {blocker.get('reason')}")
        lines.append(f"  处理: {blocker.get('required_action')}")
        for local in blocker.get("local_files", []) or []:
            lines.append(f"  文件: {local}")
    return lines


def stage_licenses(output: Path, allow_blocked: bool = False) -> dict:
    """Copy notices, references and all cleared license files into a release folder.

    Raises LicenseError when the manifest is structurally invalid or when
    unresolved blockers exist and allow_blocked is False.
    """

    manifest = load_manifest()
    report = validate_manifest(manifest)
    if report["errors"]:
        raise LicenseError("license manifest invalid:\n" + "\n".join(report["errors"]))

    blockers = manifest.get("blockers", [])
    if blockers and not allow_blocked:
        raise LicenseError(
            "commercial release blocked by unresolved third-party rights:\n"
            + "\n".join(_blocker_lines(blockers))
            + "\nResolve them, or use allow_blocked only for an internal test build."
        )

    output.mkdir(parents=True, exist_ok=True)
    from opentracks_release import GAME, TERMS
    shutil.copy2(GAME / TERMS, output / "AUDIO-TERMS.txt")
    shutil.copy2(NOTICES_PATH, output / "THIRD-PARTY-NOTICES.txt")
    shutil.copy2(REFERENCES_PATH, output / "THIRD-PARTY-REFERENCES.md")

    licenses_dir = output / "licenses"
    licenses_dir.mkdir(exist_ok=True)
    shutil.copy2(ROOT / "licenses" / "README.md", licenses_dir / "README.md")

    copied: list[str] = []
    for component in manifest["components"]:
        source = _resolve(component["license_file"])
        target = output / component["license_file"]
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, target)
        copied.append(component["license_file"])

    for relative in manifest.get("supporting_files", []) or []:
        source = _resolve(relative)
        target = output / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, target)
        copied.append(relative)

    lines = [
        "守住萝卜田与桌边团子兔 · 第三方组件清单",
        "",
        "本清单由 tools/license_registry.py 根据 licenses/manifest.json 生成。",
        "完整许可全文见同目录文件；设计参考见安装目录 THIRD-PARTY-REFERENCES.md。",
        "",
    ]
    for component in manifest["components"]:
        lines.append(f"[{component['category']}] {component['name']}")
        lines.append(f"  作者: {component['author']}")
        lines.append(f"  版本: {component['version']}")
        lines.append(f"  许可: {component['license']}")
        lines.append(f"  全文: {component['license_file']}")
        lines.append(f"  范围: {component['scope']}")
        lines.append("")
    (licenses_dir / "COMPONENTS.txt").write_text("\n".join(lines), "utf8")

    if blockers and allow_blocked:
        unresolved = [
            "内部测试构建 · 未决第三方权利",
            "",
            "本文件只用于内部测试，不得随商业发行包分发。",
            "",
        ] + _blocker_lines(blockers)
        (licenses_dir / "UNRESOLVED-RIGHTS.md").write_text("\n".join(unresolved) + "\n", "utf8")
    else:
        stale = licenses_dir / "UNRESOLVED-RIGHTS.md"
        if stale.exists():
            stale.unlink()

    return {
        "ok": True,
        "components": len(manifest["components"]),
        "copied": copied,
        "blockers": len(blockers),
        "allow_blocked": allow_blocked,
        "output": str(output),
    }


def check_staged(output: Path, commercial: bool = True) -> dict:
    """Verify a staged release folder contains every required license."""

    manifest = load_manifest()
    report = validate_manifest(manifest)
    errors = list(report["errors"])

    if not output.exists():
        raise LicenseError(f"staged folder does not exist: {output}")

    from opentracks_release import GAME, TERMS
    for loose in output.rglob("*"):
        if loose.is_file() and loose.suffix.lower() in (".mp3", ".mp3str"):
            errors.append(f"loose soundtrack in release folder: {loose.name}")
    terms = output / "AUDIO-TERMS.txt"
    if not terms.is_file() or terms.read_bytes() != (GAME / TERMS).read_bytes():
        errors.append("staged audio terms missing or changed")
    for name in ("THIRD-PARTY-NOTICES.txt", "THIRD-PARTY-REFERENCES.md", "licenses/README.md", "licenses/COMPONENTS.txt"):
        if not (output / name).exists():
            errors.append(f"staged folder missing {name}")

    if (output / "licenses" / "manifest.json").exists():
        errors.append("internal manifest.json must not be shipped in a release folder")

    unresolved = output / "licenses" / "UNRESOLVED-RIGHTS.md"
    if commercial and unresolved.exists():
        errors.append("commercial staging contains UNRESOLVED-RIGHTS.md")

    for component in manifest["components"]:
        target = output / component["license_file"]
        if not target.exists():
            errors.append(f"staged folder missing license for {component['id']}: {component['license_file']}")

        elif component["id"].startswith("opentracks-") and sha256(target) != sha256(_resolve(component["license_file"])):
            errors.append(f"staged music license differs: {component['id']}")

    for relative in manifest.get("supporting_files", []) or []:
        if not (output / relative).exists():
            errors.append(f"staged folder missing supporting file: {relative}")

    notices = (output / "THIRD-PARTY-NOTICES.txt").read_text("utf8") if (output / "THIRD-PARTY-NOTICES.txt").exists() else ""
    for component in manifest["components"]:
        token = component["name"].split("（")[0].split("—")[0].strip()
        if token and token not in notices:
            errors.append(f"staged notices do not mention {token!r}")

    return {
        "ok": not errors,
        "errors": errors,
        "warnings": report["warnings"],
        "components": len(manifest["components"]),
        "commercial": commercial,
        "output": str(output),
    }


def main() -> int:
    """Small CLI used by tools/check_licenses.py and ad-hoc inspection."""

    import argparse

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--staged", type=Path, help="verify an already staged release folder")
    parser.add_argument("--allow-blocked", action="store_true", help="do not fail on blockers; for internal test builds")
    parser.add_argument("--report", type=Path, help="write a JSON report")
    args = parser.parse_args()

    try:
        if args.staged:
            report = check_staged(args.staged, commercial=not args.allow_blocked)
        else:
            report = validate_manifest()
            if report["blockers"] and not args.allow_blocked:
                report["ok"] = False
                report["errors"].append(f"{report['blockers']} unresolved rights blocker(s)")
    except LicenseError as exc:
        report = {"ok": False, "errors": [str(exc)]}

    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", "utf8")
    print(json.dumps(report, ensure_ascii=False, indent=2))
    return 0 if report.get("ok") else 1


if __name__ == "__main__":
    raise SystemExit(main())
