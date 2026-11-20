"""Author the second shop collection and register its separate runtime data."""
from PIL import Image
import numpy as np
from prepare_s5_shop_art import ROOT, GAME, read, write, digest

DIRECTORY = 'assets/garden_guard_s5_shop_expansion'
DATA = 'data/s5_shop_expansion.json'
# Nominal crown position, relative to the character silhouette. Tall tails,
# stems and the snail's garden shell are deliberately outside the head search.
DESIGNS = [
    ('healer', '药圃小帽', '#78a27d', '#e3ebc5', .39, .37),
    ('longneck', '巡田贝雷帽', '#6293a7', '#d7eced', .50, .32),
    ('fog', '晨雾睡帽', '#9990ba', '#e7dcef', .53, .44),
    ('mushroom', '菌林小礼帽', '#ad735d', '#ffe3af', .48, .29),
    ('bell', '铃兰花帽', '#826caa', '#f1dc9a', .50, .38),
    ('deepseek', '潮汐水手帽', '#5787ab', '#e1f2ef', .47, .32),
    ('shell_slime', '硬壳护帽', '#798272', '#e4dfa8', .48, .36),
    ('roller', '疾风骑士帽', '#916578', '#f5d49b', .37, .31),
    ('sprout_slime', '嫩芽花帽', '#73a674', '#e6ebac', .48, .28),
    ('herb_snail', '药草小帽', '#619691', '#e4eed2', .19, .23),
    ('burrow_mole', '地洞探路帽', '#ae6e55', '#f2d2a2', .46, .31),
    ('slimelet', '花苞软帽', '#b47d95', '#fce2b3', .49, .27),
]
SHARED_HATS = [
    ('oat_bucket', '麦穗渔夫帽', '#c89e63', '#fff0be'),
    ('berry_beret', '莓果贝雷帽', '#a96579', '#f9d5c6'),
    ('moon_cap', '月芽睡帽', '#747cac', '#f6e3a2'),
    ('beet_tophat', '甜菜小礼帽', '#8f526d', '#eabfa7'),
    ('daisy_bonnet', '小雏菊花帽', '#87a16d', '#fff1bf'),
    ('harbor_cap', '浅海水手帽', '#648eb2', '#e5f3f2'),
    ('chestnut_cap', '栗壳护帽', '#a57654', '#edcb8d'),
    ('orchard_cap', '果园鸭舌帽', '#788d58', '#e3e9a1'),
    ('tulip_hat', '郁金香花帽', '#c98291', '#ffe0ac'),
    ('winter_beanie', '雪团针织帽', '#689694', '#f1e5d2'),
]
HAIR_ACCESSORIES = [
    ('clover_pin', '三叶草发卡', '#85a66e', '<path d="M53 55Q29 57 34 43Q38 35 48 43Q44 28 54 29Q67 29 62 43Q73 33 78 43Q82 54 59 55L55 64Z"/>'),
    ('berry_pin', '双莓果发卡', '#cf7990', '<circle cx="45" cy="52" r="11"/><circle cx="64" cy="48" r="10"/><path d="M47 43Q52 25 69 31L61 40Z" fill="#95ab74"/>'),
    ('moon_barrette', '月牙发夹', '#eed396', '<path d="M62 33Q49 46 70 53Q61 67 44 56Q31 48 43 35Q50 28 62 33Z"/>'),
    ('ribbon_clip', '浅蓝蝴蝶结', '#8fbbcd', '<path d="M51 51Q22 34 29 60Q33 65 50 55Q69 69 76 57Q83 35 54 50L59 66 50 61 43 65Z"/><circle cx="52" cy="53" r="5" fill="#edf0d9"/>'),
    ('petal_pin', '桃花头饰', '#e7a2a1', '<path d="M52 42Q42 23 36 42Q22 44 35 55Q28 69 49 62Q64 75 69 60Q90 50 73 43Q66 31 52 42Z"/><circle cx="52" cy="51" r="6" fill="#ffe4aa"/>'),
    ('fern_barrette', '蕨叶发夹', '#8ca77c', '<path d="M30 61Q33 47 63 29Q75 28 70 39Q56 63 30 61Z"/><path d="M33 59l30-24m-21 18-1-9m12 1 7 1" fill="none"/>'),
    ('star_pin', '蜂蜜星发卡', '#ebbe70', '<path d="m53 28 7 15 18 3-13 11 2 14-14-7-16 7 4-16-12-9 17-3Z"/>'),
    ('shell_ornament', '珍珠贝头饰', '#cab3cf', '<path d="M36 67Q17 48 34 39Q39 28 48 34Q52 24 61 33Q74 30 78 43Q87 55 68 66Z"/><circle cx="55" cy="55" r="7" fill="#fff3da"/>'),
]
CROWNS = [
    'M21 60L26 37Q50 26 75 37L82 60Z',
    'M22 58Q11 47 23 37Q37 25 63 31Q85 34 84 52L76 61Z',
    'M20 60Q25 27 51 23Q79 20 85 47L68 39L74 59Z',
    'M23 60L27 29Q49 24 73 29L78 60Z',
    'M18 60Q21 33 37 32Q50 17 62 32Q80 29 83 60Z',
    'M16 59Q18 40 31 36Q51 31 74 36Q84 39 86 59Z',
    'M20 60Q20 30 49 29Q78 28 82 60Z',
    'M23 60Q17 45 36 34Q53 25 71 36Q80 43 78 59Z',
    'M21 61Q18 45 22 34L41 43L51 27L66 41L79 33Q84 51 79 60Z',
    'M20 60Q20 34 41 32Q50 22 59 32Q79 37 80 60Z',
]


