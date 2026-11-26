"""Slice approved guardian masters without changing any animation contracts."""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageOps
from scipy import ndimage


ROOT = Path(__file__).resolve().parents[1]
SOURCES = 'research/garden-guard/guardian_refresh'
POLICY = 'tools/policy_garden_guard_s5_guardian_refresh.json'
ART = 'game/assets/garden_guard_s5'
SHOP = 'game/assets/garden_guard_s5_shop'
DISGUISES = 'game/assets/garden_guard_s5_shop_disguises'
EXPANSION = 'game/assets/garden_guard_s5_shop_expansion'
ACTORS = {
    'deepseek': {'name': '篮球鸡', 'design': '奶油色小鸡，灰色中分羽毛、红鸡冠、黑白背带裤与小篮球。'},
    'claude': {'name': '萝卜猫', 'design': '暖橘虎斑猫、奶油胸口、纸巾盒与萝卜，尾巴悄悄勾住萝卜。'},
}
ASSET_NAMES = {'deepseek': 'basketball_chicken', 'claude': 'radish_cat'}
SKINS = {
    'deepseek_gamini': ('青藤主场装', (0.23, 0.50, 0.43)),
    'deepseek_gqt': ('莓红客场装', (0.63, 0.30, 0.35)),
    'claude_garden': ('金麦田园装', (0.89, 0.68, 0.40)),
    'claude_coco': ('暮灰虎斑装', (0.57, 0.54, 0.55)),
    'claude_doubao': ('雪绒虎斑装', (0.82, 0.80, 0.77)),
}
# Each transition uses a different drawing. The same drawn stance may be
# appropriate in several different clips, just as a return to standing.
BATTLE = {
    'idle': 'concept b1 b2 b11',
    'move': 'm1 m2 m3 m4 m5 m6',
    'attack': 'b3 b4 b5 b9',
    'hurt': 'b6 b12',
    'skill': 'b7 b3 b8 b5 b9 b11',
    'retreat': 'b12 b10 m4 m6',
}
LIFE = {
    'idle': 'concept s3 b2 m12',
    'walk': 'm1 m2 m3 m4 m5 m6',
    'pet_start': 's3 s1',
    'pet_loop': 's1 s2 b2 s3',
    'pet_end': 's2 s3',
    'eat': 's4 s5 s6 b2 m11 s3',
    'play': 'r7 r8 r6 concept r9 m12',
    'held': 'm7 m8',
    'land': 'm9 m10',
    'drowsy': 's3 m11 s7 s8',
    'sleep_start': 's8 s9',
    'sleep_loop': 'r1 r2 r3 r4',
    'wake': 'r5 s11 s3 b11',
    'celebrate': 's3 s12 b11 m11',
}
LOW = {'s8', 's9', 's10', 's11', 'r1', 'r2', 'r3', 'r4', 'r5', 'm9'}
DIGEST = lambda content: hashlib.sha256(content).hexdigest()
RULE_TEXT = {
    'levels': {
        'L03': {'note': '保留第3波幼苗可选目标；篮球鸡在天赋树解锁'},
        'L06': {'note': '第2波起护送运菜车；幼苗可选目标保留；萝卜猫在天赋树解锁'},
    },
    'wishes_added': {
        'wish_deepseek_1': {'title': '拍球前的点心', 'request': '想收下一颗萝卜，再轻轻摸摸鸡冠。', 'story': '篮球鸡把球夹在翅膀下，三两口吃完点心，才想起来擦擦嘴。'},
        'wish_deepseek_2': {'story': '豆豆稳稳落进小碗，篮球鸡拍了两下球，把最圆的一颗留给你。'},
        'wish_deepseek_3': {'title': '球赛后的晚饭', 'story': '小小的菜车旁多了一只空碗，篮球鸡把球抱好，等你一起开饭。'},
        'wish_claude_1': {'title': '萝卜还是纸巾', 'request': '给叶菜浇一次水，挑一片最大的叶子铺在纸巾盒旁。', 'story': '萝卜猫伸爪碰了碰纸巾，尾巴却把萝卜偷偷勾了回来。'},
        'wish_claude_2': {'story': '球滚回来时带着一片小叶子，萝卜猫用爪尖把它压在纸巾盒底下。'},
        'wish_claude_3': {'title': '给萝卜留个位置', 'story': '萝卜猫把纸巾盒往旁边挪了一点，给你和最大的萝卜各腾了个位置。'},
    },
    'forms_added': {
        'deepseek_fan': {'name': '多点反弹', 'effect': '震退目标上限3→5；后推48→32。'},
        'deepseek_pool': {'name': '缓冲球印', 'effect': '取消后推；在目标处留半径96、持续60帧的减速30%地面区；每位只留最新一处。'},
        'claude_fold': {'name': '叠巾护角'},
        'claude_trap': {'name': '纸巾绊脚'},
    },
    'upgrades_added': {
        'tidal_power': {'name': '弹力加练', 'effect': '篮球鸡普通伤害+1'},
        'tidal_push': {'name': '回弹余力', 'effect': '存在后推时距离+16，最多80。缓冲球印形态时不进入候选'},
        'paper_range': {'name': '抽出长纸巾', 'effect': '萝卜猫攻击与结界点可设置范围+30'},
        'paper_shield': {'name': '叠巾护身', 'effect': '结界授盾+1，最终盾总上限6。纸巾绊脚形态时不进入候选'},
    },
}


