"""Build and revise the 100 editable campaign maps."""
import argparse
import copy
import json
import random
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TARGET = ROOT / 'game/data/campaign100'


def expand(path):
    result = []
    for a, b in zip(path, path[1:]):
        assert a[0] == b[0] or a[1] == b[1]
        distance = abs(a[0]-b[0]) + abs(a[1]-b[1])
        dx, dy = (b[0] > a[0])-(b[0] < a[0]), (b[1] > a[1])-(b[1] < a[1])
        result.extend((a[0]+dx*i, a[1]+dy*i) for i in range(distance))
    result.append(tuple(path[-1]))
    return result


# Each chapter has a defense concept. The ten layouts shift where that
# decision happens, how far apart the fronts are, and where the final bend sits.
CHAPTER_PLANS = [
    ("双路入田", 5, 9, 3, 0, 0),
    ("前沿合守", 4, 7, 4, 0, 0),
    ("长短分路", 4, 10, 1, 0, 0),
    ("田埂回防", 5, 8, 3, 1, 0),
    ("双线会师", 4, 9, 4, 0, 0),
    ("前弱后强", 3, 7, 3, 1, 0),
    ("纵深两线", 5, 11, 4, 0, 1),
    ("分口合守", 4, 9, 3, 1, 0),
    ("错位火力", 5, 11, 3, 0, 1),
    ("分守与收口", 3, 8, 4, 1, 1),
]
DEFENSE_NOTES = [
    "先在两条入口路段各放一个守卫，合流后留一个守位补漏。",
    "两路较早合流。在弯道旁布置射程较大的守卫，可以覆盖来路和合流段。",
    "一条路线更快接近仓库。先拦短路，长路可以留给合流守卫处理。",
    "两路合流后还有一处回弯，可在弯内同时覆盖前后两段。",
    "两条近路先合并，另一条要单独拦截，直到靠近仓库才会会合。",
    "前沿守位适合拖慢来敌，合流后可在长回弯里集中输出。",
    "两股来敌较晚会合。先分守两线，在仓库前保留补漏火力。",
    "四个入口先收成两股，再汇入回弯。可分段削弱来敌。",
    "两股来路的防区相距较远，先看哪一侧更缺火力。",
    "四个入口分两侧推进，漏过去的敌人还会经过共同的末段弯道。",
]
# Bend shifts, convergence shifts, upper and lower branch spacing, mirror.
LAYOUTS = [
    (0, 0, 0, 0, False), (-1, 1, 0, 1, True), (1, 0, 1, 0, False),
    (0, -1, 1, 0, True), (-1, 0, 1, 1, False), (1, 1, 0, 0, True),
    (0, 1, 1, 1, False), (1, -1, 0, 1, True), (-1, -1, 0, 1, False),
    (0, 0, 1, 1, True),
]


def polyline(points):
    path = []
    for p in points:
        if path and p == path[-1]:
            continue
        if len(path) >= 2:
            a, b = path[-2:]
            if (a[0] == b[0] == p[0] or a[1] == b[1] == p[1]):
                path.pop()
        path.append(p)
    return path


