"""Merge completed S7-2 crop and dual-basket engine batches into the review JSON."""

import argparse
import json
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
CROPS = ("leafy", "daikon", "edamame")
MATURITY = (1, 2, 3)
FERTILE = (0, 1, 1)
YIELDS = {"A": (1, 4, 7), "B": (2, 4, 7), "C": (2, 5, 9)}
PLANS = ("leafy", "daikon", "edamame", "staggered", "emergency")
STAGE = "S7-2 crop and dual-basket comparison"


def rates():
    """The steady per-plot rate omits the initial ripe crop and one-off effects."""
    return {
        variant: {
            crop: {
                "maturity_in_waves": waves,
                "base_food": food,
                "fertile_food_add": fertile,
                "rounding": "粮/波，四舍五入至小数点后四位",
                "ordinary": [round((food + bonus) / waves, 4) for bonus in range(3)],
                "fertile": [round((food + fertile + bonus) / waves, 4) for bonus in range(3)],
            }
            for crop, waves, food, fertile in zip(CROPS, MATURITY, foods, FERTILE)
        }
        for variant, foods in YIELDS.items()
    }


def summarize(trace):
    actions = trace["actions"]
    fixture = next((row for row in actions if row["action"] == "fixture_front_loss"), None)
    replacement = next((row for row in actions if fixture and row["action"] == "place"
                        and row["wave"] > fixture["wave"] and row["detail"]["actor"] == fixture["detail"]["actor"]), None)
    wave_rows = []
    for wave in trace["waves"]:
        wave_actions = [row for row in actions if row["wave"] == wave["wave"]]
        wave_rows.append({
            "wave": wave["wave"],
            "seconds": wave["seconds"],
            "food_before_prep": wave["food_open"],
            "food_harvested": sum(row["food"] for row in wave_actions if row["action"] == "harvest"),
            "food_at_start": wave["food_start"],
            "food_at_end": wave["food_end"],
            "guards_at_start": wave["guards_start"],
            "guards_at_end": wave["guards_end"],
            "plots_at_start": wave["plots_start"],
            "plots_at_end": wave["plots_end"],
            "granary_hp": wave["hp_end"],
            "basket_hp": wave["basket_hp_end"],
            "leak_events": wave["leak_events"],
        })
    return {**{key: trace[key] for key in (
        "level", "seed", "outcome", "policy", "profile", "growth", "crop_case", "crop_plan",
        "has_harvest_boost", "roster", "start_food", "end_food", "food_sources", "food_spending", "seconds",
        "hp", "basket_hp", "cart", "goal_result", "leaks", "leak_damage", "kills", "deaths", "facilities", "tools",
    )}, "starting_crops": trace["opening"]["crops"], "fixture": fixture, "replacement": replacement,
        "defeat_reason": trace.get("defeat_reason", ""), "waves": wave_rows, "actions": actions}


def compile_evidence(paths, checkpoints):
    cases = {}
    checks = []
    for path in paths + checkpoints:
        batch = json.loads(path.read_text(encoding="utf-8-sig"))
        if batch.get("stage") != STAGE or (not batch.get("complete") and path not in checkpoints) or batch.get("failures"):
            raise ValueError(f"Unusable crop comparison batch: {path}")
        checks.append({"batch": path.parent.name, "complete": batch["complete"],
                       "assertions": batch["assertions"], "traces": len(batch["traces"])})
        for trace in batch["traces"]:
            case = tuple(trace[key] for key in ("level", "crop_case", "crop_plan", "profile", "policy", "fixture_loss_wave"))
            if case in cases:
                raise ValueError(f"Duplicate crop comparison case: {case}")
            cases[case] = summarize(trace)
    return checks, [cases[key] for key in sorted(cases)]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("inputs", type=Path, nargs="+")
    parser.add_argument("--checkpoint", type=Path, action="append", default=[],
                        help="Include complete trials from a deliberately stopped batch")
    parser.add_argument("--decision", required=True)
    parser.add_argument("--output", type=Path,
                        default=ROOT / "design/garden-guard/S7-2-作物收益与成长对照数据.json")
    args = parser.parse_args()
    checks, traces = compile_evidence(args.inputs, args.checkpoint)
    expected = {(level, variant, plan) for level in ("G067", "G099") for variant in YIELDS for plan in PLANS}
    observed = {(row["level"], row["crop_case"], row["crop_plan"]) for row in traces
                if row["profile"] == "C" and not row["fixture"]}
    report = {
        "stage": "S7-2",
        "method": "通过正式 S7-1C 成长购买、正式战斗与种植操作逐波运行。实验模型仅替换指定作物的基础收粮，旧的预种成熟白萝卜照常收取。",
        "planting_plans": {
            "leafy": "新播只种叶菜",
            "daikon": "新播只种白萝卜",
            "edamame": "新播只种毛豆",
            "staggered": "各田格优先种叶菜、白萝卜、毛豆，剩余波次不足时下调成熟周期",
            "emergency": "开局和最近一波有阵亡时先种叶菜，其余时间优先投资长周期",
            "": "双筐对照沿既有混合种植脚本安排作物",
        },
        "decision": args.decision,
        "bonuses": {
            "rate_array_order": ["基础", "实穗 +1/次", "实穗 + 局内强化共 +2/次"],
            "one_off_omitted": "首收奖励与换茬奖励按正常触发结算，稳态收益表排除这两项。",
            "growth_note": "收获回复间隔等非粮食效应走正式成长。播种、成熟和收割仍受成功守过的波次约束。",
        },
        "steady_food_per_plot_wave": rates(),
        "recovery_fixture": "在指定波第 220 帧，用真实伤害结算淘汰一名存活大嘴。操作流水包含被淘汰者及下一次成功招募同类守卫的位置、波次和成本。",
        "formal_crop_matrix": {"expected": len(expected), "completed": len(expected & observed),
                               "missing": sorted(expected - observed)},
        "batches": checks,
        "traces": traces,
    }
    args.output.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
