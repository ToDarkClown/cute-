"""Exact Economy V3.2 audit. Reads the same JSON as the Godot rules."""

import argparse
import csv
import json
from collections import Counter, defaultdict
from fractions import Fraction
from itertools import product
from math import lcm, perm, sqrt
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONFIG = ROOT / "game/data/economy_v3.json"
EXPECTED_LINES = (7302, 8472, 3036, 648, 150, 48, 24, 0, 3)


def stats(pmf, cost):
    assert sum(pmf.values()) == 1
    mean = sum(p * payout for payout, p in pmf.items())
    variance = sum(p * (payout - mean) ** 2 for payout, p in pmf.items())
    return {
        "stake": cost, "gross_rate": float(mean / cost), "expected_net": float(mean - cost),
        "stddev": sqrt(variance), "profit": float(sum(p for v, p in pmf.items() if v > cost)),
        "even": float(pmf.get(cost, 0)), "loss": float(sum(p for v, p in pmf.items() if v < cost)),
        "max_loss": max(0, cost - min(pmf)), "min_payout": min(pmf), "max_payout": max(pmf),
    }


def reels_audit(reels, stakes):
    lines = reels["lines"]
    assert {tuple(sorted(line)) for line in lines} == {
        (0, 1, 2), (3, 4, 5), (6, 7, 8), (0, 3, 6), (1, 4, 7), (2, 5, 8), (0, 4, 8), (2, 4, 6)
    } and len(lines) == 8
    assert len(set(reels["actors"])) == 3
    counts = Counter(sum(grid[a] == grid[b] == grid[c] for a, b, c in lines)
                     for grid in product(range(len(reels["actors"])), repeat=9))
    assert tuple(counts[i] for i in range(9)) == EXPECTED_LINES
    factors = [Fraction(x, reels["payout_denominator"]) for x in reels["payout_numerators"]]
    assert len(factors) == 9 and factors[7] == 0
    total = sum(counts.values())
    rtp = sum(counts[i] * factor for i, factor in enumerate(factors)) / total
    assert Fraction(96, 100) <= rtp <= Fraction(98, 100)
    details = {}
    for stake in stakes:
        pmf = defaultdict(Fraction)
        for i, count in counts.items():
            payout = stake * factors[i]
            assert payout.denominator == 1
            pmf[int(payout)] += Fraction(count, total)
        details[stake] = stats(pmf, stake)
    return {"board_count": total, "line_counts": EXPECTED_LINES, "factors": list(map(str, factors)),
            "rtp_exact": str(rtp), "by_stake": details}


def fruit_outcomes(fruit):
    track = fruit["track"]
    draws = [i for i, (actor, _, _) in enumerate(track) if actor == -1]
    assert len(track) == 24 and len(draws) == 2
    assert len(set(fruit["actors"])) == len(fruit["labels"]) == 8
    assert all(-1 <= a < 8 and (m == 0 if a == -1 else m > 0) and w > 0 for a, m, w in track)
    total = sum(w for _, _, w in track)
    large = [i for i, (_, multiplier, _) in enumerate(track) if multiplier >= fruit["large_lamp_min"]]
    branches = fruit["branches"]
    assert set(branches) == {"large_lamp", "train", "large_triple", "small_triple", "super"}
    assert all(weight > 0 for weight in branches.values())
    branch_total = sum(branches.values())
    low, high = fruit["train_lengths"]
    assert 1 <= low <= high <= len(track)
    super_lamps = fruit["special_lamps"]["super"]
    assert sorted(track[i][0] for i in super_lamps) == list(range(8))
    assert all(track[i][1] == max(m for a, m, _ in track if a == track[i][0]) for i in super_lamps)
    assert all(len(fruit["special_lamps"][name]) == 3 for name in ("large_triple", "small_triple"))
    outcomes = []

    def add(branch, lamps, probability, factor=1):
        assert len(set(lamps)) == len(lamps)
        assert branch == "train" or all(lamp not in draws for lamp in lamps)
        vector = [0] * 8
        for lamp in lamps:
            actor, multiplier, _ = track[lamp]
            if actor != -1:
                vector[actor] += factor * multiplier
        outcomes.append((branch, tuple(vector), probability))

    for stop, (_, _, weight) in enumerate(track):
        p = Fraction(weight, total)
        if stop not in draws:
            add("normal", [stop], p)
            continue
        for branch, weight in branches.items():
            q = p * Fraction(weight, branch_total)
            if branch == "large_lamp":
                for lamp in large:
                    add(branch, [lamp], q / len(large))
            elif branch == "train":
                for length in range(low, high + 1):
                    lamps = [(stop + offset) % len(track) for offset in range(1, length + 1)]
                    add(branch, lamps, q / (high - low + 1))
            else:
                add(branch, fruit["special_lamps"][branch], q, fruit["super_factor"] if branch == "super" else 1)
    assert sum(p for _, _, p in outcomes) == 1
    return outcomes, total, draws, large


