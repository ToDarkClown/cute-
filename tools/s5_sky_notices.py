"""Stage the Radish Sky notices for existing Windows S5 release targets."""
from pathlib import Path
from shutil import copy2

ROOT = Path(__file__).resolve().parents[1]
IN_GAME = Path("assets/garden_guard_s5_sky/LICENSES.md")
NOTICE_FILES = {
    Path("THIRD-PARTY-NOTICES.txt"): Path("THIRD-PARTY-NOTICES.txt"),
    Path("licenses/Radish-Sky-sources.md"): Path("licenses/Radish-Sky-sources.md"),
    Path("game") / IN_GAME: Path("licenses/Radish-Sky-LICENSES.md"),
}


def stage_notices(output: Path) -> None:
    for source, relative in NOTICE_FILES.items():
        destination = output / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        copy2(ROOT / source, destination)
