"""Exact Fruit V4 expectations from the live configuration."""
import argparse
import json
import math
import random
import statistics
from copy import deepcopy
from collections import defaultdict
from fractions import Fraction as F
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONFIG = ROOT / "game/data/fruit_v4.json"


def weighted(items):
    items = list(items)
    denominator = sum(weight for _, weight in items)
    return [(item, F(weight, denominator)) for item, weight in items if weight]


class Audit:
    def __init__(self, data):
        self.data = data
        self.track = data["track"]
        self.awards = data["awards"]
        self.eligible = [i for i, (actor, _, _) in enumerate(self.track) if actor >= 0]
        self.bonus = [i for i in range(len(self.track)) if i not in self.eligible]
        self.by_actor = [[i for i in self.eligible if self.track[i][0] == actor] for actor in range(8)]
        self.scale = data["ratio_scale"]
        self.low = F(data["low_weight"], self.scale)
        self.side = F(data["side_extra_weight"], self.scale)

    def select(self, max_level=5, exclude=""):
        groups = {
            level: weighted((id, item["weight"]) for id, item in self.awards.items()
                            if item["level"] == level and id != exclude)
            for level in range(1, max_level + 1)
        }
        for level, p in weighted((level, self.data["level_weights"][level - 1])
                                 for level, group in groups.items() if group):
            for id, q in groups[level]:
                yield id, p * q

    def crossing(self, stop, length):
        return [(stop + step) % len(self.track) for step in range(1, length + 1)]

    def sample_pools(self, item):
        pool = self.eligible if item["pool"] == "eligible" else self.data[item["pool"]]
        if item["pool"] == "small":
            return [(pool, F(1))]
        low = [i for i in self.data["low"] if i in pool]
        return [(pool, 1 - self.low), (low, self.low)]

    def lamp_marginals(self, id, stop):
        item = self.awards[id]
        kind = item["kind"]
        if kind == "sample":
            for pool, probability in self.sample_pools(item):
                for i in pool:
                    yield i, probability * F(item["count"], len(pool))
        if kind == "fixed":
            yield from ((i, F(1)) for i in item["cells"])
        if kind in ("actors", "sides"):
            pools = self.by_actor if kind == "actors" else self.data["sides"]
            for pool in pools:
                yield from ((i, F(1, len(pool))) for i in pool)
        if kind in ("minimum", "maximum"):
            choose = min if kind == "minimum" else max
            for pool in self.by_actor:
                yield choose(pool, key=lambda i: self.track[i][1]), F(2 if kind == "maximum" else 1)
        if kind in ("train", "full"):
            lo, hi = self.data["train_lengths"] if kind == "train" else [len(self.track)] * 2
            for count in range(lo, hi + 1):
                yield from ((i, F(1, hi - lo + 1)) for i in self.crossing(stop, count))

    def event_marginals(self, id):
        yield id, F(1), 1
        kind = self.awards[id]["kind"]
        if kind in ("double", "chain", "extra"):
            for first, p in self.select(3):
                yield first, p, 2 if kind == "double" else 1
                if kind != "double":
                    for second, q in self.select(3, first if kind == "chain" else ""):
                        yield second, p * q, 1

    def stop_moment(self, stop):
        actor, multiplier, _ = self.track[stop]
        returns = [F(0)] * len(self.by_actor)
        rates = defaultdict(F)
        if stop == self.data["center_chicken"]:
            distribution = [("chicken_super", F(1))]
        elif stop in self.bonus:
            distribution = self.select()
        else:
            returns[actor] += multiplier
            distribution = [(id, p * self.side) for id, p in self.select(3)] if stop in self.data["side_chickens"] else []
        for id, probability in distribution:
            for event, count, factor in self.event_marginals(id):
                rates[event] += probability * count
                for lamp, marginal in self.lamp_marginals(event, stop):
                    owner, fixed, _ = self.track[lamp]
                    if owner >= 0:
                        returns[owner] += probability * count * marginal * fixed * factor
        return returns, rates

    def exact(self):
        rates = defaultdict(F)
        coefficients = [F(0)] * len(self.by_actor)
        bonus_frequency = F(0)
        for stop, weight in weighted((i, tile[2]) for i, tile in enumerate(self.track)):
            returns, triggered = self.stop_moment(stop)
            for actor, value in enumerate(returns):
                coefficients[actor] += value * weight
            for id, value in triggered.items():
                rates[id] += value * weight
            if stop in self.bonus:
                bonus_frequency += weight
        return coefficients, rates, bonus_frequency

    def presence(self, event_rates, bonus_frequency):
        # Only the independently drawn extra award can contain the same ID twice.
        result = dict(event_rates)
        extra = dict(self.select())["extra_award"] * bonus_frequency
        for id, probability in self.select(3):
            result[id] -= extra * probability ** 2
        return result

    def pool_return(self, hit):
        """Geometric inter-hit waiting time, with the top state holding until reset."""
        pool = self.data["jackpot"]
        target = pool["max"] - pool["seed"]
        cap = (target + pool["increment"] - 1) // pool["increment"]
        q = 1 - float(hit)
        expected = pool["seed"] + sum(q ** n * min(pool["increment"], target - (n - 1) * pool["increment"])
                                      for n in range(1, cap + 1))
        return expected * float(hit), expected



