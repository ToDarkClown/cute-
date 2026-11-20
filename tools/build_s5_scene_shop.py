"""Draw and register the static scene collection with the project's vector palette."""
import hashlib
from pathlib import Path

from prepare_s5_shop_art import GAME, ROOT, write

FOLDER = 'assets/garden_guard_s5_scene_shop'
CATALOG = 'data/s5_shop_scenes.json'
PALETTES = [
    ('straw', '稻草', '#d4a36e', '#f4dbab', '#a66e46'),
    ('moss', '苔绿', '#87a36b', '#e1eab8', '#587453'),
    ('river', '溪蓝', '#79a5b3', '#daeef0', '#4a7589'),
    ('berry', '莓红', '#b67882', '#fae3ca', '#8f4b61'),
    ('plum', '暮紫', '#9886aa', '#eadcf0', '#705c89'),
    ('honey', '蜜橙', '#d8a25d', '#ffe6a3', '#aa673d'),
]
INK = '#694a38'
SHADOW = '#584434'
CROPS = {
    'daikon': '<path d="M59 40Q39 37 41 54Q43 72 61 73l10-10Q78 43 59 40Z" fill="#fff3e1"/><path d="M57 42Q38 32 45 24Q61 24 61 39Q66 23 78 26Q83 34 62 43Z" fill="#85aa65"/>',
    'leafy': '<path d="M61 72Q26 58 39 39Q50 33 56 43Q51 22 66 24Q80 25 72 43Q93 35 85 54Q78 68 61 72Z" fill="#99b96b"/><path d="M62 68L66 35M64 55l-14-8m14 14 13-10" fill="none"/>',
    'edamame': '<path d="M38 65Q47 30 82 33Q89 59 65 68Q46 79 38 65Z" fill="#88ad63"/><path d="M45 65Q60 62 77 40" fill="none"/><circle cx="58" cy="56" r="5" fill="#cce396"/><circle cx="71" cy="47" r="5" fill="#cce396"/>',
}


def svg(width, height, shapes):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}">'
            f'<g stroke="{INK}" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round">{shapes}</g></svg>\n')


def badge(index, color, x, y):
    ornaments = [
        '<path d="M-9 3Q-5-11 1-3Q8-11 9-4Q10 4 0 9Z"/>',
        '<path d="M-9 6Q-8-8 9-9Q8 7-9 6Z"/><path d="m-8 7 13-12" fill="none"/>',
        '<path d="M0-10Q14 3 6 8Q-7 13-8 4Q-9 0 0-10Z"/>',
        '<circle cx="-4" cy="3" r="5"/><circle cx="4" cy="3" r="5"/><path d="M0-3q1-7 8-5" fill="none"/>',
        '<path d="m0-10 3 7 8 3-8 3-3 7-3-7-8-3 8-3Z"/>',
        '<path d="m-8-4 8-5 8 5v8l-8 5-8-5Z"/><path d="M-4-2h8M-4 3h8" fill="none"/>',
    ]
    return f'<g transform="translate({x} {y})" fill="{color}" stroke-width="1.5">{ornaments[index]}</g>'


def plot(index, main, light, deep):
    return svg(144, 72, f'''
    <ellipse cx="73" cy="61" rx="63" ry="9" fill="{SHADOW}" opacity=".20" stroke="none"/>
    <path d="M7 32L22 20L123 20L137 32L130 55Q72 67 14 55Z" fill="{deep}"/>
    <path d="M7 32L21 17L123 17L137 32Q72 45 7 32Z" fill="{light}"/>
    <path d="M19 31L26 22H119L127 31Q72 40 19 31Z" fill="#976b4d"/>
    <path d="M32 26q16 6 32 1m9 0q19 5 37-1m-82 7q43 10 88 0" stroke="#bc9069" stroke-width="1.8" fill="none"/>
    <path d="M12 41Q72 53 133 41L130 52Q73 64 15 52Z" fill="{main}"/>
    <path d="M30 45v10m22-6v11m42-11v11m22-15v10" opacity=".55" stroke-width="1.5"/>
    {badge(index,light,72,51)}
    ''')