def hat_svg(index, color, trim):
    model = index % len(CROWNS)
    brim = ('M14 59Q49 53 86 59Q96 64 87 67Q51 75 14 67Q5 64 14 59Z' if model in [0, 3, 4]
            else 'M20 54Q51 59 81 53L84 64Q50 72 16 65Z' if model != 7
            else 'M20 57Q50 57 78 53Q104 58 93 66Q58 75 19 65Z')
    ornament = [
        '<path d="M64 56q-4-12 6-15 8 9-2 15Z"/>',
        '<circle cx="62" cy="39" r="5"/><path d="m61 34 5-5" fill="none"/>',
        '<path d="M55 33Q47 43 58 48Q48 53 43 45Q39 37 55 33Z"/><circle cx="85" cy="47" r="5"/>',
        '<path d="M45 50l6-6 6 6-6 6Z"/>',
        '<path d="M55 48q-8-10 0-10 5 0 5 6 9-2 9 4 0 5-9 5-5 8-9 3-2-4 4-8Z"/>',
        '<path d="M42 49q8-12 15-7l-1 5 9-2q-5 10-15 8Z"/>',
        '<path d="M51 33V56M38 41L36 54M65 41l2 13" fill="none"/>',
        '<path d="M49 48q1-9 9-9 2 8-9 9Z"/>',
        '<path d="M49 52q-10-7-6-13l7 4 7-4q4 8-8 13Z"/>',
        '<circle cx="50" cy="28" r="6"/><path d="M33 46v7m11-10v11m12-11v11m11-8v7" fill="none"/>',
    ][model]
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 100 128">'
            '<g stroke="#594236" stroke-width="2.6" stroke-linejoin="round" stroke-linecap="round">'
            f'<path d="{CROWNS[model]}" fill="{color}"/>'
            '<path d="M27 49Q42 36 61 37" fill="none" stroke="#fff8e4" opacity=".5"/>'
            f'<path d="{brim}" fill="{trim}"/><g fill="{trim}" stroke-width="1.5">{ornament}</g></g></svg>')