STRATEGIES = {
    **{f"solo_{i}": [100 if j == i else 0 for j in range(8)] for i in range(8)},
    "solo_max_chicken": [10000, 0, 0, 0, 0, 0, 0, 0],
    "double_equal": [100, 100, 0, 0, 0, 0, 0, 0],
    "double_unequal": [10000, 0, 0, 0, 0, 0, 100, 0],
    "triple_equal": [0, 0, 100, 100, 0, 100, 0, 0],
    "triple_unequal": [1000, 0, 0, 0, 500, 0, 0, 100],
    "all_min": [100] * 8,
    "all_unequal": [100, 200, 300, 400, 500, 600, 700, 800],
    "all_max": [10000] * 8,
}
PARITY_BETS = [100, 200, 0, 400, 500, 0, 700, 800]
BANDS = ["zero", "big_loss", "small_loss", "even", "small_win", "big_win", "tenfold"]


class XorShift32:
    def __init__(self, seed):
        self.state = seed

    def randrange(self, count):
        limit = 0xffffffff - 0xffffffff % count
        while True:
            value = self.state
            value = (value ^ (value << 13)) & 0xffffffff
            value ^= value >> 17
            self.state = (value ^ (value << 5)) & 0xffffffff
            if self.state <= limit:
                return self.state % count


class Sampler:
    def __init__(self, audit, random_index):
        self.audit = audit
        self.data = audit.data
        self.index = random_index
        self.awards = audit.awards
        self.track = audit.track
        self.stops = (list(range(len(self.track))), [tile[2] for tile in self.track])
        self.groups = {}
        for max_level in (3, 5):
            for excluded in [""] + [key for key in self.awards if self.awards[key]["level"] <= 3]:
                groups = {}
                for level in range(1, max_level + 1):
                    keys = [key for key, item in self.awards.items()
                            if item["level"] == level and item["weight"] and key != excluded]
                    if keys:
                        groups[level] = (keys, [self.awards[key]["weight"] for key in keys])
                self.groups[max_level, excluded] = (
                    (list(groups), [self.data["level_weights"][level - 1] for level in groups]),
                    groups,
                )
        self.paths = {}
        self.sample_pools = {}
        for key, item in self.awards.items():
            kind = item["kind"]
            if kind == "fixed":
                self.paths[key] = item["cells"]
            if kind in ("minimum", "maximum"):
                choose = min if kind == "minimum" else max
                self.paths[key] = [
                    choose(group, key=lambda lamp: self.track[lamp][1]) for group in audit.by_actor
                ]
            if kind == "sample":
                self.sample_pools[key] = [pool for pool, _ in audit.sample_pools(item)]

    def pick(self, keys, weights):
        roll = self.index(sum(weights))
        for key, weight in zip(keys, weights):
            roll -= weight
            if roll < 0:
                return key
        raise AssertionError("invalid weighted group")

    def select(self, max_level=5, exclude=""):
        levels, groups = self.groups[max_level, exclude]
        level = self.pick(*levels)
        return self.pick(*groups[level])

    def path(self, key, stop):
        item = self.awards[key]
        kind = item["kind"]
        if key in self.paths:
            return self.paths[key]
        if kind == "sample":
            pools = self.sample_pools[key]
            chosen = len(pools) > 1 and self.index(self.audit.scale) < self.data["low_weight"]
            available = pools[int(chosen)].copy()
            return [available.pop(self.index(len(available))) for _ in range(item["count"])]
        if kind in ("sides", "actors"):
            groups = self.data["sides"] if kind == "sides" else self.audit.by_actor
            return [group[self.index(len(group))] for group in groups]
        if kind == "train":
            lo, hi = self.data["train_lengths"]
            return self.audit.crossing(stop, lo + self.index(hi - lo + 1))
        if kind == "full":
            return self.audit.crossing(stop, len(self.track))
        return []

    def round(self, pool):
        stop = self.pick(*self.stops)
        key = ""
        base = None
        if stop == self.data["center_chicken"]:
            key = "chicken_super"
        elif stop in self.audit.bonus:
            key = self.select()
        else:
            base = stop
            if stop in self.data["side_chickens"] and self.index(self.audit.scale) < self.data["side_extra_weight"]:
                key = self.select(3)
        events = []
        if key:
            events.append((key, self.path(key, stop), 2 if key == "grand_slam" else 1))
            kind = self.awards[key]["kind"]
            if kind in ("double", "chain", "extra"):
                first = self.select(3)
                events.append((first, self.path(first, stop), 2 if kind == "double" else 1))
                if kind != "double":
                    second = self.select(3, first if kind == "chain" else "")
                    events.append((second, self.path(second, stop), 1))
        options = self.data["jackpot"]
        next_pool = options["seed"] if key == "jackpot" else min(options["max"], pool + options["increment"])
        return stop, base, events, next_pool

    def gross(self, path, factor, bets):
        value = 0
        for cell in path:
            actor, fixed, _ = self.track[cell]
            if actor >= 0:
                value += bets[actor] * fixed
        return value * factor


