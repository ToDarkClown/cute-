"""Install reviewed S5 balance data only; preserve art approvals and old rules."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DESIGN = ROOT / "design/garden-guard/balance_v2"

def main():
    spec = json.loads((DESIGN / "balance_spec.json").read_text(encoding="utf-8"))
    proposal = json.loads((DESIGN / "campaign_proposal.json").read_text(encoding="utf-8"))
    content = json.loads((ROOT / "game/data/content.json").read_text(encoding="utf-8"))
    for kind in ["guardians", "enemies"]:
        old = {x["id"]: x for x in content[kind]}
        for row in spec[kind]:
            row["actor"] = old[row["id"]].get("actor", row["id"])
            row["armor"] = 0
            if kind == "guardians":
                if row["id"] == "fog": row["slow"] = row["slow_pct"] / 100
                if row["id"] == "bell": row.update(pulse_ticks=60,buff_ticks=60,max_targets=3,interval_multiplier=.8)
                if row["id"] in ["deepseek", "claude"]: row["skill_interval_ticks"] = row["skill"]["cooldown_ticks"]
            elif row["id"] == "sprout_slime": row["can_split"] = True
            elif row["id"] == "herb_snail": row.update(heal=5,heal_radius=100,heal_targets=2,heal_interval_ticks=80)
    spec["status"] = "runtime_v2"
    spec["revision"] = "S5-2"
    # Explicit mapping for all 28 nodes. Non-stat nodes remain their actual
    # unlock/economy effects; bonuses are frozen on mission entry.
    spec["talent_mapping"] = {
        "roots":{"radius":8}, "watch":{"bigmouth_damage_pct":15,"healer_heal":1},
        "orbit":{"unlock_actor":"deepseek"},"paper":{"unlock_actor":"claude"},
        "reach":{"ranged_radius":12},"strike":{"ranged_damage_pct":15},
        "nurture":{"initial_food":2},"commands":{"tool_capacity":1},
        "bomb":{"unlock_tool":"bean_bomb"},"hedge":{"unlock_tool":"grass_hedge"},
        "signal":{"whistle_damage":4},"tide_reach":{"deepseek_radius":12},
        "paper_reach":{"claude_radius":12},"bomb_force":{"bomb_damage":3},
        "tide_damage":{"deepseek_damage_pct":15},"paper_guard":{"seal_shield":1},
        "pantry":{"initial_food":1},"bomb_reach":{"bomb_radius":12},
        "whistle_force":{"whistle_damage":2},"tide_health":{"deepseek_hp":8},
        "paper_damage":{"claude_damage_pct":15},"harvest_yield":{"harvest_food":1},
        "bomb_finish":{"bomb_damage":3},"whistle_duration":{"focus_ticks":20},
        "tide_speed":{"deepseek_interval_multiplier":.9},"paper_health":{"claude_hp":8},
        "front_guard":{"bigmouth_hp":12},"harvest_shield":{"first_harvest_shield":2}
    }
    runtime_path = ROOT / "game/data/s5_balance_v2.json"
    if runtime_path.is_file():
        current = json.loads(runtime_path.read_text(encoding="utf-8"))
        if "single_block_rules" in current:
            spec["single_block_rules"] = current["single_block_rules"]
    runtime_path.write_text(json.dumps(spec,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
    for row in proposal["levels"]:
        path = ROOT / f"game/data/campaign100/{row['id'].lower()}.json"
        level = json.loads(path.read_text(encoding="utf-8"))
        for key in ["initial_food", "hp_multiplier"]: level[key] = row[key]
        level.update(balance_revision="S5-2",schedule_revision="authored_v2")
        level["waves"] = row["waves"]
        path.write_text(json.dumps(level,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
    print(f"Installed S5-2: 8 guardians, 8 enemy forms, {len(spec['talent_mapping'])} legacy talents, 100 levels / 516 waves.")

if __name__ == "__main__":main()