def read(path):
    return json.loads((ROOT / path).read_text(encoding='utf-8-sig'))


def extract(path, grid):
    """Assign whole alpha components to cells, including detached props."""
    pixels = np.array(Image.open(path).convert('RGBA'))
    alpha = pixels[:, :, 3]
    cols, rows = grid
    height, width = alpha.shape
    labels, count = ndimage.label(alpha > 45, structure=np.ones((3, 3)))
    counts = np.bincount(labels.ravel())
    bounds = ndimage.find_objects(labels)
    groups = [[] for _ in range(cols * rows)]
    for label in range(1, count + 1):
        if counts[label] < 55:
            continue
        ys, xs = bounds[label - 1]
        x = min(cols - 1, int((xs.start + xs.stop) / 2 * cols / width))
        y = min(rows - 1, int((ys.start + ys.stop) / 2 * rows / height))
        groups[y * cols + x].append((label, ys, xs))
    poses = []
    for i, group in enumerate(groups):
        if not group or max(counts[x[0]] for x in group) < 2500:
            raise ValueError(f'{path.name}: missing pose {i + 1}')
        left = max(0, min(xs.start for _, _, xs in group) - 2)
        top = max(0, min(ys.start for _, ys, _ in group) - 2)
        right = min(width, max(xs.stop for _, _, xs in group) + 2)
        bottom = min(height, max(ys.stop for _, ys, _ in group) + 2)
        area = np.s_[top:bottom, left:right]
        membership = np.isin(labels[area], [x[0] for x in group])
        rgba = pixels[area].copy()
        rgba[~ndimage.binary_dilation(membership, iterations=2)] = 0
        image = Image.fromarray(rgba)
        poses.append(image.crop(image.getbbox()))
    return poses


def frame(pose, actor, code, cell):
    unit = cell / 128
    if code in LOW:
        height = 55 if code.startswith('r') else 68
    elif code in ('m7', 'm8'):
        height = 88
    else:
        height = 91 if actor == 'deepseek' else 82
    width = 118 if code == 'concept' or code in ('m12', 'r6', 'r7', 'r8', 'r9') else 112
    scale = min(height * unit / pose.height, width * unit / pose.width)
    sprite = pose.resize((round(pose.width * scale), round(pose.height * scale)), Image.Resampling.LANCZOS)
    x = (cell - sprite.width) // 2
    ground = round((109 if code in ('m7', 'm8') else 112) * unit)
    y = ground - sprite.height
    canvas = Image.new('RGBA', (cell, cell))
    canvas.alpha_composite(sprite, (x, y))
    return canvas, (x, y, sprite.width, sprite.height)


