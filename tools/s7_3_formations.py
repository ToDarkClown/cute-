"""Compile authored formation timings into a fixed 20 Hz campaign schedule."""
from math import ceil

from campaign_s7 import GAME, read


PROFILES = {
    "patrol": (4, 1.0),
    "swarm": (3, 0.62),
    "rush": (4, 0.82),
    "armor": (7, 1.14),
    "support": (5, 0.94),
    "offset": (5, 1.0),
    "concentrated": (5, 0.87),
    "escort": (5, 0.94),
    "elite": (6, 1.04),
    "boss": (7, 1.06),
}
LEGACY_PROFILES = {
    "probe": "patrol", "recovery": "patrol", "converge": "offset",
    "burrow": "offset", "finale": "concentrated",
}
HEAVY = {"shell_slime", "shell_thrower", "brass_beetle"}


def enemy_speeds():
    data = GAME / "data"
    speeds = {row["id"]: row["speed"] for row in read(data / "s5_balance_v2.json")["enemies"]}
    speeds.update({key: row["speed"] for key, row in read(data / "s5_battle_support.json")["enemies"].items()})
    speeds["shell_thrower"] = read(data / "s5_shell_thrower.json")["enemy"]["speed"]
    speeds["chestnut_slinger"] = read(data / "s7_chestnut_slinger.json")["enemy"]["speed"]
    return speeds


def footprint(spawn):
    if spawn.get("boss"):
        return 52
    if spawn["enemy"] in HEAVY:
        return 43
    return 36 if spawn.get("elite") else 31


def entry_distance(row, length):
    return round(row.get("ambush_progress", 0.0) * length, 3)


def lane_lengths(level):
    return [56 * sum(abs(a[0] - b[0]) + abs(a[1] - b[1]) for a, b in zip(path, path[1:]))
            for path in level["recipe"]["variants"][0]["paths"]]


def compile_formation(level, speeds=None):
    """Freeze the spacing before the stage is shipped, including ambush warning times."""
    speeds = enemy_speeds() if speeds is None else speeds
    lengths = lane_lengths(level)
    for wave in level["waves"]:
        profile = wave.get("formation", wave.get("profile", "patrol"))
        profile = LEGACY_PROFILES.get(profile, profile)
        buffer_px, density = PROFILES[profile]
        last_by_lane = {}
        for row in wave["spawns"]:
            lane = row["lane"]
            position = entry_distance(row, lengths[lane])
            tick = row["at_tick"]
            # Entrance and each ambush site are independent. A nearby site
            # shares a clock regardless of its exact fractional progress.
            nearby = last_by_lane.setdefault(lane, {})
            for old_position, previous in nearby.items():
                separation = abs(position - old_position)
                gap = density * (footprint(row) + footprint(previous)) / 2 + buffer_px
                if separation < gap:
                    distance = gap - separation if position <= old_position else gap + separation
                    tick = max(tick, previous["at_tick"] + ceil(distance * 20 / speeds[previous["enemy"]]))
            row["at_tick"] = tick
            nearby[position] = row
        wave["formation"] = profile
        wave["spawns"].sort(key=lambda row: row["at_tick"])
        if wave["spawns"][-1]["at_tick"] > 3600:
            raise ValueError(f"{level['id']} wave {wave['wave']}: spaced queue exceeds 180 seconds")
    level["formation_revision"] = 1


def spacing_summary(level, speeds=None):
    """Scheduled center distances at entry with free movement. Live overlap is measured separately."""
    speeds = enemy_speeds() if speeds is None else speeds
    lengths = lane_lengths(level)
    opportunities, close, coincident, footprint_overlap = 0, 0, 0, 0
    gaps = []
    for wave in level["waves"]:
        last_by_site = {}
        for row in wave["spawns"]:
            site = row["lane"], entry_distance(row, lengths[row["lane"]])
            previous = last_by_site.get(site)
            if previous is not None:
                opportunities += 1
                distance = (row["at_tick"] - previous["at_tick"]) * speeds[previous["enemy"]] / 20.0
                gaps.append(distance)
                close += distance < 20
                coincident += distance == 0
                footprint_overlap += distance < (footprint(row) + footprint(previous)) / 2
            last_by_site[site] = row
    return {"pairs": opportunities, "below_20_px": close, "same_position_and_tick": coincident,
            "within_footprint_px": footprint_overlap,
            "min_gap_px": min(gaps, default=None),
            "wave_last_spawn_ticks": [wave["spawns"][-1]["at_tick"] for wave in level["waves"]]}
