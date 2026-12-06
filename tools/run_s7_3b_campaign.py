"""Run serial, isolated S7-3B acceptance comparisons with production actions."""
from argparse import ArgumentParser
from pathlib import Path

from calibrate_s7_3a_campaign import DESIGN, DESTINATION, REPRESENTATIVES
from run_s7_3a_campaign import run_batch

EVIDENCE = DESIGN / "s7-3b-campaign"
CANDIDATE = EVIDENCE / "review-catalog"
BOSSES = (50, 100, 150, 200, 250, 300)
FIXED_SAMPLE = tuple(sorted((*REPRESENTATIVES, 40, 70, 110, 156, 210, 266)))
ROSTERS = ("mouth", "mouth_healer", "mixed_front_support", "mixed_control", "mushroom",
           "longneck", "mixed_story", "mixed_strict_fixed")


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("suite", choices=("boss", "fixed", "all", "custom", "crops", "routes", "pressure"))
    parser.add_argument("--before", action="store_true")
    parser.add_argument("--ids", default="")
    parser.add_argument("--profiles", default="C")
    parser.add_argument("--policies", default="mixed_story")
    parser.add_argument("--label", default="custom")
    parser.add_argument("--project", type=Path, help="Isolated project using the final formal catalog")
    args = parser.parse_args()
    catalog = DESTINATION if args.before else CANDIDATE
    if args.project and (args.before or args.suite not in {"all", "custom"}):
        parser.error("--project is for final formal-directory checks")
    project = args.project.resolve() if args.project else None
    numbers, profiles, policies, size = list(range(1, 301)), ["C"], [
        "mixed_story", "mixed_front_support", "mixed_focus_control", "mixed_boss",
        "mixed_rebalance", "mixed_move", "mixed_ranged", "mixed_healing", "mixed_rotation"], 15
    if args.suite == "boss":
        numbers, profiles, policies, size = BOSSES, ["A", "C", "D", "F"], list(ROSTERS), 1
    elif args.suite == "fixed":
        numbers, policies, size = FIXED_SAMPLE, ["mixed_strict_fixed"], 10
    elif args.suite == "crops":
        numbers, profiles, policies = [99], ["F"], ["mixed_leafy", "mixed_daikon", "mixed_edamame", "mixed_emergency"]
    elif args.suite == "routes":
        numbers, policies, size = BOSSES[1:], ["mixed_focus_control", "mixed_lane_response"], 5
    elif args.suite == "pressure":
        numbers, policies, size = [158, 211], ["mixed_strict_fixed", "mixed_story"], 2
    elif args.suite == "custom":
        numbers = [int(value.removeprefix("G")) for value in args.ids.split(",") if value]
        profiles, policies = args.profiles.split(","), args.policies.split(",")
    elif args.ids:
        parser.error("--ids is for custom batches")
    if not numbers or any(number < 1 or number > 300 for number in numbers):
        parser.error("Provide G001 through G300")
    ids = [f"G{number:03}" for number in numbers]
    label = args.label if args.suite == "custom" else args.suite
    for offset in range(0, len(ids), size):
        batch = ids[offset:offset + size]
        folder = EVIDENCE / ("before" if args.before else "after") / label / f"{batch[0]}-{batch[-1]}"
        if args.suite == "boss":
            for profile in profiles:
                for index in range(0, len(policies), 4):
                    run_batch(folder / f"{profile}-{index}", catalog, batch, [profile], policies[index:index + 4],
                              210, True, False, slug="s7_3b_campaign_gate", multi_block=True)
        else:
            run_batch(folder, catalog, batch, profiles, policies, 210, True, args.suite in {"custom", "all"},
                      slug="s7_3b_campaign_gate", project=project, multi_block=True)


if __name__ == "__main__":
    main()