def parity(audit, seed, rounds):
    rng = XorShift32(seed)
    sampler = Sampler(audit, rng.randrange)
    pool = audit.data["jackpot"]["seed"]
    stops = [0] * 24
    counts = defaultdict(int)
    paid = signature = 0
    for _ in range(rounds):
        stop, base, events, next_pool = sampler.round(pool)
        stops[stop] += 1
        amounts = [pool if key == "jackpot" else sampler.gross(path, factor, PARITY_BETS)
                   for key, path, factor in events]
        payout = sum(amounts) + (sampler.gross([base], 1, PARITY_BETS) if base is not None else 0)
        pool = next_pool
        paid += payout
        signature = (signature * 131 + stop + payout + pool) % 2147483647
        for (key, path, _), amount in zip(events, amounts):
            counts[key] += 1
            signature = (signature * 131 + audit.awards[key]["number"] + amount) % 2147483647
            for cell in path:
                signature = (signature * 131 + cell) % 2147483647
    return {"rounds": rounds, "seed": seed, "paid": paid, "rng": rng.state, "pool": pool,
            "counts": dict(counts), "stops": stops, "signature": signature}


def band(paid, stake):
    if paid == 0:
        return 0
    if 2 * paid < stake:
        return 1
    if paid < stake:
        return 2
    if paid == stake:
        return 3
    if paid < 2 * stake:
        return 4
    return 5 if paid < 10 * stake else 6


def simulation(audit, rounds, seed):
    groups = list(STRATEGIES.values())
    result = [{"bands": [0] * len(BANDS), "batches": [], "max_paid_observed": 0} for _ in groups]
    rng = random.Random(seed)
    sampler = Sampler(audit, rng.randrange)
    options = audit.data["jackpot"]
    pool = options["seed"]
    # Discard the transient from starting at the base jackpot. CI uses 20
    # contiguous batches so the cap/reset correlations remain within batches.
    for _ in range(50000):
        _, _, _, pool = sampler.round(pool)
    batch_size = rounds // 20
    stakes = [sum(bets) for bets in groups]
    for _ in range(20):
        totals = [0] * len(groups)
        for _ in range(batch_size):
            _, base, events, next_pool = sampler.round(pool)
            event_cells = [0] * 8
            direct = 0
            if base is not None:
                actor, fixed, _ = audit.track[base]
                event_cells[actor] += fixed
            for key, path, factor in events:
                if key == "jackpot":
                    direct = pool
                for cell in path:
                    actor, fixed, _ = audit.track[cell]
                    if actor >= 0:
                        event_cells[actor] += fixed * factor
            pool = next_pool
            vector = [(actor, value) for actor, value in enumerate(event_cells) if value]
            for i, bets in enumerate(groups):
                paid = direct + sum(bets[actor] * factor for actor, factor in vector)
                totals[i] += paid
                row = result[i]
                row["bands"][band(paid, stakes[i])] += 1
                row["max_paid_observed"] = max(row["max_paid_observed"], paid)
        for row, payout, stake in zip(result, totals, stakes):
            row["batches"].append(payout / (stake * batch_size))
    for row in result:
        samples = row.pop("batches")
        row["simulated_rtp"] = statistics.mean(samples)
        row["ci95_half_width"] = 2.093 * statistics.stdev(samples) / math.sqrt(len(samples))
        row["bands"] = dict(zip(BANDS, (value / rounds for value in row["bands"])))
    return dict(zip(STRATEGIES, result))


