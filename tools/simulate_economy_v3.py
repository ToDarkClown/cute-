"""Simulate Economy V3 with isolated Godot rule/catalog parity and explicit player assumptions."""

import argparse
from collections import Counter
from heapq import heappop, heappush
import json
import os
from pathlib import Path
import random
import tempfile

from run_s5_runtime import ROOT, run

CONFIG = json.loads((ROOT / "game/data/economy_v3.json").read_text(encoding="utf-8"))
HOURS = (.5, 1, 2, 5, 10, 20, 40, 100)
STYLES = ("campaign", "garden", "arcade", "mixed", "collector")
# Eligible credit and boards cleared per synthetic session. Sky settles one flight
# at a time; pinball and seed sessions have no numbered clears.
SAMPLES = {
    "play_pea": [(120, 0, 0), (120, 100, 0), (120, 220, 0)],
    "play_ball": [(22, 12, 0), (75, 110, 1), (240, 500, 3)],
    "play_bubble": [(25, 20, 0), (85, 240, 1), (240, 1600, 3)],
    "play_marble": [(28, 70, 0), (95, 500, 1), (240, 2600, 2)],
    "play_pinball": [(25, 7, 0), (120, 105, 0), (300, 480, 0)],
    "play_sky": [(22, 42, 0), (100, 420, 1), (200, 2400, 1)],
}
SAMPLE_WEIGHTS = [25, 60, 15]
MAX_WALLET = 1_000_000_000
PLAY_SESSION = {
    "campaign": (1.0, 1.0), "garden": (0.0, 0.0), "arcade": (1.0, 0.0),
    "mixed": (.65, .6), "collector": (.8, .3),
}


