"""Reproduce cabinet theoretical returns from the production GDScript tables."""

import ast
from collections import Counter
from fractions import Fraction
from itertools import product
from pathlib import Path
import re


RULES = (Path(__file__).resolve().parents[1] /
         "game/scripts/garden_guard/s5_slot_rules.gd").read_text(encoding="utf-8")


def table(name):
    value = re.search(rf"^const {name} (?:=|:=) (.*?)(?=\n(?:const |#|\n))", RULES, re.M | re.S)[1]
    return ast.literal_eval(value.replace("REPLAY", "-1").strip())


def reel_audit():
    symbols = len(table("REEL_ACTORS"))
    lines = table("LINES")
    assert len({tuple(sorted(line)) for line in lines}) == len(lines)
    counts = Counter(sum(grid[a] == grid[b] == grid[c] for a, b, c in lines)
                     for grid in product(range(symbols), repeat=9))
    returns = table("REEL_MULTIPLIERS")
    boards = symbols ** 9
    print("Reels boards by line count:", sorted(counts.items()))
    print("Reels RTP:", percent(Fraction(sum(n * returns[k] for k, n in counts.items()), boards)))


def percent(value):
    return f"{float(value) * 100:.6f}%"


def fruit_audit(boosted):
    track = table("TRACK")
    draw_cells = table("DRAW_CELLS")
    specials = table("SPECIAL_LAMPS")
    conditional = table("TEST_SPECIAL_ODDS")
    assert set(draw_cells) == {i for i, tile in enumerate(track) if tile[0] == -1}
    assert all(len(set(lamps)) == len(lamps) for lamps in specials.values())
    big = [i for i, tile in enumerate(track) if tile[1] > table("SMALL_MULTIPLIER")]
    weights = [weight * (table("TEST_DRAW_LAMP_WEIGHT") if actor == -1 else
                         table("TEST_TOP_LAMP_WEIGHT") if actor == 0 else 1)
               if boosted else weight for actor, _, weight in track]
    expected = {}

    def add(branch, lamps, probability, multiplier=1):
        values = expected.setdefault(branch, [Fraction(0) for _ in table("FRUIT_ACTORS")])
        for lamp in lamps:
            actor, payout, _ = track[lamp]
            if actor != -1:
                values[actor] += probability * payout * multiplier

    for stop, weight in enumerate(weights):
        chance = Fraction(weight, sum(weights))
        if stop not in draw_cells:
            add("normal", [stop], chance)
            continue
        for lamp in big:
            add("large_lamp", [lamp], chance * Fraction(100 - sum(conditional.values()), 100 * len(big)))
        for name, lamps in specials.items():
            add(name, lamps, chance * Fraction(conditional[name], 100), 2 if name == "super" else 1)
        for length in range(1, len(track) + 1):
            lamps = [(stop + offset) % len(track) for offset in range(1, length + 1)]
            add("train", lamps, chance * Fraction(conditional["train"], 100 * len(track)))

    print("Fruit main stop weights:", sum(weights), "draw probability:",
          percent(Fraction(sum(weights[i] for i in draw_cells), sum(weights))))
    names = table("FRUIT_LABELS")
    for name, value in zip(names, map(sum, zip(*expected.values()))):
        print(f"  {name}: {percent(value)}")
    print("  Equal-stake contributions:", {key: percent(sum(values) / len(names))
                                        for key, values in expected.items()})
    print("  Equal-stake total:", percent(sum(map(sum, expected.values())) / len(names)))


if __name__ == "__main__":
    reel_audit()
    print("Fruit with production boosts")
    fruit_audit(boosted=True)
    print("Fruit without boosts (diagnostic only)")
    fruit_audit(boosted=False)
