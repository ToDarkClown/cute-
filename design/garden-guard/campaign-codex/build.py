"""Offline contract check and projection. No engine, imports of project tools, or profiles."""
import ast
import collections
import hashlib
import json
import re
import struct
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
GAME = ROOT / 'game'
TEST = GAME / 'tests'
BOOK = TEST / 'campaign_codex'
SRC = GAME / 'scripts/garden_guard'
DATA = GAME / 'data'


def read(p):
    return p.read_text(encoding='utf-8-sig')


def data(p):
    return json.loads(read(p))


def block(p, key):
    body = re.search(r'(?ms)^(?:const )?'+key+r'\s*:?=\s*(\{.*?^\})', read(p))[1]
    return ast.literal_eval(body)


def number(p, key):
    return int(re.search(r'const '+key+r'\s*:?=\s*(\d+)', read(p))[1])


def output(file, content):
    if '--write' in sys.argv:
        file.write_text(content, encoding='utf-8', newline='\n')
    else:
        assert read(file).rstrip() == content.rstrip(), f'stale {file.name}'


def asset(path):
    assert path.startswith('res://') and '..' not in path
    return GAME / path[6:]


def size(path):
    with asset(path).open('rb') as f:
        return struct.unpack('>II', f.read(24)[16:])


def sheet(path, width, height, cells, fps):
    w, h = size(path)
    assert all(0 <= x <= w-width and 0 <= y <= h-height for x, y in cells)
    return [path[6:], width, height, cells, fps]


def clips(actor):
    source = read(asset(art['actors'][actor]))
    images = dict((i, p) for p, i in re.findall(r'path="(.*?)" id="(.*?)"', source))
    frames = {i: (images[j], *map(int, rect.split(','))) for i, j, rect in re.findall(
        r'AtlasTexture" id="([^"]+)"\]\s*atlas = ExtResource\("([^"]+)"\)\s*region = Rect2\(([^)]+)\)', source)}
    out = {}
    for raw, pose, fps in re.findall(r'"frames":\s*\[(.*?)\],\s*"loop": \w+,\s*"name": &"([^"]+)",\s*"speed": ([\d.]+)', source, re.S):
        if pose not in ('idle', 'attack', 'heal', 'move', 'aura', 'support_cast'):
            continue
        rows = [frames[i] for i in re.findall(r'SubResource\("([^"]+)"\)', raw)]
        path, _, _, width, height = rows[0]
        assert all(f[0] == path and f[3:] == (width, height) for f in rows)
        out[pose] = sheet(path, width, height, [f[1:3] for f in rows], float(fps))
    if actor in art['battle_sheets']:
        s = art['battle_sheets'][actor]
        c = s['cell']
        out[s['clip']] = sheet(art['textures'][s['sheet']], c, c,
                               [(i*c, 0) for i in range(s['columns'])], s['fps'])
    assert 'idle' in out and len(out) > 1, actor
    return out


notes = data(BOOK/'notes.json')
patterns = block(ROOT/'tools/m67_effective.py', 'PATTERNS')
roles = block(TEST/'m9_guard_card_data.gd', 'BASE')
role_names = ast.literal_eval(re.search(r'const ROLE := (.*)',read(TEST/'m9_guard_card_data.gd'))[1])
routes = block(TEST/'m8_draft_rules.gd', 'COPY')
forms = data(TEST/'m8_forms/manifest.json')['forms']
assert set(routes) == set(notes['pairs']) and len(routes) == 16
assert set(forms) == {f'{key}:{stage}' for key in routes for stage in (1, 2)}
assert set(notes['patterns']) == {p[0] for p in patterns.values()}
levels = {k: [] for k in notes['goals']}
enemies = collections.defaultdict(list)
bosses = {}
waves = units = 0
stages = {f.stem.upper(): f for f in (DATA/'campaign_s7/s7_3').glob('*/g*.json')}
for i in range(1, 301):
    gid = f'G{i:03}'
    base = data(TEST/f'm67_frozen/{gid}.json')
    stage = data(stages[gid])
    packet = data(TEST/f'm9_waves/{gid}.json')
    assert packet['source_sha256'] == hashlib.sha256((TEST/f'm67_frozen/{gid}.json').read_bytes()).hexdigest()
    assert base['id'] == packet['id'] == stage['id'] == gid
    assert stage['stat_revision'] == 'campaign_s7_1b'
    goal, spec = base['goal'], packet['special']
    k = goal['kind']
    if k == 'harvest' and (stage.get('mechanics', {}).get('orders') or spec.get('orders')):
        k = 'order'
    levels[k].append(gid)
    if goal['seals']:
        levels['seal'].append(gid)
    if goal['boxes']:
        levels['hunt'].append(gid)
    if i >= 3:
        levels['evolution'].append(gid)
    for wave in packet['wave']['waves']:
        waves += 1
        for spawn in wave['spawns']:
            units += 1
            if spawn.get('boss'):
                assert gid in patterns and gid not in bosses and wave['wave'] == spec['boss_wave']
                assert spawn['lane'] == spec['boss_lane']
                bosses[gid] = patterns[gid][:2]
            elif gid not in enemies[spawn['enemy']]:
                enemies[spawn['enemy']].append(gid)
