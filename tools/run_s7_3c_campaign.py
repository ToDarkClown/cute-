"""Compare S7-3B/S7-3C and verify legal C-profile wins on the formal catalog."""
from argparse import ArgumentParser
from pathlib import Path

from run_s7_3a_campaign import ROOT, run_batch
from run_s7_3b_campaign import CANDIDATE

EVIDENCE = ROOT / "design/garden-guard/s7-3c-campaign"
POLICIES = ["mixed_story", "mixed_front_support", "mixed_focus_control", "mixed_boss",
            "mixed_rebalance", "mixed_move", "mixed_ranged", "mixed_healing", "mixed_rotation"]


def run(folder, ids, profile, policies, project, *, first_win=False, multi_block=False):
    run_batch(folder, CANDIDATE, ids, [profile], policies, 375, True, first_win,
              slug="s7_3b_campaign_gate", project=project, multi_block=multi_block)


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("suite", choices=("compare", "all", "retry"))
    parser.add_argument("--output", type=Path, default=EVIDENCE)
    parser.add_argument("--project", type=Path, default=ROOT / "game", help="Isolated copy of the formal project")
    parser.add_argument("--ids", help="Comma-separated G IDs for retry")
    parser.add_argument("--policies", default=",".join(POLICIES))
    args = parser.parse_args()
    project = args.project.resolve()
    if args.suite == "compare":
        for profile, ids in (("C", ["G001", "G004", "G008", "G012", "G050", "G150", "G250", "G300"]),
                             ("F", ["G099"])):
            for revision in ("S7-3B", "S7-3C"):
                run(args.output / "comparison" / profile / revision, ids, profile,
                    ["frontline", "mixed_front_support"], project, multi_block=revision == "S7-3B")
    elif args.suite == "retry":
        if not args.ids:
            parser.error("--ids is required for retry")
        run(args.output / "retry" / args.ids.replace(",", "-"), args.ids.split(","), "C",
            args.policies.split(","), project, first_win=True)
    else:
        for start in range(1, 301, 15):
            ids = [f"G{number:03}" for number in range(start, min(start + 15, 301))]
            run(args.output / "full" / f"{ids[0]}-{ids[-1]}", ids, "C", POLICIES, project, first_win=True)


if __name__ == "__main__":
    main()