def squared(a, b):
    return (a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2


def guard_positions(lanes, roads, merge):
    # Put an independent frontline on each branch, then divide the remaining
    # pads between shared coverage, ranged back-up and a final line of defense.
    candidates = [
        (x, y) for x in range(1, 13) for y in range(8)
        if (x, y) not in roads and any(squared((x, y), q) == 1 for q in roads)
    ]
    pads = []
    for lane in lanes:
        early = lane[1:min(6, len(lane))]
        options = [p for p in candidates if p not in pads and any(squared(p, q) == 1 for q in early)]
        pads.append(max(options, key=lambda p: (
            min((squared(p, q) for q in pads), default=25), sum(squared(p, q) <= 3 for q in early), -p[0]
        )))
    highground = len(pads)
    for zone in [merge, 12, 6, 2, merge-2, 11, 4, 8, 12, 6, 10, 2]:
        if len(pads) == 12:
            break
        options = [p for p in candidates if p not in pads]
        pads.append(max(options, key=lambda p: (
            min(5, min(squared(p, q) for q in pads))*2
            + sum(squared(p, q) <= 7 for q in roads)*.45 - abs(p[0]-zone)*1.8
        )))
    return pads, highground


def facility_positions(lanes, pads, wetland, merge, split):
    # Give each route a real trigger point, favouring independent approaches.
    # Explore alternatives when an early and a rear slot would crowd each other.
    lane_sets = list(map(set, lanes))
    ranked = []
    for i, lane in enumerate(lanes):
        target = (merge-2 if i % 2 == 0 else merge+1) if not split else 6+i % 2*3
        options = [
            p for p in lane if 2 <= p[0] <= 11 and p not in wetland
            and min(squared(p, pad) for pad in pads) <= 3
        ]
        options.sort(key=lambda p: (
            abs(p[0]-target) + 2.8 * sum(p in other for j, other in enumerate(lane_sets) if i != j),
            -sum(squared(p, pad) <= 3 for pad in pads), p
        ))
        ranked.append(options)

    def choose(i, selected):
        if i == len(lanes):
            return selected
        for p in ranked[i]:
            if all(squared(p, q) >= 9 for q in selected):
                result = choose(i+1, selected+[p])
                if result:
                    return result
        return None

    result = choose(0, [])
    if result is None:
        raise ValueError("cannot place distinct supported facilities")
    return result


# The finale has a shared bend on each basket's approach. Across the middle
# strip, ranged guards can support either approach before they split again.
FINALE_PATHS = [
    [(0,0), (3,0), (3,1), (5,1), (5,3), (10,3), (10,0), (12,0), (12,2), (14,2)],
    [(0,4), (5,4), (5,6), (6,6), (6,7), (8,7), (8,4), (11,4), (11,7), (13,7), (13,5), (14,5)],
    [(0,3), (2,3), (2,1), (5,1), (5,3), (10,3), (10,0), (12,0), (12,2), (14,2)],
    [(0,7), (4,7), (4,6), (6,6), (6,7), (8,7), (8,4), (11,4), (11,7), (13,7), (13,5), (14,5)],
]


def geometry(number, goal):
    chapter, layout = divmod(number-1, 10)
    concept, bend, merge, trunk, sweep, stepped = CHAPTER_PLANS[chapter]
    dx, dm, upper_gap, lower_gap, mirror = LAYOUTS[layout]
    bend += dx
    merge += dm
    count = 2 if number <= 40 else 3 if number <= 70 else 4
    dual = goal == "dual"
    upper, lower = (1, 6) if not stepped else (2, 5)
    starts = [0, 7] if count == 2 else [0, 3 + upper_gap, 7] if count == 3 else [0, 2 + upper_gap, 5 - lower_gap, 7]
    if count == 2:
        starts = [upper_gap, 7-lower_gap]
    if dual:
        # Numbering alternates by protected basket, physical entries stay grouped.
        starts = [starts[i] for i in ([0, 1] if count == 2 else [0, 2, 1] if count == 3 else [0, 2, 1, 3])]
    finish = 4 if mirror else 3
    paths = []
    for lane, row in enumerate(starts):
        if dual:
            finish_row = 2 if lane % 2 == 0 else 5
            corridor = (1 if lane % 2 == 0 else 6)
            if count == 2:
                corridor = 3 if lane == 0 else 4
            join = (merge-1 if lane % 2 == 0 else min(12, merge+1))
            if lane >= 2:
                # Inner and outer approaches join their own basket's lane.
                x = max(2, bend-2) if lane == 2 else bend+1
            else:
                x = bend if lane == 0 else bend + 2
            points = [(0,row), (x,row), (x,corridor), (join,corridor),
                      (join,finish_row), (14,finish_row)]
        else:
            side = 0 if lane < (count+1)//2 else 1
            corridor = upper if side == 0 else lower
            if count == 2 and chapter < 2:
                corridor = (2 if layout > 2 else 1) if side == 0 else (5 if layout > 2 else 6)
            if not side and stepped:
                corridor = 1 if layout % 2 == 0 else 0
            if side and stepped:
                corridor = 6 if layout % 2 == 0 else 7
            x = bend + (0 if side == 0 else 1) + lane % 2
            x = min(x, merge-1)
            points = [(0,row), (x,row), (x,corridor), (merge,corridor), (merge,trunk)]
            if sweep:
                # A single exposed shared bend gives rear placements a second
                # firing window. Both branches follow the same direction here.
                sweep_row = 6 if chapter in (3, 7) else 1
                if mirror:
                    sweep_row = 7-sweep_row
                points += [(merge+1,trunk), (merge+1,sweep_row),
                           (13,sweep_row), (13,finish), (14,finish)]
            else:
                points += [(13,trunk), (13,finish), (14,finish)]
        paths.append(polyline(points))

    if number == 100 and dual:
        paths = FINALE_PATHS
    cells = [expand(p) for p in paths]
    assert all(len(lane) == len(set(lane)) for lane in cells), number
    directions = {(a, b) for lane in cells for a, b in zip(lane, lane[1:])}
    assert not any((b, a) in directions for a, b in directions), number
    roads = set().union(*map(set, cells))
    pads, highground = guard_positions(cells, roads, merge)
    # A wet patch just upstream of a supported bend slows the busy entrance.
    candidates = [p for p in cells[-1] if 3 <= p[0] <= 10]
    wetland = [max(candidates, key=lambda p: (
        sum(p in lane for lane in cells)*1.5 + sum(squared(p, q) <= 2 for q in pads)*.3 - abs(p[0]-merge)
    ))]
    facilities = facility_positions(cells, pads, wetland, merge, dual)
    return {
        "id": f"G{number:03d}_map", "name": "双筐分守" if dual else concept, "campaign": True,
        "variants": [{"id": "A", "paths": paths}], "pad_cells": pads,
        "highground_pad": highground, "wetland_cells": wetland, "facility_cells": facilities,
        "fertile_plot": number % 3,
    }


def generate():
    original = json.loads((ROOT / 'game/data/content.json').read_text('utf8'))
    chapters = ['小院起步', '竹间转角', '田埂交汇', '回折菜园', '三路来客', '桥头分防', '环田纵深', '四口守望', '交叉火线', '百夜萝卜田']
    shapes = ['双弯', '斜错', '回田', '合流', '错峰', '长折', '交汇', '穿田', '双筐', '守望']
    enemy_pools = [
        ['slime'], ['slime', 'armadillo'], ['slime', 'shell_slime', 'roller'],
        ['slime', 'armadillo', 'shell_slime', 'roller'],
        ['slime', 'shell_slime', 'roller', 'sprout_slime'],
        ['shell_slime', 'roller', 'sprout_slime', 'herb_snail', 'burrow_mole'],
    ]
    levels = []
    fingerprints = set()
    for number in range(1, 101):
        chapter = (number-1)//10
        base_number = min(number, 9)
        level = copy.deepcopy(original['levels'][base_number-1])
        goal = 'survive'
        if number >= 15 and number % 10 == 5:
            goal = 'harvest'
        if number >= 20 and number % 10 == 0:
            goal = 'dual'
        if number >= 30 and number % 10 == 7:
            goal = 'escort'
        recipe = geometry(number, goal)
        fingerprint = json.dumps(recipe['variants'][0]['paths'])
        assert fingerprint not in fingerprints, f'Repeated map {number}'
        fingerprints.add(fingerprint)
        lanes = len(recipe['variants'][0]['paths'])
        rng = random.Random(number+20261117)
        waves = []
        wave_count = 3 if number <= 4 else 4 if number <= 20 else 5 if number <= 60 else 6
        pool = enemy_pools[min(5, (number-1)//8)]
        for wave in range(wave_count):
            count = lanes*(1 if number <= 2 and wave == 0 else 2+min(3, chapter//3)) + wave
            spawns = []
            for index in range(count):
                lane = index % lanes
                spawns.append({'enemy': rng.choice(pool), 'lane': lane, 'at_tick': (index//lanes)*(110-min(50, chapter*5))})
            waves.append({'wave': wave+1, 'spawns': spawns})
        level.update({
            'id': f'G{number:03d}', 'name': f'{number:03d} · {shapes[(number-1)%10]}萝卜田',
            'chapter': chapter+1, 'chapter_name': chapters[chapter], 'stage': 'S5',
            'map': 'M01' if number <= 30 else 'M02' if number <= 65 else 'M03',
            'initial_food': 4 if number == 1 else 6 if number <= 4 else 8 if number <= 10 else 10 if number <= 40 else 14 if number <= 70 else 18,
            'team_cap': 4 if number <= 10 else 5 if number <= 40 else 6 if number <= 70 else 8,
            'hp_multiplier': round(1+chapter*.055, 3), 'granary_hp': 10,
            'waves': waves, 'goal': goal, 'route_pool': [recipe['id']], 'recipe': recipe,
            'unlock_after': None if number == 1 else f'G{number-1:03d}',
            'first_clear_unlocks': level['first_clear_unlocks'] if number <= 9 else [],
            'enabled_terrain': [] if number <= 10 else ['highground'] if number <= 20 else ['highground', 'wetland', 'fertile'],
            'teach': [], 'allow_gate_switch': False, 'note': defense_note(chapter, goal),
            'legacy_milestone': f'L{number:02d}' if number <= 9 else '',
        })
        levels.append(level)
    return levels


def defense_note(chapter, goal):
    if goal == "dual":
        return "两边各通向一只粮筐。根据各入口来敌分配守卫，两边都需要拦截火力。"
    return DEFENSE_NOTES[chapter]


def redesign(output):
    """Copy the archived route redesign into a separate review folder."""
    updates = {}
    seen = set()
    for path in sorted(TARGET.glob("g[0-9][0-9][0-9].json")):
        level = json.loads(path.read_text("utf8"))
        number = int(level["id"][1:])
        level["recipe"] = geometry(number, level["goal"])
        fingerprint = json.dumps(level["recipe"]["variants"][0]["paths"])
        if fingerprint in seen:
            raise ValueError(f"duplicate road network: {path}")
        seen.add(fingerprint)
        level["note"] = defense_note((number-1)//10, level["goal"])
        updates[path.name] = json.dumps(level, ensure_ascii=False, indent=2)+"\n"
    if len(updates) != 100:
        raise ValueError("expected 100 existing campaign maps")
    output.mkdir(parents=True, exist_ok=False)
    for name, payload in updates.items():
        (output / name).write_text(payload, "utf8")
    print(f"Copied 100 route revisions for review into {output}.")


def main():
    parser = argparse.ArgumentParser(description=__doc__, epilog="Use campaign_s7.py for new mainline content.")
    parser.add_argument("--redesign", type=Path, metavar="REVIEW_FOLDER",
                        help="write legacy route redesign copies into a new folder, preserving waves")
    options = parser.parse_args()
    if options.redesign:
        redesign(options.redesign)
        return
    if TARGET.exists() and any(TARGET.iterdir()):
        parser.error("Refusing to overwrite authored campaign100 files. Use --redesign REVIEW_FOLDER for copies.")
    backup = ROOT / 'backup/pre-campaign100-20261117-source.zip'
    if not backup.exists():
        backup.parent.mkdir(exist_ok=True)
        with zipfile.ZipFile(backup, 'w', zipfile.ZIP_DEFLATED) as archive:
            for folder in ['game/scripts', 'game/data']:
                for path in sorted((ROOT / folder).rglob('*')):
                    if path.is_file():
                        archive.write(path, path.relative_to(ROOT))
    TARGET.mkdir(parents=True, exist_ok=True)
    levels = generate()
    for level in levels:
        path = TARGET / (level['id'].lower()+'.json')
        with path.open("x", encoding="utf8") as stream:
            stream.write(json.dumps(level, ensure_ascii=False, indent=2)+'\n')
    with (TARGET / 'index.json').open("x", encoding="utf8") as stream:
        stream.write(json.dumps({'version': 1, 'ids': [l['id'] for l in levels]}, indent=2)+'\n')
    print('Created 100 distinct editable maps; preserved approved content and source backup.')


if __name__ == '__main__':
    main()