def seed(index, main, light, deep, crop):
    return svg(120, 100, f'''
    <ellipse cx="61" cy="91" rx="32" ry="6" fill="{SHADOW}" opacity=".17" stroke="none"/>
    <path d="M26 14L91 14L94 88Q59 97 25 88Z" fill="{main}"/>
    <path d="M26 14L91 14L87 27Q60 32 27 27Z" fill="{light}"/>
    <path d="M33 83Q59 91 88 83L94 88Q59 97 25 88Z" fill="{deep}"/>
    <path d="M33 18l2 5m10-5v5m10-5v5m10-5v5m10-5v5m10-5v5" stroke-width="1.4"/>
    <path d="M34 39Q60 32 85 39V77Q61 84 34 77Z" fill="#fff2d6" stroke-width="1.8"/>
    <g transform="translate(13 15) scale(.78)" stroke-width="2">{CROPS[crop]}</g>
    {badge(index,light,90,34)}
    ''')


def warehouse(index, main, light, deep):
    roof = [
        'M10 51L32 34L62 12L109 31L145 60L101 62L63 31L22 62Z',
        'M8 55Q21 50 36 26Q59 25 69 13Q86 25 114 30Q131 55 150 59L108 67L65 37L20 67Z',
        'M12 59L20 38L52 17L103 17L128 35L149 61L107 65L64 34L24 67Z',
        'M12 57L50 22L67 14Q92 23 113 37L145 62L104 64L64 37L22 67Z',
        'M11 58L33 29L68 13L109 29L148 60L106 66L65 39L22 67Z',
        'M9 58Q24 29 58 20L70 15Q110 25 146 60L104 66L66 39L24 67Z',
    ][index]
    return svg(160, 120, f'''
    <ellipse cx="83" cy="105" rx="70" ry="12" fill="{SHADOW}" opacity=".22" stroke="none"/>
    <path d="M14 97L109 98L144 87L144 101L111 113L14 109Z" fill="#af947a"/>
    <path d="M103 49L137 51L137 95L103 105Z" fill="{main}"/>
    <path d="M19 55L63 33L104 55V104L19 101Z" fill="{light}"/>
    <path d="{roof}" fill="{main}"/>
    <path d="M21 61L64 30L105 60L143 58M40 45l32-23m23 26 28-1" fill="none" stroke="{deep}"/>
    <path d="M24 66V97M99 67V101M73 67H99M105 78l31-7M104 88l33-9" fill="none" stroke="{deep}"/>
    <path d="M49 101V79Q49 66 62 66Q76 66 76 80V103Z" fill="#ae7c55"/>
    <path d="M62 69v32m-9-22 19 19m0-19-19 18" fill="none" stroke-width="1.5"/>
    <rect x="29" y="75" width="13" height="13" rx="2" fill="{deep}"/>
    <path d="M35 76v11m-5-5h11" stroke="{light}" stroke-width="1.5"/>
    <circle cx="63" cy="55" r="11" fill="#fff0cb"/>{badge(index,main,63,55)}
    ''')


def cart(index, main, light, deep):
    return svg(132, 104, f'''
    <ellipse cx="66" cy="86" rx="52" ry="11" fill="{SHADOW}" opacity=".20" stroke="none"/>
    <path d="M96 63l27-12 5 8-27 16Z" fill="#b48a62"/>
    <path d="M20 40Q22 27 37 28Q42 15 55 23Q66 14 75 25Q90 21 101 43Z" fill="#afc98a"/>
    <path d="M12 42L105 40L97 73L25 76Z" fill="{main}"/>
    <path d="M14 49Q56 56 102 46L100 54Q58 64 17 56Z" fill="{light}"/>
    <path d="M29 61v9m20-7v9m21-10v9m17-13v10" stroke="{deep}"/>
    <circle cx="39" cy="78" r="13" fill="#a37b58"/><circle cx="88" cy="77" r="13" fill="#a37b58"/>
    <path d="M31 78h16m-8-8v16m-7-14 14 12m-1-12-12 12M80 77h16m-8-8v16m-6-14 12 12m0-12-12 12" stroke="{light}" stroke-width="1.5"/>
    {badge(index,light,64,64)}
    ''')