def fruit_audit(fruit, stakes, csv_path):
    outcomes, total, draws, large = fruit_outcomes(fruit)
    contributions = defaultdict(lambda: [Fraction(0)] * 8)
    branch_chances = defaultdict(Fraction)
    vectors = defaultdict(Fraction)
    for branch, vector, probability in outcomes:
        branch_chances[branch] += probability
        vectors[vector] += probability
        for role, factor in enumerate(vector):
            contributions[branch][role] += factor * probability
    role_rtp = [sum(column) for column in zip(*contributions.values())]
    assert all(Fraction(96, 100) <= rtp <= Fraction(98, 100) for rtp in role_rtp)
    mass = lcm(*(p.denominator for p in vectors.values()))
    outcomes = [(vector, int(p * mass)) for vector, p in vectors.items()]

    def distribution(bets):
        result = Counter()
        for vector, weight in outcomes:
            payout = sum(b * multiplier for b, multiplier in zip(bets, vector))
            result[payout] += weight
        return {value: Fraction(weight, mass) for value, weight in result.items()}

    labels = fruit["labels"]
    full = stats(distribution([max(stakes)] * 8), max(stakes) * 8)
    examples = {"equal_min": stats(distribution([min(stakes)] * 8), min(stakes) * 8), "equal_max": full}
    for i, label in enumerate(labels):
        bet = [0] * 8
        bet[i] = min(stakes)
        examples[label] = stats(distribution(bet), min(stakes))
    # Expected payout is linear in wagers. Integer arithmetic checks every
    # permitted vector without repeatedly deriving its outcome distribution.
    rtp_denominator = lcm(*(value.denominator for value in role_rtp))
    rtp_numerators = [int(value * rtp_denominator) for value in role_rtp]
    writer_file = csv_path.open("w", newline="", encoding="utf-8-sig") if csv_path else None
    count = 0
    try:
        if writer_file:
            writer = csv.DictWriter(writer_file, [*labels, *full])
            writer.writeheader()
        for bets in product([0, *stakes], repeat=8):
            cost = sum(bets)
            if cost == 0:
                continue
            numerator = sum(b * n for b, n in zip(bets, rtp_numerators))
            assert 96 * cost * rtp_denominator <= 100 * numerator <= 98 * cost * rtp_denominator
            count += 1
            if writer_file:
                writer.writerow(dict(zip(labels, bets)) | stats(distribution(bets), cost))
    finally:
        if writer_file:
            writer_file.close()
    return {
        "total_weight": total, "draw_cells": draws, "large_lamps": large,
        "lottery_probability": float(sum(branch_chances.values()) - branch_chances["normal"]),
        "rtp_by_role": dict(zip(labels, map(float, role_rtp))),
        "rtp_by_role_exact": dict(zip(labels, map(str, role_rtp))),
        "branches": {branch: {"probability": float(branch_chances[branch]),
                              "equal_stake_contribution": float(sum(column) / len(labels)),
                              "role_contributions": dict(zip(labels, map(float, column)))}
                     for branch, column in contributions.items()},
        "combinations_checked": count, "examples": examples,
        "max_loss_any_wager": max(stakes) * max(vector.count(0) for vector in vectors),
        "max_payout_any_wager": full["max_payout"],
    }


def card_stars(weights, card_count, floor, pity):
    base = defaultdict(Fraction)
    forced = defaultdict(Fraction)
    total = sum(weights)
    top_star = len(weights)
    for stars in product(range(1, top_star + 1), repeat=card_count):
        p = Fraction(1)
        for tier in stars:
            p *= Fraction(weights[tier - 1], total)
        if all(tier == 1 for tier in stars):
            # The upgraded position is exchangeable after sorting.
            stars = (*stars[:-1], floor)
        pattern = tuple(sorted(stars))
        base[pattern] += p
        if top_star not in pattern:
            for i in range(card_count):
                altered = list(pattern)
                altered[i] = top_star
                forced[tuple(sorted(altered))] += p / card_count
    no_five = sum(p for stars, p in base.items() if top_star not in stars)
    natural = 1 - no_five
    renewal = sum(no_five ** i for i in range(pity))
    boundary = no_five ** (pity - 1) / renewal
    stationary = defaultdict(Fraction)
    for stars, p in base.items():
        stationary[stars] += p if top_star in stars else p * (1 - boundary)
    for stars, p in forced.items():
        stationary[stars] += p * boundary
    assert sum(stationary.values()) == 1
    return base, stationary, natural, boundary * no_five