def anchor(frame, actor, ratio, scale, clip, index):
    pixels = np.asarray(frame.resize((128, 128)), dtype=np.int16)
    alpha = pixels[:, :, 3] > 185
    xs = np.flatnonzero(alpha.sum(axis=0) >= 7)
    ys = np.flatnonzero(alpha.sum(axis=1) >= 7)
    if not len(xs) or not len(ys):
        raise ValueError(f'No visible pose in {clip}/{index}')
    left, right = int(xs[0]), int(xs[-1])
    top, bottom = int(ys[0]), int(ys[-1])
    width = right - left + 1
    sleepy = clip == 'sleep_loop' or (clip == 'sleep_start' and index > 0) or (clip == 'wake' and index == 0)
    if actor == 'deepseek' and sleepy:
        ratio = .35
    if actor == 'longneck':
        # Rest the brim on the central crown between the two tall ears.
        ratio = .51
    if actor in ['roller', 'armadillo'] and clip in ['curl', 'curled', 'attack']:
        ratio = .43 if clip == 'curled' or index >= 2 else .37
    x = round(left + width * ratio)
    reach = max(3, min(8, round(width * .10)))
    band = alpha[:, max(0, x-reach):x+reach+1]
    support = np.flatnonzero(band.sum(axis=1) >= max(3, round(reach*.8)))
    y = int(support[0]) if len(support) else top
    if actor == 'deepseek':
        red, green, blue = (pixels[:, :, channel] for channel in range(3))
        hair = alpha & (blue > red + 11) & (blue > green + 7)
        scalp = np.flatnonzero(hair[:, max(0, x-13):x+14].sum(axis=1) >= 13)
        if len(scalp):
            y = int(scalp[0]) + 3
            # Sit on the broad hair mass beside the curl.
            x -= 5
    # A narrow underlying crown or a squash pose needs a smaller brim.
    hat_scale = min(scale, max(.17, width*.006))
    angle = {'healer':-9, 'mushroom':-11, 'deepseek':-8, 'herb_snail':-14,
             'burrow_mole':9, 'roller':-10, 'armadillo':-10}.get(actor, 0)
    if clip == 'held':
        angle += [-9, 8][index % 2]
    if sleepy:
        angle -= 10
    if clip in ['curl', 'curled']:
        angle += [0, -13, -24, 20, 26, 31][index % 6]
    return {'position': [x-64, y-64+3], 'scale': [round(hat_scale, 3)]*2, 'rotation_deg': angle}