def basket(index, main, light, deep):
    return svg(112, 100, f'''
    <ellipse cx="56" cy="86" rx="43" ry="9" fill="{SHADOW}" opacity=".18" stroke="none"/>
    <path d="M23 49Q25 13 55 13Q86 13 90 48" fill="none" stroke="{deep}" stroke-width="7"/>
    <path d="M18 50Q18 40 31 40Q33 28 48 34Q63 24 76 35Q95 36 96 50Z" fill="#a7c47f"/>
    <path d="M11 48Q56 36 102 48L91 80Q56 96 22 80Z" fill="{main}"/>
    <path d="M11 47Q56 43 102 47L100 55Q57 62 14 55Z" fill="{light}"/>
    <path d="M18 64Q58 72 96 63M21 74Q58 84 92 73M32 56l5 24m13-22v25m14-26v26m15-27-5 25" stroke="{deep}" stroke-width="1.5" fill="none"/>
    {badge(index,light,56,68)}
    ''')


def main():
    targets = {
        'scene_plot': {'name': '田地', 'fallback': {'default': 'planter'}},
        'scene_seed': {'name': '种子', 'fallback': {crop: f'crop_{crop}' for crop in CROPS}},
        'scene_home': {'name': '仓库 · 老家', 'fallback': {'default': 'granary'}},
        'scene_cart': {'name': '运菜车', 'fallback': {'default': 's5_cart_ok', 'damaged': 's5_cart_broken'}},
        'scene_basket': {'name': '粮筐', 'fallback': {'default': 's5_basket_ok', 'damaged': 's5_basket_hurt'}},
    }
    groups = [(plot, 6, 18, '田地'), (seed, 6, 12, '种袋'), (warehouse, 6, 30, '仓库'),
              (cart, 4, 24, '运菜车'), (basket, 4, 18, '粮筐')]
    items, visuals, assets = [], {}, {}
    for target, (draw, count, price, noun) in zip(targets, groups):
        for index, (variant, name, main_color, light, deep) in enumerate(PALETTES[:count]):
            product = f'{target}_{variant}'
            items.append({'id': product, 'name': name + noun, 'kind': 'scene',
                          'slot': 'skin', 'price': price, 'targets': [target]})
            versions = CROPS if draw is seed else ['default']
            variants = {}
            for part in versions:
                suffix = f'_{part}' if draw is seed else ''
                path = f'{FOLDER}/{product}{suffix}.svg'
                contents = (draw(index, main_color, light, deep, part) if draw is seed
                            else draw(index, main_color, light, deep)).encode('utf8')
                destination = GAME / path
                destination.parent.mkdir(parents=True, exist_ok=True)
                destination.write_bytes(contents)
                assets[path] = hashlib.sha256(contents).hexdigest()
                variants[part] = f'res://{path}'
            visuals[product] = {'texture': variants.get('daikon', variants.get('default')), 'variants': variants}
    write(GAME / CATALOG, {'version': 1, 'targets': targets, 'items': items, 'visuals': visuals})
    write(ROOT / 'tools/policy_garden_guard_s5_scene_shop.json', {
        'catalog_sha256': hashlib.sha256((GAME / CATALOG).read_bytes()).hexdigest(),
        'provenance': 'Original scene art drawn in tools/build_s5_scene_shop.py for this project',
        'images': assets,
    })


if __name__ == '__main__':
    main()
