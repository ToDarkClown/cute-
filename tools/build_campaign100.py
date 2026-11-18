"""Build 100 original, editable grid maps. Never changes approved S5 content or art."""
import copy
import hashlib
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


def geometry(number, goal):
    chapter = (number-1)//10
    lanes = 2 if number <= 40 else 3 if number <= 70 else 4
    starts = [1, 6] if lanes == 2 else [0, 3, 7] if lanes == 3 else [0, 2, 5, 7]
    rng = random.Random(100_000+number)
    for attempt in range(1000):
        paths = []
        # Early readable elbows, later staggered intersections and long folds.
        columns = sorted(rng.sample(range(2, 13), 2 if chapter < 2 else 3 if chapter < 5 else 4))
        for lane, row in enumerate(starts):
            path = [[0, row]]
            for step, x in enumerate(columns):
                path.append([x, row])
                if chapter < 2:
                    choices = [2, 3] if lane == 0 else [4, 5]
                elif chapter < 4:
                    choices = [1, 2, 3, 4, 5, 6]
                else:
                    choices = list(range(8))
                next_row = rng.choice([y for y in choices if y != row])
                path.append([x, next_row]); row = next_row
            end_row = (2 if lane % 2 == 0 else 5) if goal == 'dual' else 3
            path.extend([[13, row], [13, end_row], [14, end_row]])
            clean = [path[0]]
            for p in path[1:]:
                if clean[-1] != p:
                    clean.append(p)
            paths.append(clean)
        cells = [expand(p) for p in paths]
        roads = set().union(*(set(c) for c in cells))
        free = [(x, y) for x in range(1, 13) for y in range(8) if (x, y) not in roads]
        candidates = [p for p in free if any(abs(p[0]-q[0])+abs(p[1]-q[1]) == 1 for q in roads)]
        if len(candidates) < 12:
            continue
        pads = []
        # Every entrance has a real early intercept and ranged coverage.
        for lane in range(lanes):
            options = [p for p in candidates if p not in pads and any(abs(p[0]-q[0])+abs(p[1]-q[1]) == 1 for q in cells[lane])]
            options.sort(key=lambda p: (p[0], abs(p[1]-starts[lane])))
            if options:
                pads.append(options[0])
        rng.shuffle(candidates)
        candidates.sort(key=lambda p: -sum(any(abs(p[0]-q[0])+abs(p[1]-q[1]) <= 3 for q in c) for c in cells))
        for p in candidates:
            if p not in pads:
                pads.append(p)
            if len(pads) == 12:
                break
        if len(pads) < 12:
            continue
        return {
            'id': f'G{number:03d}_map', 'name': f'第{number}关道路', 'campaign': True,
            'variants': [{'id': 'A', 'paths': paths}], 'pad_cells': [list(p) for p in pads],
            'highground_pad': lanes, 'wetland_cells': [list(cells[-1][len(cells[-1])//2])],
            'fertile_plot': number % 3,
        }
    raise RuntimeError(f'No valid geometry for {number}')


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
            'teach': [], 'allow_gate_switch': False, 'note': f'{lanes}个入口同时来敌；{chapters[chapter]}，自主分配守位。',
            'legacy_milestone': f'L{number:02d}' if number <= 9 else '',
        })
        levels.append(level)
    return levels


def main():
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
        assert not path.exists(), 'Refuse to overwrite authored maps: '+str(path)
        path.write_text(json.dumps(level, ensure_ascii=False, indent=2)+'\n', 'utf8')
    (TARGET / 'index.json').write_text(json.dumps({'version': 1, 'ids': [l['id'] for l in levels]}, indent=2)+'\n', 'utf8')
    print('Created 100 distinct editable maps; preserved approved content and source backup.')


if __name__ == '__main__':
    main()
