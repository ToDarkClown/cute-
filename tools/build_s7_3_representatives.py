"""Build review candidates. Does not change the live campaign catalog."""
from argparse import ArgumentParser
from pathlib import Path
import json

from campaign_s7 import GAME, read
from s7_3_formations import compile_formation, enemy_speeds, spacing_summary


DATA = GAME / "data/campaign_s7"
REGIONS = ("春芽萝卜田", "盛夏溪谷", "金秋丰收镇", "萤火幽林", "冬雪山谷", "远古萝卜之森")
# Future regional budgets start from the current G100 normal payout and
# plateau below twice that amount. These rows are candidate pricing.
BUDGETS = {3: (4350, 1100, 6800), 4: (4950, 1200, 7500),
           5: (5550, 1300, 8300), 6: (6100, 1400, 9000)}
SCENARIOS = {
    1: ("g001", "初守萝卜仓", "easy", "单路布防，先收成熟的萝卜。"),
    15: ("g015", "双畦收获课", "standard", "留下成熟作物交单，另一块田用于补粮。"),
    35: ("g035", "坡田交货", "standard", "用短周期作物补人，规划最后一次交货。"),
    50: ("s7m10", "石犰守垄", "boss", "术式稳住重甲压力，张壳时集中火力。"),
    67: ("s7m02", "溪上送菜", "standard", "依次掩护装车、中转和卸货。"),
    75: ("s7m05", "溪谷集货", "advanced", "订单和招募争用同一批成熟作物。"),
    99: ("g099", "四路收口", "advanced", "前哨分守，交汇处为漏怪留后备火力。"),
    100: ("s7m11", "溪谷冲线", "boss", "给第一排留补位粮，预留控制打断冲锋。"),
    125: ("s7m06", "镇口双筐", "standard", "按两侧压力分配防线和补修机会。"),
    150: ("s7m12", "丰收镇的荆篱", "boss", "在主战路留群攻，集火后援。"),
    156: ("s7m11", "林道翻垄试炼", "elite", "复核冲锋打断及错路补救。"),
    175: ("s7m08", "雾里水渠", "advanced", "把近战与术式布在湿地附近。"),
    200: ("s7m10", "萤灯伏壳", "boss", "低雾限制远程物理火力，利用较长的二阶段张壳。"),
    225: ("s7m03", "雪坡转运", "advanced", "让前哨护住转运点，并保留后段补位。"),
    250: ("s7m11", "冻原碾角", "boss", "看到长蓄力后再出控制，避免首排孤立。"),
    266: ("s7m12", "古根援军试炼", "elite", "复核召唤上限、后援点杀和近战补位。"),
    275: ("s7m07", "林缘双筐", "advanced", "比较多路线合守与两筐独守。"),
    290: ("s7m09", "终章前的集市", "easy", "两种作物即可加粮，提前拦截卷球来客。"),
    300: ("s7m12", "古根召集者", "boss", "重壳和治疗分阶段登场，保留术式与群攻。"),
}
BOSSES = {50: ("iron_shell", 310), 100: ("furrow_ram", 560), 150: ("bramble_caller", 790),
          156: ("furrow_ram", 660), 200: ("lantern_warden", 590), 250: ("frost_ram", 810),
          266: ("bramble_caller", 1080), 300: ("root_caller", 1050)}
OPENING_TUNING = {50: 10, 67: 8, 75: 10, 125: 10, 175: 10, 225: 12, 275: 11}


def reward(number, difficulty="standard"):
    region = (number - 1) // 50 + 1
    first, replay, chapter = BUDGETS[region]
    adjustment = {"easy": -350, "standard": 0, "advanced": 500, "elite": 750, "boss": 1600}[difficulty]
    return {"first": first + adjustment, "replay": replay + adjustment // 10,
            "chapter_end": chapter if number % 10 == 0 else 0}