def main():
    library = read(GAME / 'data/art_library.json')
    policy = read(ROOT / 'tools/policy_garden_guard_s5.json')
    base_shop = read(GAME / 'data/s5_cosmetic_art.json')
    actors = {row['id']: row for row in policy['actors']}
    enemy_rows = read(GAME / 'data/content.json')['enemies']
    enemy_art = {row['id']: row['actor'] for row in enemy_rows}
    targets = {}
    items = []
    visuals = {}
    poses = {}
    sources = {}
    images = []
    frame_count = 0

    def add_svg(name, svg):
        relative = f'{DIRECTORY}/{name}.svg'
        path = GAME / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(svg + '\n', 'utf8')
        images.append({'path': relative, 'sha256': digest(path), 'provenance': 'Original hand-authored vector artwork from build_s5_shop_expansion.py'})
        return 'res://' + relative

    for index, (actor, name, color, trim, ratio, scale) in enumerate(DESIGNS):
        renderer = enemy_art.get(actor, actor)
        guardian = actor in library['life']
        targets[actor] = {'renderer': renderer, 'guardian': guardian}
        product = actor + '_fieldwear'
        texture = add_svg(product, hat_svg([0,1,2,3,4,5,6,7,8,0,7,9][index], color, trim))
        items.append({'id': product, 'name': name, 'kind': 'hat', 'slot': 'head', 'price': 36, 'targets': [actor]})
        visuals[product] = {'texture': texture, 'replaces_fieldwear': True, 'crown_hat': True}
        for context in (['battle', 'life'] if guardian else ['battle']):
            base = actors[('life_' if context == 'life' else '') + renderer]
            key = f'{actor}/default/{context}'
            poses[key] = {}
            sources[key] = base['resource']
            for clip in base['clips']:
                name = clip['name']
                hd = library.get('life_hd', {}).get(renderer, {}) if context == 'life' else {}
                path = hd.get(name, library['textures'][clip['source_alias']])
                cell = 512 if name in hd else 128
                sheet = Image.open(GAME / path[6:]).convert('RGBA')
                poses[key][name] = {}
                for i in range(clip['frames']):
                    frame = sheet.crop((i * cell, 0, (i + 1) * cell, cell))
                    a = anchor(frame, actor, ratio, scale, name, i)
                    poses[key][name][str(i)] = {'head': a, 'aura': {'position': [a['position'][0], 0]}}
                    frame_count += 1
    for id, name, fill, sign in [
        ('dew_charms', '晨露水滴', '#a5d8dc', '<path d="M0-7Q10 5 0 7Q-10 5 0-7Z"/>'),
        ('seed_sparks', '金穗星光', '#efe3a4', '<path d="M0-7 2-2 7 0 2 2 0 7-2 2-7 0-2-2Z"/>'),
        ('petal_drift', '花田落瓣', '#f6bac7', '<path d="M-6 5Q-9-6 4-6Q10 2-6 5Z"/>'),
    ]:
        shapes = ''.join(f'<g transform="translate({x} {y}) scale({size})">{sign}</g>'
                         for x, y, size in [(10, 47, 1), (115, 26, .8), (119, 79, 1.1), (24, 108, .65)])
        svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128"><g fill="{fill}" stroke="#795f52" stroke-width="1.6">{shapes}</g></svg>'
        items.append({'id': id, 'name': name, 'kind': 'aura', 'slot': 'aura', 'price': 24, 'targets': list(targets)})
        visuals[id] = {'texture': add_svg(id, svg)}

    all_actors = ['bigmouth', 'claude', 'slime', 'armadillo', *targets]
    for index, (id, name, color, trim) in enumerate(SHARED_HATS):
        allowed = [actor for n, actor in enumerate(all_actors)
                   if (index - n * 3) % len(SHARED_HATS) < 4]
        items.append({'id': id, 'name': name, 'kind': 'hat', 'slot': 'head', 'price': 18, 'targets': allowed})
        first_wave_fit = {
            'bigmouth': {'scale': .43, 'offset': [0, -4]},
            'claude': {'scale': .28, 'offset': [-5, 0]},
            'slime': {'scale': .33, 'offset': [0, -4]},
        }
        visuals[id] = {'texture': add_svg(id, hat_svg(index, color, trim)),
                       'crown_hat': True, 'fit': first_wave_fit}

    # Hair clips go to a side of the crown, below the hats' brim position.
    clip_actors = [actor for actor in all_actors if actor not in ['armadillo', 'roller']]
    for index, (id, name, color, shape) in enumerate(HAIR_ACCESSORIES):
        allowed = [actor for n, actor in enumerate(clip_actors)
                   if (index - n * 3) % len(HAIR_ACCESSORIES) < 3]
        items.append({'id': id, 'name': name, 'kind': 'hair', 'slot': 'head', 'price': 14, 'targets': allowed})
        svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 100 100">'
               '<path d="M30 64l48-20" fill="none" stroke="#927957" stroke-width="6" stroke-linecap="round"/>'
               f'<g fill="{color}" stroke="#6b5040" stroke-width="2.4" stroke-linejoin="round">{shape}</g></svg>')
        fit = {actor: {'scale': .72, 'offset': [-10, 10]} for actor in targets}
        fit.update({'bigmouth': {'scale': .30, 'offset': [15, 8]},
                    'claude': {'scale': .22, 'offset': [-13, 12]},
                    'slime': {'scale': .30, 'offset': [12, 7]},
                    'deepseek': {'scale': .68, 'offset': [-12, 11]},
                    'herb_snail': {'scale': .58, 'offset': [5, 5]},
                    'mushroom': {'scale': .70, 'offset': [-9, 8]}})
        visuals[id] = {'texture': add_svg(id, svg), 'crown_hat': True, 'fit': fit}

    # The first armadillo collection had no head slot. Add anchors for both
    # looks from their own texture strips, including the curling shell.
    hats_on_first_wave = {}
    renderer = actors['armadillo']
    for skin in ('default', 'armadillo_garden'):
        key = f'armadillo/{skin}/battle'
        hats_on_first_wave[key] = {}
        for clip in renderer['clips']:
            name = clip['name']
            source = (library['textures'][clip['source_alias']] if skin == 'default'
                      else f'res://assets/garden_guard_s5_shop/skins/armadillo/battle/{name}.png')
            sheet = Image.open(GAME / source[6:]).convert('RGBA')
            hats_on_first_wave[key][name] = {}
            for i in range(clip['frames']):
                frame = sheet.crop((i*128, 0, (i+1)*128, 128))
                hats_on_first_wave[key][name][str(i)] = anchor(frame, 'armadillo', .37, .31, name, i)

    # Use a less saturated leaf tone and retain the cloth's original highlights.
    palette = dict(base_shop['items']['claude_palette'], color=[.55, .69, .45], strength=.79, cloth_lighting=True)
    data = {'version': 1, 'targets': targets, 'items': items, 'visuals': visuals,
            'poses': poses, 'sources': sources, 'extra_heads': hats_on_first_wave, 'palette_overrides': {'claude_palette': palette}}
    write(GAME / DATA, data)
    write(ROOT / 'tools/policy_garden_guard_s5_shop_expansion.json',
          {'data_sha256': digest(GAME / DATA), 'images': images, 'poses': frame_count, 'products': len(items)})
    print(f'{len(targets)} targets, {len(items)} products, {frame_count} pose bindings.')


if __name__ == '__main__':
    main()