def arcade_quote(game, milliseconds, credit, stage=0, previous=0):
    row = CONFIG["arcade"][game]
    numerator, denominator = row["coefficient"]
    raw = credit * numerator // denominator
    if stage:
        raw += row["clear"] + (row.get("boss", 0) if stage % 5 == 0 else 0)
    regular = min(raw, milliseconds * int(CONFIG["arcade_rate"]) // 60000)
    first = stage > previous and (stage <= 5 or stage % 5 == 0)
    bonus = int(CONFIG["arcade_milestone"]) if first else 0
    return min(MAX_WALLET, regular + bonus), {"regular": regular, "first": bonus, "withheld": raw - regular}


def pack_metrics(pack):
    p = [weight / sum(pack["weights"]) for weight in pack["weights"]]
    pay = pack["pay"]
    natural = 1 - (1 - p[-1]) ** 5
    forced = natural * (1 - natural) ** pack["pity"] / (1 - (1 - natural) ** pack["pity"])
    mean = sum(prob * value for prob, value in zip(p, pay))
    correction = p[0] ** 5 * (pay[1] - pay[0])
    replaced = (mean - p[-1] * pay[-1]) / (1 - p[-1]) + correction / (5 * (1 - natural))
    return {
        "natural_five_per_pack": natural,
        "forced_five_per_pack": forced,
        "all_repeat_return": round(5 * mean + correction + forced * (pay[-1] - replaced), 2),
    }


def read_runtime_data():
    # Keep the runner logs under the normal isolated-run directory; the fixture
    # itself is temporary and the generator never writes to the game config.
    with tempfile.TemporaryDirectory(prefix="economy-sim-") as folder:
        old = os.environ.get("GARDEN_GUARD_REPORT_DIR")
        os.environ["GARDEN_GUARD_REPORT_DIR"] = folder
        try:
            run("economy_v3_simulation_data")
            data = json.loads((Path(folder) / "economy_v3_simulation_data.json").read_text(encoding="utf8"))
        finally:
            if old is None:
                os.environ.pop("GARDEN_GUARD_REPORT_DIR")
            else:
                os.environ["GARDEN_GUARD_REPORT_DIR"] = old
    for game, ms, credit, stage, previous, paid, detail in data["vectors"]:
        if arcade_quote(game, ms, credit, stage, previous) != (paid, detail):
            raise ValueError(f"Godot/Python quote mismatch for {game}/{ms}/{credit}/{stage}/{previous}")
    return data


def campaign_attempt(level, rng, traces):
    won = rng.random() >= .25
    attempts = traces.get(level, [])
    durations = [a["simulation_seconds"] for a in attempts if a["outcome"] == ("victory" if won else "defeat")]
    row = CONFIG["campaign"][level]
    fallback = row["schedule_ticks"] * CONFIG["battle_step_seconds"]
    seconds = durations[0] if durations else fallback * (1 if won else .65)
    select_and_plan = rng.triangular(35, 145, 70)
    between_waves = rng.triangular(7, 25, 12) * (len(attempts[-1]["samples"]) if attempts else 3)
    return seconds + select_and_plan + between_waves + (0 if won else 15), won


class Player:
    def __init__(self, style, consume, rng, catalog, card_groups, unlocked):
        self.style = style
        self.consume = consume
        self.rng = rng
        self.catalog = catalog
        self.card_groups = card_groups
        self.unlocked = unlocked
        self.balance = int(CONFIG["opening"])
        self.income = Counter()
        self.spend = Counter()
        self.assets = {key: set() for key in catalog}
        self.first_clears = 0
        self.campaign_failures = 0
        self.replays = 0
        self.arcade_stages = Counter()
        self.arcade_active = Counter()
        self.arcade_regular = Counter()
        self.arcade_first = Counter()
        self.arcade_time_cap = Counter()
        self.cells = set()
        self.pages = set()
        self.pack_count = Counter()
        self.pity = Counter()
        self.plot_ready = [(0, 1)]
        self.production = 0.0
        self.parallel = 0.0
        self.active = 0.0
        self.card_budget = 0.0
        self.wall = 0.0

    def credit(self, source, amount):
        applied = min(amount, MAX_WALLET - self.balance)
        self.balance += applied
        self.income[source] += applied
        if source not in {"card_return", "card_page"}:
            self.card_budget += applied * (.45 if self.style == "collector" else .10)

    def buy(self, source, price, reserve=0):
        if self.balance < price + reserve:
            return False
        self.balance -= price
        self.spend[source] += price
        return True

    def garden(self, seconds, parallel=False):
        end = self.production + seconds
        while self.plot_ready and self.plot_ready[0][0] <= end:
            ready, plot = heappop(self.plot_ready)
            self.credit(f"garden/{plot}", int(CONFIG["harvest"]["180"]))
            heappush(self.plot_ready, (ready + 165, plot))
            if self.style == "garden":
                self.expand(ready)
        self.production = end
        if parallel:
            self.parallel += seconds

    def expand(self, now):
        count = len(self.plot_ready)
        if self.consume and count <= len(CONFIG["plots"]) and self.buy("garden_plot", int(CONFIG["plots"][count - 1]), 1500):
            heappush(self.plot_ready, (now + 165, count + 1))

    def arcade(self, game, seconds, credit, clear_count):
        self.arcade_active[game] += seconds
        count = max(1, clear_count)
        # The safety cap applies to each settlement checkpoint, not the whole
        # run. This synthetic sample divides eligible credit and time evenly.
        for i in range(1, count + 1):
            previous = self.arcade_stages[game]
            stage = previous + 1 if clear_count else 0
            slice_ms = seconds * 1000 * i // count - seconds * 1000 * (i - 1) // count
            score = credit * i // count - credit * (i - 1) // count
            amount, detail = arcade_quote(game, slice_ms, score, stage, previous)
            self.arcade_regular[game] += detail["regular"]
            self.arcade_first[game] += detail["first"]
            self.arcade_time_cap[game] += detail["withheld"]
            self.credit(game, amount)
            if stage:
                self.arcade_stages[game] = stage

    def pack(self, style):
        pack = CONFIG["packs"][style]
        price = int(pack["price"])
        if self.card_budget < price or not self.buy("card_buy", price, 1500):
            return
        self.card_budget -= price
        self.pack_count[style] += 1
        ranks = self.rng.choices(range(1, 6), pack["weights"], k=5)
        if ranks == [1] * 5:
            ranks[self.rng.randrange(5)] = 2
        if self.pity[style] + 1 >= pack["pity"] and 5 not in ranks:
            ranks[self.rng.randrange(5)] = 5
        self.pity[style] = 0 if 5 in ranks else self.pity[style] + 1
        choices = [(group, item) for group, ids in self.card_groups.items() for item in ids]
        for (group, identity), star in zip(self.rng.sample(choices, 5), ranks):
            cell = (identity, star)
            value = int(pack["pay"][star - 1])
            self.credit("card_return", value if cell in self.cells else (3 * value + 1) // 2)
            self.cells.add(cell)
            page = (group, star)
            if page not in self.pages and all((member, star) in self.cells for member in self.card_groups[group]):
                self.pages.add(page)
                self.credit("card_page", star * int(CONFIG["card_page_per_star"]))

    def shop(self):
        if not self.consume:
            return
        if self.style != "campaign":
            self.expand(self.production)
        if self.style in {"campaign", "mixed"}:
            for identity, item in self.catalog["talent"].items():
                owned = self.assets["talent"]
                if identity in owned or (item["parent"] and item["parent"] not in owned):
                    continue
                if item["gate"] and int(item["gate"][1:]) > self.first_clears:
                    continue
                if self.buy("talent", item["price"], 1500):
                    owned.add(identity)
                    return
        categories = {"campaign": ["shop"], "mixed": ["shop", "furniture", "toy"],
                      "garden": ["furniture", "toy"], "arcade": ["shop", "toy"],
                      "collector": ["pack", "pack", "shop"]}[self.style]
        if self.rng.random() >= .35:
            return
        category = self.rng.choice(categories)
        if category == "pack" or (self.style in {"mixed", "arcade"} and self.rng.random() < .18):
            self.pack(self.rng.choices(["normal", "premium", "deluxe"], [65, 26, 9])[0])
            return
        choices = []
        actors = set(self.unlocked[self.first_clears])
        actors.update(self.catalog["talent"][identity]["actor"] for identity in self.assets["talent"])
        for identity, item in self.catalog[category].items():
            price = item["price"] if category == "shop" else item
            if category == "shop" and item["actors"] and not actors.intersection(item["actors"]):
                continue
            if identity not in self.assets[category] and price <= self.balance - 2500:
                choices.append((identity, price))
        if choices:
            identity, price = self.rng.choice(choices)
            if self.buy(category, price, 2500):
                self.assets[category].add(identity)

    def result(self):
        gross, spent = sum(self.income.values()), sum(self.spend.values())
        assert self.balance == CONFIG["opening"] + gross - spent
        return {
            "active_hours": self.active / 3600, "real_hours": self.wall / 3600,
            "production_hours": self.production / 3600, "parallel_hours": self.parallel / 3600,
            "campaign_first_clears": self.first_clears, "campaign_replays": self.replays,
            "campaign_failed_attempts": self.campaign_failures,
            "gross_income": gross, "net_income": gross - spent, "total_spend": spent, "wallet": self.balance,
            "income": dict(self.income), "spend": dict(self.spend),
            "arcade": {game: {"regular": self.arcade_regular[game], "first": self.arcade_first[game],
                              "time_cap_withheld": self.arcade_time_cap[game], "clears": self.arcade_stages[game],
                              "active_seconds": seconds, "credits_per_minute": round(self.income[game] * 60 / seconds, 2)}
                       for game, seconds in self.arcade_active.items()},
            "assets": {**{key: sorted(values) for key, values in self.assets.items()},
                       "plots": len(self.plot_ready), "pack_count": dict(self.pack_count),
                       "card_cells": sorted(self.cells), "completed_pages": sorted(self.pages)},
            "random_cabinet_permanent_coins": 0,
        }


def simulate(hours, style, consume, seed, runtime, traces):
    # Earning-duration/score rolls use an independent stream so shopping draws
    # do not advance the gameplay RNG in the no-spend comparison.
    rng = random.Random(seed)
    player = Player(style, consume, random.Random(seed + 733), runtime["catalog"], runtime["card_groups"], runtime["unlocked"])
    active_share, campaign_share = PLAY_SESSION[style]
    horizon = hours * 3600
    if style == "garden":
        while player.wall < horizon:
            seconds = min(rng.uniform(300, 1200), horizon - player.wall)
            player.garden(seconds)
            player.wall += seconds
            player.shop()
        return player.result()
    while player.wall < horizon:
        left = horizon - player.wall
        if rng.random() < campaign_share:
            index = min(100, player.first_clears + 1)
            level = f"G{index:03d}"
            seconds, won = campaign_attempt(level, rng, traces)
            wall = seconds / active_share
            if wall > left:
                player.active += left * active_share
                player.wall += left
                break
            if won:
                row = CONFIG["campaign"][level]
                if player.first_clears < 100:
                    player.credit("campaign_first", int(row["first"] + row["chapter_end"]))
                    player.first_clears += 1
                else:
                    player.credit("campaign_replay", int(row["replay"]))
                    player.replays += 1
            else:
                player.campaign_failures += 1
        else:
            game = rng.choice(tuple(SAMPLES))
            seconds, credit, clear_count = SAMPLES[game][rng.choices(range(3), SAMPLE_WEIGHTS)[0]]
            wall = seconds / active_share + rng.uniform(7, 24)
            player.garden(min(left, wall))
            player.parallel += min(left, seconds)
            if wall > left:
                player.active += min(left, seconds)
                player.wall += left
                break
            player.arcade(game, seconds, credit, clear_count)
        player.active += seconds
        player.wall += wall
        player.shop()
    return player.result()


def sample_rates(game, rows):
    results = {}
    for label, (seconds, credit, clears) in zip(("failed_or_low", "ordinary", "high"), rows):
        count = max(1, clears)
        milestones = 0
        regular = 0
        cap_withheld = 0
        for i in range(1, count + 1):
            ms = seconds * 1000 * i // count - seconds * 1000 * (i - 1) // count
            points = credit * i // count - credit * (i - 1) // count
            _, detail = arcade_quote(game, ms, points, i if clears else 0, i - 1)
            milestones += detail["first"]
            regular += detail["regular"]
            cap_withheld += detail["withheld"]
        results[label] = {"seconds": seconds, "credit": credit, "clears": clears, "regular": regular,
                          "first": milestones, "time_cap_withheld": cap_withheld,
                          "first_route_coins_per_minute": round((regular + milestones) * 60 / seconds, 2),
                          "repeat_route_coins_per_minute": round(regular * 60 / seconds, 2)}
    return results


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--campaign-report", type=Path)
    args = parser.parse_args()
    runtime = read_runtime_data()
    traces = {}
    if args.campaign_report:
        report = json.loads(args.campaign_report.read_text(encoding="utf-8"))
        if not report["complete"] or len(report["profiles"]["stage"]) != 100:
            raise ValueError("A complete 100-level stage-tree report is required")
        traces = {row["level"]: row["attempts"] for row in report["profiles"]["stage"]}
    seeds = [1128, 3126, 6613, 9209, 14723]
    result = {
        "method": "Synthetic player scenarios with a live exported catalog and quote parity checks. No human observations.",
        "rule_parity_cases": len(runtime["vectors"]),
        "campaign_timing": "stage-tree traces with synthetic planning/failed-attempt overhead" if traces else "spawn schedule approximation and synthetic planning overhead",
        "campaign_attempt_failure_rate_assumption": .25,
        "arcade_failure_normal_high_mix": SAMPLE_WEIGHTS,
        "packs": {style: pack_metrics(pack) for style, pack in CONFIG["packs"].items()},
        "samples": {game: sample_rates(game, rows) for game, rows in SAMPLES.items()},
        "seeds": seeds,
        "scenarios": {
            str(hours): {style: {
                policy: [simulate(hours, style, policy == "normal_spend", seed, runtime, traces) for seed in seeds]
                for policy in ("no_spend", "normal_spend")} for style in STYLES} for hours in HOURS
        },
    }
    content = json.dumps(result, ensure_ascii=False, indent=2) + "\n"
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(content, encoding="utf-8")
    else:
        print(content, end="")


if __name__ == "__main__":
    main()