def strategy_results(audit, coefficients, pool_return, sampled):
    strategies = {}
    for key, bets in STRATEGIES.items():
        stake = sum(bets)
        maximum = max(audit.data["jackpot"]["max"], 2 * sum(bets[actor] * fixed
                      for actor, fixed, _ in audit.track if actor >= 0))
        paid = sum(float(x) * bet for x, bet in zip(coefficients, bets)) + pool_return
        strategies[key] = {"bets": bets, "stake": stake, "rtp": paid / stake,
                           "expected_net": paid - stake, "maximum_paid": maximum,
                           "net_per_minute": {seconds: (paid - stake) * 60 / seconds for seconds in (5, 8, 12)},
                           **sampled.get(key, {})}
    return strategies

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--samples", type=int, default=0, help="Number of simulated paid rounds, multiple of 20")
    parser.add_argument("--seed", type=int, default=120126)
    parser.add_argument("--godot-report", type=Path)
    args = parser.parse_args()
    if args.samples and (args.samples < 20 or args.samples % 20):
        parser.error("--samples must be a non-negative multiple of 20")
    audit = Audit(json.loads(CONFIG.read_text(encoding="utf-8")))
    coefs, rates, bonus = audit.exact()
    pool_return, expected_pool = audit.pool_return(rates["jackpot"])
    output = {"bonus_frequency": float(bonus), "actor_returns": [float(x) for x in coefs],
              "event_rates": {id: float(rates[id]) for id in audit.awards},
              "pool_gold_per_round": pool_return, "pool_mean_win": expected_pool}
    side_frequency = sum(audit.track[i][2] for i in audit.data["side_chickens"]) / sum(t[2] for t in audit.track)
    output["any_award_frequency"] = float(bonus) + side_frequency * float(audit.side) + float(rates["chicken_super"])
    output["award_round_probability"] = {key: float(value) for key, value in audit.presence(rates, bonus).items()}
    baseline_config = deepcopy(audit.data)
    baseline_config["low_weight"] = 2000
    baseline_config["level_weights"] = [6400, 2400, 1000, 180, 20]
    baseline = Audit(baseline_config)
    baseline_stops = [baseline.stop_moment(stop)[0] for stop in audit.bonus]
    output["initial_25_lower_bound_by_actor"] = [
        float(F(1, 4) * min(row[actor] for row in baseline_stops))
        for actor in range(len(audit.by_actor))
    ]
    output["initial_25_equal_bonus_actor_only"] = [
        float(F(1, 8) * sum(row[actor] for row in baseline_stops))
        for actor in range(len(audit.by_actor))
    ]
    output["level_direct_on_bonus"] = [weight / sum(audit.data["level_weights"]) for weight in audit.data["level_weights"]]
    output["direct_on_bonus"] = {key: float(prob) for key, prob in audit.select()}
    output["simulation"] = {"rounds": args.samples, "seed": args.seed, "batches": 20, "warmup": 50000} if args.samples else None
    sampled = simulation(audit, args.samples, args.seed) if args.samples else {}
    output["strategies"] = strategy_results(audit, coefs, pool_return, sampled)
    if args.godot_report:
        reference = json.loads(args.godot_report.read_text(encoding="utf-8"))
        if reference["failures"]:
            raise SystemExit("Godot test has failures")
        engine = reference["parity"]
        expected = parity(audit, engine["seed"], engine["rounds"])
        if expected != engine:
            raise SystemExit(f"Godot parity failed: {expected!r} != {engine!r}")
        output["godot_parity"] = engine
    serialized = json.dumps(output, ensure_ascii=False, indent=2)
    if args.output:
        args.output.write_text(serialized + "\n", encoding="utf-8")
    print(serialized)


if __name__ == "__main__":
    main()