assert list(bosses) == levels['boss'] == list(patterns) and len(bosses) == 14
assert len(levels['order']) == 21 and len(levels['harvest']) == 5
primary = [gid for key, ids in levels.items() if key not in ('evolution','seal','hunt') for gid in ids]
assert len(set(primary)) == len(primary) == 300
assert (waves, units) == (2652, 52442)
index = dict(levels=levels, enemies=enemies, bosses=bosses)
print(waves, units, {k: len(v) for k, v in levels.items()}, list(enemies))

balance = SRC/'s5_balance.gd'
raw = data(DATA/'s5_balance_v2.json')
tune = data(DATA/'s5_battle_tuning.json')
art = data(DATA/'art_library.json')
growth = data(TEST/'m45_v5_growth_rules.json')
scale = data(TEST/'m45_effective_rules.json')['radius_scale']
v4 = data(TEST/'m45_trial_v4_rules.json')
price = number(TEST/'rework_campaign_model.gd', 'PRICE')
assert price == growth['cost_each']
notes['goals']['seal'][1] %= number(SRC/'s7_grain_pads.gd', 'COST')
notes['goals']['evolution'][1] %= price
guards = []
for g in raw['guardians']:
    a = g['id']
    g.update(tune['guardian_overrides'][a])
    if a == 'longneck':
        for token in ('guardian.cost += 1', 'guardian.radius = 184', 'guardian.interval_ticks = 22'):
            assert token in read(balance)
        g.update(cost=g['cost']+1, radius=184, interval_ticks=22)
    if a == 'mushroom':
        assert 'entry.damage -= 2' in read(balance)
        g.update(cost=number(balance, 'CAMPAIGN_MUSHROOM_COST'), damage=g['damage']-2)
    if a == 'claude':
        g['cost'] = number(TEST/'m9_campaign_rules.gd', 'CAT_COST')
    radius = round(g['radius']*scale[0]/scale[1]+1e-8)
    if a in v4['ranged_attack_actors']:
        p, q = v4['ranged_attack_scale']
        radius = int(radius*p/q+.5)
    paths = {}
    for r in routes:
        if not r.startswith(a+'_'):
            continue
        stages_view = []
        for tier in range(3):
            key = f'{r}:{tier}'
            poses = {}
            if tier:
                width, height = forms[key]['cell']
                for pose in ('idle', 'attack'):
                    meta = forms[key]['clips'][pose]
                    path = meta['path']
                    assert hashlib.sha256(asset(path).read_bytes()).hexdigest() == meta['sha256']
                    poses[pose] = sheet(path, width, height, [(j*width, 0) for j in range(meta['frames'])], meta['fps'])
            else:
                poses = clips(a)
            reach = radius+growth['melee_range_delta'][tier] if a == 'bigmouth' else int(radius*growth['range_pct'][tier]/100+.5)
            value = int((g.get('heal', g['damage'])-2*(r == 'mushroom_mat'))*growth['power_pct'][tier]/100+.5)
            power = ('护盾' if r == 'bell_watch' else '加速') if a == 'bell' else str(value)
            ticks = 80 if r == 'bell_watch' else g['interval_ticks']
            stages_view.append([poses, reach, power, ticks/raw['simulation_hz']])
        paths[r] = [routes[r], stages_view, notes['pairs'][r]]
    assert len(paths) == 2
    extra = ''
    if a in ('bigmouth','healer','longneck','mushroom'):
        skill = read(balance).split('static func codex_guardian_skill')[1].split('static func codex_enemy_skill')[0]
        extra = re.search(r'"'+a+r'":.*?return "([^"]+)"', skill, re.S)[1]
        if a == 'mushroom':
            extra %= (g['splash_radius'], g['max_targets']-1)
        if a == 'longneck':
            extra %= int(re.search(r'guardian.skill.bonus_damage = (\d+)', read(balance))[1])
    if a == 'fog':
        extra = f"薄雾减速 {round(g['slow']*100)}%，减速取强。"
    guards.append(dict(id=a, role=role_names[a], price=price, name=g['name'], cost=g['cost'], hp=g['hp'], base=roles[a]+extra,
                       output={'healer':'治疗','bell':'铃声','claude':'火伤预算'}.get(a, '物理' if g['damage_type']=='physical' else '术式'), paths=paths))