def rationale_budget(after):
    return sum(
        payout["first"] + payout["chapter_end"]
        for number in range(101, after + 1)
        for payout in [reward(number, SCENARIOS.get(number, ("", "", "standard"))[2])]
    )


def progression_payouts():
    official = read(GAME / "data/economy_v3.json")["campaign"]
    schedule = []
    for number in range(1, 301):
        level_id = f"G{number:03d}"
        quote = official.get(level_id)
        if quote is None:
            quote = reward(number, SCENARIOS.get(number, ("", "", "standard"))[2])
        schedule.append(quote["first"] + quote["chapter_end"])
    return schedule


def build(number, entry, speeds, iteration):
    source, title, difficulty, hint = SCENARIOS[number]
    sample = source.startswith("s7m")
    level = read(DATA / ("s7_2" if sample else "s7_1b") / f"{source}.json")
    before = spacing_summary(level, speeds)
    level_id = f"G{number:03d}"
    region = (number - 1) // 50 + 1
    chapter = (number - 1) // 10 + 1
    level.pop("sample_after", None)
    level.update(id=level_id, name=f"{number:03d} · {title}", note=hint, chapter=chapter,
                 chapter_name=f"{REGIONS[region - 1]} · {chapter}", route_pool=[level_id + "_map"],
                 legacy_milestone=f"L{number:02d}" if number <= 9 else "",
                 content_revision=entry["revision"] + 1 if entry else 1,
                 unlock_after=f"G{number - 1:03d}" if number > 1 else None,
                 region_id=f"region-{region:02d}", chapter_id=f"chapter-{chapter:02d}",
                 map_template=source, difficulty=difficulty, strategy_hint=hint)
    level["recipe"]["id"] = level["route_pool"][0]
    current = read(GAME / entry["path"].removeprefix("res://")) if entry else {}
    level["first_clear_unlocks"] = current.get("first_clear_unlocks", [])
    level["economy"] = reward(number, difficulty) if not entry else current.get("economy", {})
    mechanics = level.get("mechanics")
    if number in (15, 35):
        mechanics = {"version": 1, "rules": [], "orders": {"leafy": 2, "daikon": 1}}
        level["mechanics"] = mechanics
    if mechanics:
        mechanics["briefing"] = hint
    if number in BOSSES:
        boss, hp = BOSSES[number]
        mechanics["boss"] = {"id": boss, "hp": hp}
        if number == 200:
            mechanics["rules"] = ["low_fog"]
        level["waves"][-1]["formation"] = "boss"
    if number in (50, 100, 150, 200, 250, 300):
        level["initial_food"] = min(level["initial_food"], 14)
    if number in (67, 225):
        for wave in level["waves"]:
            wave["formation"] = "escort"
    if number == 290:
        level["initial_food"] = 18
        for wave in level["waves"]:
            wave["formation"] = "rush"
    if iteration == 2 and number in OPENING_TUNING:
        level["initial_food"] = OPENING_TUNING[number]
        level["content_revision"] += 1
    compile_formation(level, speeds)
    return level, {"id": level_id, "source": source, "source_kind": "sample" if sample else "formal",
                   "source_spacing": before, "candidate_spacing": spacing_summary(level, speeds),
                   "candidate_prior_income_after_g100": rationale_budget(number - 1)}


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    parser.add_argument("--iteration", type=int, choices=(1, 2), default=1)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    world = read(DATA / "world.json")
    entries = {row["id"]: row for region in world["regions"] for chapter in region["chapters"]
               for row in chapter["levels"]}
    speeds = enemy_speeds()
    report = []
    for number in SCENARIOS:
        level, row = build(number, entries.get(f"G{number:03d}"), speeds, args.iteration)
        (args.out / (level["id"].lower() + ".json")).write_text(
            json.dumps(level, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        report.append(row)
    (args.out / "manifest.json").write_text(
        json.dumps({"version": 1, "status": "candidate", "levels": report,
                    "progression_payouts": progression_payouts()},
                   ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"{len(report)} candidates in {args.out}")


if __name__ == "__main__":
    main()