def pose_record(sprite, bounds, actor, code):
    left, top, width, height = bounds
    unit = sprite.width / 128
    alpha = np.array(sprite.getchannel('A'))
    # Pick the largest connected body, so the ball and tissue-box never
    # become hat anchors. Read one row through the forehead.
    labels, _ = ndimage.label(alpha > 150)
    counts = np.bincount(labels.ravel())
    counts[0] = 0
    body = labels == counts.argmax()
    y, x = np.where(body)
    forehead = int(y.min() + (y.max() - y.min()) * (.27 if actor == 'deepseek' else .23))
    positions = np.flatnonzero(body[forehead])
    if actor == 'claude' and code in LOW:
        right = positions[positions > left + width * .45]
        if right.size:
            positions = right
    anchor_x = int(positions[len(positions) // 2]) if positions.size else int(np.median(x))
    anchor = [round(anchor_x / unit - 64, 2), round(forehead / unit - 64, 2)]
    return {'head': {'position': anchor, 'rotation_deg': -12 if code in LOW else 0,
                     'scale': [0.85, 0.85] if code in LOW else [1.0, 1.0]},
            'aura': {'position': [0, 0]}}


def dye_region(sprite, bounds, actor, code):
    pixels = np.asarray(sprite, dtype=np.float32) / 255
    red, green, blue, alpha = pixels.transpose(2, 0, 1)
    x, y, w, h = bounds
    ys, xs = np.indices(alpha.shape)
    x = (xs - x) / w
    y = (ys - y) / h
    luminance = .299 * red + .587 * green + .114 * blue
    if actor == 'deepseek':
        # Dark, nearly neutral fabric inside the lower silhouette.
        coverage = ((y > .50) & (luminance < .43) & (luminance > .12) & (red - blue < .11)).astype(np.float32)
    else:
        # Gradually select warm fur while retaining pale tips, eyes and soft edges.
        coverage = np.clip((red - blue - .07) / .18, 0, 1)
        coverage *= np.clip((green - blue + .01) / .055, 0, 1)
        coverage *= np.clip((luminance - .12) / .10, 0, 1)
        if code in ('concept', 'm12', 'r6', 'r7', 'r8', 'r9'):
            coverage *= np.clip((x - .18) / .12, 0, 1) * np.clip((.94 - x) / .10, 0, 1)
    return coverage * np.clip((alpha - .45) / .40, 0, 1), luminance


def prepare_looks(original, bounds, actor, code, rgb):
    coverage, lightness = dye_region(original, bounds, actor, code)
    mask = coverage >= .72
    if rgb is None:
        return original, mask
    pixels = np.array(original)
    reference = .38 if actor == 'deepseek' else .66
    shadow = (lightness - reference) * (1.1 if actor == 'deepseek' else .89)
    shade = np.clip(np.array(rgb) + shadow[:, :, None], 0, 1) * 255
    weight = coverage[:, :, None]
    pixels[:, :, :3] = np.rint(pixels[:, :, :3] * (1 - weight) + shade * weight).astype(np.uint8)
    return Image.fromarray(pixels), mask


def display_source(actor, pose):
    foreground = frame(pose, actor, 'concept', 128)[0]
    y = (128 - foreground.getbbox()[3] + foreground.getbbox()[1]) // 2
    foreground = foreground.crop(foreground.getbbox())
    icon = Image.new('RGBA', (128, 128))
    icon.alpha_composite(foreground, ((128 - foreground.width) // 2, y))
    return icon


def glyph(symbol, hanging=False, arrow=False):
    size = 64 if hanging else 48
    rope = '<path d="M32 3v12"/>' if hanging else ''
    if symbol == 'ball':
        art = '<circle cx="32" cy="34" r="20" fill="#e9a05f"/><path d="M31 14c11 8 14 27 5 40M15 24c15 1 27 11 33 23M13 37c14-7 29-8 38-4M19 49c5-14 17-25 28-28"/><path d="M22 20l-4 4" stroke="#fff4dc"/>'
    else:
        art = '<rect x="10" y="35" width="44" height="19" rx="5" fill="#b4c586"/><path d="M24 36c1-7-3-13-10-20 5 1 10-1 14-3 6 4 14 4 20 1-4 7-10 14-8 22Z" fill="#fff4dc"/><path d="M27 45h10" stroke="#f8f2db"/>'
    trail = '<path d="M6 60h31m-4-5 5 5-5 4" stroke="#8e674a"/>' if arrow else ''
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 64 64"><g fill="none" stroke="#795247" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round">{rope}{art}{trail}</g></svg>\n'


def island(actor):
    if actor == 'deepseek':
        grass, soil = '#dae6cc', '#aebb91'
        decoration = '<circle cx="16" cy="18" r="11" fill="#e8a365"/><path d="M7 13q12 0 17 11M9 26q3-11 13-16M15 7q7 9 3 21" fill="none"/>'
    else:
        grass, soil = '#f1dec3', '#d7b178'
        decoration = '<path d="M16 15q-11-6-8-12 7 0 10 9 1-10 7-8 5 4-6 11" fill="#a5b479"/><path d="M9 16q7-7 16-1 5 7-10 17-3 2-4-2-6-9-2-14Z" fill="#e8a365"/><path d="M10 20l5 1m2 5 3 1" fill="none"/>'
    trims = ''.join(f'<g transform="translate({x} 102)">{decoration}</g>' for x in (57, 114, 374, 425))
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="480" height="240" viewBox="0 0 480 240">'
        '<g stroke="#795247" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round">'
        f'<path d="M18 164 Q8 121 56 102 L96 75 L129 31 L425 31 L454 104 Q484 126 464 193 Q402 252 292 234 Q174 261 41 217 Z" fill="{grass}"/>'
        f'<path d="M23 174 Q160 221 284 211 Q391 231 466 169 L464 193 Q402 252 292 234 Q174 261 41 217 Z" fill="{soil}"/>'
        f'{trims}</g></svg>\n'
    )


def training_cap():
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 100 128">'
        '<g stroke="#594236" stroke-width="2.6" stroke-linejoin="round" stroke-linecap="round">'
        '<path d="M16 59Q18 40 31 36Q51 31 74 36Q84 39 86 59Z" fill="#53544d"/>'
        '<path d="M27 49Q42 36 61 37" fill="none" stroke="#fff8e4" opacity=".5"/>'
        '<path d="M20 54Q51 59 81 53L84 64Q50 72 16 65Z" fill="#f3e9d6"/>'
        '<circle cx="54" cy="47" r="6" fill="#e8a365" stroke-width="1.2"/>'
        '<path d="M49 45q5 1 8 7m-7-1q1-4 7-8" fill="none" stroke-width="1.2"/>'
        '</g></svg>\n'
    )


def effect(symbol):
    sheet = Image.new('RGBA', (512, 128))
    for i in range(4):
        frame = Image.new('RGBA', (384, 384))
        draw = ImageDraw.Draw(frame)
        def box(x, y, w, h):
            return tuple(round(v * 3) for v in (x, y, x+w, y+h))
        opacity = (245, 235, 190, 120)[i]
        if symbol == 'ball':
            x, y = [(36, 42), (48, 53), (67, 32), (87, 40)][i]
            draw.arc(box(4, 65-i, 92 + i*8, 30+i*4), 0, 185, fill=(225, 139, 72, opacity), width=9)
            draw.ellipse(box(x,y,28,28), fill=(239, 157, 83, opacity), outline=(121, 73, 51, opacity), width=6)
            draw.arc(box(x-1,y+3,30,20), 15, 165, fill=(121, 73, 51, opacity), width=5)
            draw.arc(box(x+6,y,15,28), 268, 93, fill=(121, 73, 51, opacity), width=5)
        else:
            draw.ellipse(box(18-i*3,57-i,92+i*6,35+i*3), outline=(191, 161, 99, opacity), width=8)
            for x, y in [(38-i*5,53-i*3), (66+i*6,46-i*5)]:
                draw.polygon([(3*x,3*y), (3*(x+15),3*(y-9)), (3*(x+24),3*(y+4)), (3*(x+7),3*(y+14))],
                             fill=(255, 244, 218, opacity), outline=(150, 111, 84, opacity), width=5)
        sheet.alpha_composite(frame.resize((128, 128), Image.Resampling.LANCZOS), (i*128, 0))
    return sheet


def write(output):
    authored = {}
    sources = {}
    timelines = {}
    previous_approval = read(POLICY)['replacements'] if (ROOT/POLICY).is_file() else {}
    config = read('game/data/s5_cosmetic_art.json')
    disguises = read('game/data/s5_shop_disguises.json')
    expansion = read('game/data/s5_shop_expansion.json')
    hats = read('game/data/s5_hat_fit.json')
    def png(path, image):
        out = output / path
        out.parent.mkdir(parents=True, exist_ok=True)
        image.save(out, optimize=True)
    def json_file(path, data):
        out = output / path
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(json.dumps(data, ensure_ascii=False, indent=2)+'\n', encoding='utf-8', newline='\r\n')
    def svg_file(path, art):
        out = output / path
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(art, encoding='utf-8', newline='\r\n')
    def source(path):
        sources[path] = DIGEST((ROOT/path).read_bytes())
        return ROOT/path
    source(f'{SOURCES}/generation.json')
    for actor, folder in ASSET_NAMES.items():
        base = f'{SOURCES}/{folder}'
        poses = {'concept': extract(source(base+'/concept.png'), (1, 1))[0]}
        for key, job, grid in [('b', 'battle', (4, 3)), ('m', 'movement', (4, 3)),
                               ('s', 'social', (4, 3)), ('r', 'rest', (3, 3))]:
            for index, image in enumerate(extract(source(f'{base}/{job}.png'), grid), 1):
                poses[key+str(index)] = image
        png(f'{ART}/portraits/{actor}.png', display_source(actor, poses['concept']))
        photo = Image.open(source(base+'/photo.png')).convert('RGB')
        png(f'{ART}/album/{actor}.png', ImageOps.fit(photo,(384,256),Image.Resampling.LANCZOS))
        looks = ['default'] + [id for id in SKINS if id.startswith(actor+'_')]
        for look in looks:
            tone = SKINS[look][1] if look != 'default' else None
            for context, clips in [('battle',BATTLE),('life',LIFE)]:
                key = f'{actor}/{look}/{context}'
                records = {}
                for clip, timeline in clips.items():
                    codes = timeline.split()
                    # Reuse the drawing order across resolutions and outfits.
                    cell = 128 if context == 'battle' else 512
                    sheet = Image.new('RGBA', (cell*len(codes),cell))
                    masks = Image.new('L', sheet.size)
                    records[clip] = {}
                    for i, code in enumerate(codes):
                        sprite, bounds = frame(poses[code], actor, code, cell)
                        sprite, mask = prepare_looks(sprite, bounds, actor, code, tone)
                        sheet.alpha_composite(sprite,(i*cell,0))
                        masks.paste(Image.fromarray(mask.astype(np.uint8)*255),(i*cell,0))
                        records[clip][str(i)] = pose_record(sprite,bounds,actor,code)
                    if look == 'default':
                        path = f'{ART}/{context}/{actor}/{clip}.png'
                        png(path, sheet if cell==128 else sheet.resize((128*len(codes),128), Image.Resampling.LANCZOS))
                        if cell == 512:
                            png(f'{ART}/life_hd/{actor}/{clip}.png',sheet)
                        if actor == 'claude':
                            png(f'{SHOP}/masks/{actor}/default/{context}/{clip}.png', masks.convert('RGB'))
                    elif look == 'claude_garden':
                        png(f'{SHOP}/skins/{actor}/{context}/{clip}.png',sheet)
                        png(f'{SHOP}/masks/{actor}/{look}/{context}/{clip}.png',masks.convert('RGB'))
                    else:
                        png(f'{DISGUISES}/{look}/{context}/{clip}.png',sheet)
                        if actor == 'claude':
                            png(f'{DISGUISES}/{look}/{context}/{clip}_mask.png',masks.convert('RGB'))
                    timelines[f'{actor}/{context}/{clip}'] = codes
                for data in (config, disguises, expansion):
                    if key in data['poses']:
                        data['poses'][key] = records
                if key in hats['crowns']:
                    hats['crowns'][key] = {clip:[record['head']['position'] for record in frames.values()]
                                           for clip, frames in records.items()}
                hat = hats['looks'][f'{actor}/{look}']
                hat['offset'] = [0, 1]
                hat['hat_width'] = 32 if actor == 'deepseek' else 33

    for name, symbol, hanging, arrow in [
        ('camp/hanging_deepseek','ball',True,False),('camp/hanging_claude','paper',True,False),
        ('ui/form_deepseek_fan','ball',False,True),('ui/form_deepseek_pool','ball',False,False),
        ('ui/upgrade_tidal_power','ball',False,False),('ui/upgrade_tidal_push','ball',False,True),
        ('ui/form_claude_fold','paper',False,False),('ui/form_claude_trap','paper',False,True),
    ]:
        svg_file(f'{ART}/{name}.svg',glyph(symbol,hanging,arrow))
    for actor in ACTORS:
        svg_file(f'{ART}/camp/island_{actor}.svg',island(actor))
    svg_file(f'{EXPANSION}/deepseek_fieldwear.svg',training_cap())
    png(f'{ART}/fx/tide_wave.png',effect('ball'))
    png(f'{ART}/fx/paper_seal.png',effect('paper'))

    catalog = read('game/data/s5_shop_catalog.json')
    for item in catalog['items'] + disguises['items']:
        if item['id'] in SKINS:
            item['name'] = SKINS[item['id']][0]
        elif item['id'] == 'claude_palette':
            item['name'] = '嫩叶虎斑'
    for item in expansion['items']:
        if item['id'] == 'deepseek_fieldwear':
            item['name'] = '田埂训练帽'
    for name, data in [('s5_cosmetic_art',config),('s5_shop_disguises',disguises),
                       ('s5_shop_catalog',catalog),('s5_shop_expansion',expansion),('s5_hat_fit',hats)]:
        json_file(f'game/data/{name}.json',data)
    for name,section in [('content','guardians'),('s5_rules','npc_added')]:
        data = read(f'game/data/{name}.json')
        for row in data[section]:
            if row['id'] in ACTORS:
                row.update(ACTORS[row['id']])
        if name == 's5_rules':
            for key, changes in RULE_TEXT.items():
                for row in data[key]:
                    row.update(changes.get(row['id'],{}))
        else:
            for row in data['levels'] + data['upgrades']:
                row.update(RULE_TEXT['levels'].get(row['id'],{}))
                upgrade = RULE_TEXT['upgrades_added'].get(row['id'],{})
                row.update(upgrade)
                if 'effect' in upgrade:
                    row['description'] = upgrade['effect']
        json_file(f'game/data/{name}.json',data)
    data = read('game/data/s5_balance_v2.json')
    balance_text = {}
    for row in data['guardians']:
        if row['id'] in ACTORS:
            row['name'] = ACTORS[row['id']]['name']
            row['skill']['name'] = '拍球震退' if row['id']=='deepseek' else '纸巾结界'
            balance_text[row['id']] = {'name':row['name'], 'skill_name':row['skill']['name']}
    for form in data['forms']:
        form.update({k:v for k,v in RULE_TEXT['forms_added'].get(form['id'],{}).items() if k=='name'})
    json_file('game/data/s5_balance_v2.json',data)
    runtime_data = {}
    for path in (output/'game').rglob('*'):
        if not path.is_file():
            continue
        rel = path.relative_to(output).as_posix()
        renewed = DIGEST(path.read_bytes())
        if rel in ('game/data/s5_balance_v2.json','game/data/s5_hat_fit.json'):
            runtime_data[rel] = renewed
        else:
            original = previous_approval.get(rel, {}).get('previous_sha256')
            if original is None:
                original = DIGEST((ROOT/rel).read_bytes())
            authored[rel] = {'previous_sha256': original, 'sha256': renewed}
    json_file(POLICY, {'actors':ACTORS,'rules_text':RULE_TEXT,'balance_text':balance_text,
                       'source_license':'Project-use ImageGen output from user-approved character concepts',
                       'provenance':'User-approved concepts, ImageGen pose masters, transparent crop and original colorways',
                       'sources':sources,'replacements':dict(sorted(authored.items())),
                       'runtime_data':runtime_data,'timelines':timelines})


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('output', type=Path, help='Empty staging directory, outside the game project')
    args = parser.parse_args()
    destination = args.output.resolve()
    if destination.is_relative_to(ROOT/'game') or (destination.exists() and any(destination.iterdir())):
        parser.error('Choose an empty staging directory outside game/')
    write(destination)