assert len(guards) == 8
special = []
for name in ('s5_battle_support', 's5_shell_thrower', 's7_chestnut_slinger'):
    item = data(DATA/(name+'.json'))
    special.extend(item['enemies'].values() if 'enemies' in item else [item['enemy']])
    for k, v in item['frames'].items():
        if '/default/battle' in k:
            art['actors'][k.split('/')[0]] = v
foes = []
guide = block(SRC/'s7_enemy_encounter_guide.gd', 'COPY')
for e in raw['enemies']+special:
    a = e['id']
    e.update(tune['enemy_overrides'].get(a, tune['special_overrides'].get(a, {})))
    if a == 'shell_slime':
        assert 'enemy.physical_resist_pct = 58' in read(balance)
        e['physical_resist_pct'] = 58
    e['skill'] = guide.get(a, e['skill']) if a in ('shell_thrower','burrow_mole','shell_slime','clover_medic') else e['skill']
    e['tip'] = guide.get(a, e['counter']) if a in ('chestnut_slinger','wind_hare') else e['counter']
    if a in ('shell_thrower','burrow_mole','shell_slime','clover_medic','wind_hare','chestnut_slinger'):
        e['tip'] = re.search('"'+a+r'":\s*return "([^"]+)"', read(balance).split('static func codex_enemy_counter')[1])[1]
    e['seconds'] = e['interval_ticks']/raw['simulation_hz']
    e['poses'] = clips(e['actor'])
    e['levels'] = enemies.get(a, [])
    foes.append(e)
assert set(enemies) <= {f['id'] for f in foes} and len(foes) == 14
mech = SRC/'s7_2_mechanics.gd'
profiles = block(mech, 'BOSSES')
mods = block(mech, 'BOSS_TACTICS')
images = block(SRC/'s7_5b_regional_boss.gd', 'ART')
chiefs = []
for gid, (kind, warn) in bosses.items():
    s = data(TEST/f'm9_waves/{gid}.json')['special']
    b = s['boss']
    a = b['id']
    profile = profiles[a] | mods.get(a, {})
    if gid == 'G100':
        profile.update(block(mech, 'G100_BREAKTHROUGH'))
    ref = next((k for k in images if f'"{k}": ["{a}"' in read(SRC/'s7_5b_regional_boss.gd')), None)
    pics = {}
    if ref:
        for pose, path in images[ref].items():
            pics[pose] = sheet(path, *size(path), [(0, 0)], 1)
    else:
        assert a == 'frost_ram'
    desc = profile['description']
    if 'low_fog' not in s['rules']:
        desc = desc.replace('低雾会削弱远程物理攻击。', '')
    chiefs.append(dict(id=gid, name=profile['name'], hp=profile.get('hp',b['hp']), poses=pics, lane=s['boss_lane']+1,
                       wave=s['boss_wave'], end=s['cleanup_wave'], warn=warn, base=desc, effect=notes['patterns'][kind]))
payload = [guards, foes, chiefs, [dict(id=k, name=v[0], detail=v[1], tip=v[2], levels=levels[k]) for k,v in notes['goals'].items()]]
compact = lambda v: json.dumps(v, ensure_ascii=False, separators=(',', ':'))
output(BOOK/'index.json', compact(index)+'\n')
output(HERE/'preview.js', 'const pages = '+compact(payload)+';\n')
print('Codex static projection OK')