def pack_pmf(stars_pmf, pay, n_roles, n_seen, ratio):
    pmf = defaultdict(Fraction)
    n, d = ratio
    for stars, probability in stars_pmf.items():
        repeats = [pay[s - 1] for s in stars]
        premiums = [(n * v + d - 1) // d - v for v in repeats]
        for fresh in product((False, True), repeat=len(stars)):
            k = sum(fresh)
            # Representative collectors own all stars for the same n_seen
            # roles. Distinct roles are sampled without replacement.
            ways = perm(n_roles - n_seen, k) * perm(n_seen, len(stars) - k)
            if ways:
                payout = sum(repeats) + sum(v for v, flag in zip(premiums, fresh) if flag)
                pmf[payout] += probability * Fraction(ways, perm(n_roles, len(stars)))
    return pmf


def packs_audit(config, catalog_size):
    rules = config["card_rules"]
    card_count = rules["cards_per_pack"]
    page_count = (catalog_size + rules["page_size"] - 1) // rules["page_size"]
    pages = {star: {"pages": page_count, "reward_per_page": star * int(config["card_page_per_star"])}
             for star in range(1, 6)}
    results = {}
    for style, pack in config["packs"].items():
        weights = pack["weights"]
        assert len(weights) == len(pack["pay"]) == 5 and sum(weights) == 1000
        natural_pmf, stars_pmf, natural, forced = card_stars(weights, card_count, rules["floor_star"], pack["pity"])
        assert set(stars_pmf) and all(max(stars) >= rules["floor_star"] for stars in stars_pmf)
        assert natural == 1 - Fraction(sum(weights) - weights[-1], sum(weights)) ** card_count
        cost, pay = pack["price"], pack["pay"]
        coverages = [0, catalog_size // 4, catalog_size // 2, 3 * catalog_size // 4, catalog_size]
        details = {seen: stats(pack_pmf(stars_pmf, pay, catalog_size, seen, rules["first_copy"]), cost)
                   for seen in coverages}
        first_no_pity = stats(pack_pmf(natural_pmf, pay, catalog_size, 0, rules["first_copy"]), cost)
        bare_no_pity = stats(pack_pmf(natural_pmf, pay, catalog_size, catalog_size, rules["first_copy"]), cost)
        results[style] = {
            "base_star_probability": [v / sum(weights) for v in weights],
            "natural_five_probability": float(natural), "forced_five_probability": float(forced),
            "long_run_five_probability": float(natural + forced), "pity_limit": pack["pity"],
            "no_pity_duplicate": bare_no_pity, "first_pack": first_no_pity,
            "first_pack_collection_premium": first_no_pity["expected_net"] - bare_no_pity["expected_net"],
            "coverage_by_complete_roles": details, "duplicate": details[catalog_size],
            "page_reward_probability_one_missing_cell": {
                star: float(sum(p * Fraction(stars.count(star), catalog_size) for stars, p in stars_pmf.items()))
                for star in range(1, 6)
            },
        }
    return {"catalog_size": catalog_size, "pages_by_star": pages,
            "full_catalog_page_rewards": sum(row["pages"] * row["reward_per_page"] for row in pages.values()),
            "by_pack": results}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--json", type=Path, help="Write all summary statistics")
    parser.add_argument("--fruit-csv", type=Path, help="Write the complete legal wager distribution")
    args = parser.parse_args()
    config = json.loads(CONFIG.read_text(encoding="utf-8"))
    cabinets = config["cabinets"]
    tuning = json.loads((ROOT / "game/data/s5_balance_v2.json").read_text(encoding="utf-8"))
    catalog_size = sum(not row.get("spawn_only", False) for key in ("guardians", "enemies") for row in tuning[key])
    data = {
        "reels": reels_audit(cabinets["reels"], cabinets["stakes"]),
        "fruit": fruit_audit(cabinets["fruit"], cabinets["stakes"], args.fruit_csv),
        "packs": packs_audit(config, catalog_size),
    }
    result = json.dumps(data, ensure_ascii=False, indent=2) + "\n"
    if args.json:
        args.json.write_text(result, encoding="utf-8")
    else:
        print(result, end="")


if __name__ == "__main__":
    main()
