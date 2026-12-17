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


def svg(width, height, shapes, defs=''):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}">'
            f'<defs>{defs}</defs>'
            f'<g stroke="{INK}" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">{shapes}</g></svg>\n')


def shade(hex_color, amount):
    """amount > 0 lightens toward cream, < 0 darkens toward ink."""
    value = hex_color.lstrip('#')
    r, g, b = (int(value[i:i + 2], 16) for i in (0, 2, 4))
    if amount >= 0:
        r = int(r + (252 - r) * amount)
        g = int(g + (246 - g) * amount)
        b = int(b + (228 - b) * amount)
    else:
        r = int(r * (1 + amount))
        g = int(g * (1 + amount))
        b = int(b * (1 + amount))
    return f'#{r:02x}{g:02x}{b:02x}'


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
    """The barn that every route ends on.

    Bought barns used to be flat blocks with a single fill, which read as
    stickers next to the painted map. This one keeps the same silhouette but
    carries a lit wall gradient, plank seams, stone footing, an eaves shadow and
    a door with its own grain, so it sits in the meadow instead of on it.
    """
    roof = [
        'M10 51L32 34L62 12L109 31L145 60L101 62L63 31L22 62Z',
        'M8 55Q21 50 36 26Q59 25 69 13Q86 25 114 30Q131 55 150 59L108 67L65 37L20 67Z',
        'M12 59L20 38L52 17L103 17L128 35L149 61L107 65L64 34L24 67Z',
        'M12 57L50 22L67 14Q92 23 113 37L145 62L104 64L64 37L22 67Z',
        'M11 58L33 29L68 13L109 29L148 60L106 66L65 39L22 67Z',
        'M9 58Q24 29 58 20L70 15Q110 25 146 60L104 66L66 39L24 67Z',
    ][index]
    wall_top = shade(light, .20)
    wall_mid = light
    wall_low = shade(main, .06)
    roof_hi = shade(main, .24)
    roof_lo = shade(deep, -.12)
    door = '#ae7c55'
    glass = shade('#fff0cb', -.04)
    defs = f'''
    <linearGradient id="wall" x1="0" y1="0" x2="0.18" y2="1">
      <stop offset="0" stop-color="{wall_top}"/><stop offset=".62" stop-color="{wall_mid}"/><stop offset="1" stop-color="{wall_low}"/>
    </linearGradient>
    <linearGradient id="roof" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="{roof_hi}"/><stop offset="1" stop-color="{roof_lo}"/>
    </linearGradient>
    <linearGradient id="door" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0" stop-color="{shade(door, .18)}"/><stop offset="1" stop-color="{shade(door, -.16)}"/>
    </linearGradient>
    '''
    return svg(160, 120, f'''
    <ellipse cx="83" cy="106" rx="70" ry="11" fill="{SHADOW}" opacity=".24" stroke="none"/>
    <path d="M14 97L109 98L144 87L144 101L111 113L14 109Z" fill="{shade('#af947a', -.05)}"/>
    <path d="M24 100l9 1m13-1 11 1m11 0 11 1m10-2 12 1" stroke="{shade('#af947a', -.28)}" stroke-width="1.3" opacity=".75" fill="none"/>
    <path d="M103 49L137 51L137 95L103 105Z" fill="{shade(main, -.16)}"/>
    <path d="M19 55L63 33L104 55V104L19 101Z" fill="url(#wall)"/>
    <path d="M19 69h85M19 83h85M19 96h85" stroke="{shade(main, -.18)}" stroke-width="1.1" opacity=".45" fill="none"/>
    <path d="{roof}" fill="url(#roof)"/>
    <path d="M23 55L63 31L104 57M18 61l45-29 45 26" stroke="{shade(deep, -.14)}" stroke-width="1.2" opacity=".55" fill="none"/>
    <path d="M36 49l29-19m11 9 26-2m-77 20 31-21" stroke="{shade(main, .12)}" stroke-width="1.1" opacity=".4" fill="none"/>
    <path d="M20 60L64 34L105 60L104 66L64 40L20 66Z" fill="{shade(deep, -.20)}" stroke="none" opacity=".32"/>
    <path d="M49 101V79Q49 66 62 66Q76 66 76 80V103Z" fill="url(#door)"/>
    <path d="M62 70v31m-8-20 16 16m0-16-16 15" fill="none" stroke="{shade(door, -.32)}" stroke-width="1.2"/>
    <path d="M49 78Q49 66 62 66Q76 66 76 78" fill="none" stroke="{shade(door, .26)}" stroke-width="1.3" opacity=".65"/>
    <circle cx="70" cy="89" r="1.5" fill="{shade(deep, -.22)}" stroke="none"/>
    <rect x="28" y="74" width="15" height="15" rx="2" fill="{glass}"/>
    <path d="M35.5 74v15M28 81.5h15" stroke="{shade(deep, -.06)}" stroke-width="1.2"/>
    <path d="M29 75l5 5" stroke="#ffffff" stroke-width="1.1" opacity=".5" fill="none"/>
    <path d="M96 56c1 5 3 7 3 11" fill="none" stroke="{shade(deep, -.2)}" stroke-width="1.1"/>
    <path d="M99 67q-4 6 0 9q4-3 0-9Z" fill="#c9603f" stroke-width="1.1"/>
    <circle cx="63" cy="52" r="10" fill="{shade(light, .34)}"/>{badge(index, main, 63, 52)}
    ''', defs)


def straw_cart():
    """Keep the two-wheel silhouette and painted straw color of scene_cart_straw."""
    defs = '''
    <linearGradient id="rim" x1="0%" y1="0%" x2="15%" y2="100%"><stop stop-color="#f5deb3"/><stop offset="1" stop-color="#bd8955"/></linearGradient>
    <linearGradient id="wood" x1="0%" y1="0%" x2="14%" y2="100%"><stop stop-color="#ddac75"/><stop offset=".49" stop-color="#c99462"/><stop offset="1" stop-color="#a47047"/></linearGradient>
    <radialGradient id="tyre" cx="36%" cy="32%" r="75%"><stop stop-color="#b28458"/><stop offset=".7" stop-color="#8b5f40"/><stop offset="1" stop-color="#5a412e"/></radialGradient>
    <radialGradient id="ground"><stop stop-color="#65452c" stop-opacity=".27"/><stop offset="1" stop-color="#65452c" stop-opacity="0"/></radialGradient>
    '''
    wheels = ''.join(f'''
      <g transform="translate({x} {y})">
        <circle r="{r}" fill="url(#tyre)" stroke="#705138" stroke-width="1.4"/>
        <circle r="{r - 3.7}" fill="#c99c68" stroke="#8f653f" stroke-width="1.1"/>
        <path d="M0-8v16m-8-8h16m-14-6 12 12m0-12-12 12" stroke="#846443" opacity=".7" stroke-width="1.7"/>
        <path d="M-10 0q0-8 9-10" fill="none" stroke="#ecd5a2" opacity=".72" stroke-width="1.3"/>
        <circle r="3.5" fill="#e0b26d" stroke="#815937" stroke-width="1.2"/>
      </g>''' for x, y, r in [(36, 79, 13), (88, 76, 12)])
    return svg(132, 104, f'''
    <ellipse cx="62" cy="101" rx="49" ry="3" fill="url(#ground)" stroke="none"/>
    <g transform="translate(0 9)">
    <g stroke-width="1.55" stroke="#826247">
      <path d="M89 65L117 52Q123 48 125 53Q127 56 123 58L94 73Z" fill="#af8055"/>
      <path d="M105 60L121 53" fill="none" stroke="#e1bc83" stroke-width="1.2"/>
      <path d="M17 39Q45 29 99 36l4 12-80 6Z" fill="#916347"/>
      <path d="M27 44q-4-9 1-13q5-3 9 3q-2-8 3-10q7 0 9 10l-5 9m19-4q-2-8 2-16q5-2 6 8q3-7 8-6q5 2 1 13" fill="#8ea467" stroke="#728653" stroke-width="1.3"/>
      <path d="M40 44q-1-9 7-15q5-3 11 0q6 2 6 10q-7 8-24 5Zm26-3q-2-8 7-10q9-2 12 7q-4 8-19 3Z" fill="#ead5a9" stroke="#ae904f" stroke-width="1.15"/>
      <path d="M76 40q0-6 4-9q5-2 9 2q4-7 10-4q3 6-2 11Z" fill="#a2af70" stroke="#7f8e5c" stroke-width="1.15"/>
      <path d="M19 42L28 72q33 8 68-3l10-29Z" fill="url(#wood)"/>
      <path d="M26 62Q57 71 99 58l-3 11q-37 11-68 3Z" fill="#9a6a44" opacity=".43" stroke="none"/>
      <path d="M22 49q32 10 81 0l3-9q-49 9-87 2Z" fill="url(#rim)"/>
      <path d="M23 45q35 9 77-2M31 58q8 3 18 3m27-3 20-5M32 68q11 3 19 2m18 0q12-1 21-4" fill="none" stroke="#f8d8a3" opacity=".69" stroke-width=".95"/>
      <path d="M25 55Q58 64 101 52M28 65Q57 74 97 62" fill="none" stroke="#905e37" opacity=".66" stroke-width="1.1"/>
      <path d="M30 51l4 20m56-23-4 22" fill="none" stroke="#826042" stroke-width="2.2" opacity=".58"/>
      <path d="M48 59q11-1 20-3q5 2 6 7q-2 6-11 7q-9 0-16-3Z" fill="#ead09a" stroke="#9e774d" stroke-width="1.2"/>
      <path d="M61 65q-7-3-5-7q2-2 5 2q5-4 6 0q0 3-6 5Z" fill="#9a7046" stroke="none"/>
      <circle cx="32" cy="56" r="1.3" fill="#e8c48e" stroke="#9a7046" stroke-width=".7"/><circle cx="89" cy="53" r="1.3" fill="#e8c48e" stroke="#9a7046" stroke-width=".7"/>
    </g>
{wheels}
    </g>
    ''', defs)


def straw_basket():
    """A woven counterpart, with a grounded bottom and the original arched handle."""
    defs = '''
    <linearGradient id="weave" x1="10%" y1="0%" x2="25%" y2="100%"><stop stop-color="#e7c184"/><stop offset=".52" stop-color="#cc9a64"/><stop offset="1" stop-color="#9b6c45"/></linearGradient>
    <linearGradient id="wicker-rim" x1="0%" y1="0%" x2="18%" y2="100%"><stop stop-color="#f5dcb1"/><stop offset="1" stop-color="#b68a55"/></linearGradient>
    <radialGradient id="ground"><stop stop-color="#65452c" stop-opacity=".26"/><stop offset="1" stop-color="#65452c" stop-opacity="0"/></radialGradient>
    '''
    strands = ''.join(f'<path d="M{x} {50 + abs(56-x) * .06:.1f}q{(56-x) * .08:.1f} 14 {(56-x) * .23:.1f} 27"/>' for x in range(28, 89, 6))
    return svg(112, 100, f'''
    <ellipse cx="56" cy="89" rx="43" ry="9" fill="url(#ground)" stroke="none"/>
    <g stroke="#836243" stroke-width="1.55">
      <path d="M22 52C20 23 34 10 55 12Q86 10 91 50" fill="none" stroke="#886340" stroke-width="7"/>
      <path d="M22 50C22 26 35 12 55 13Q82 12 89 47" fill="none" stroke="#c39462" stroke-width="4.3"/>
      <path d="M23 42Q31 14 54 13Q82 13 87 40" fill="none" stroke="#efd0a0" stroke-width="1.2" opacity=".8"/>
      <path d="m24 37 4 1m0-9 4 2m1-10 4 3m3-9 3 3m7-6 1 4m8-4-1 4m10-1-2 4m9-1-2 4m8 2-3 3m9 3-3 2" stroke="#8d704e" stroke-width="1" fill="none"/>
      <ellipse cx="56" cy="47" rx="43" ry="14" fill="#a87c4e"/>
      <ellipse cx="56" cy="47" rx="37" ry="10" fill="#866040" stroke-width="1.2"/>
      <path d="M31 47q-9-1-11-7q5-3 12 3q-5-8 1-10q5 1 8 9q-1-11 6-10q4 3 0 13m19-3q0-8 7-8q5 4 1 8q5-9 13-6q3 4-6 9l-11 3" fill="#9fb478" stroke="#788951" stroke-width="1.15"/>
      <path d="M29 52q-6-10 1-12q7-3 10 0q8-5 15 2q8-8 15-1q3-3 9 0q5 4 1 10Z" fill="#edcc97" stroke="#aa874f" stroke-width="1.15"/>
      <path d="M12 49Q52 62 100 48L92 72Q88 84 64 87Q36 89 22 79Z" fill="url(#weave)"/>
      <path d="M20 67q32 18 74-3l-4 12q-25 18-65 5Z" fill="#9e6844" opacity=".26" stroke="none"/>
      <g stroke="#805839" stroke-width="1.1" fill="none" opacity=".40">{strands}</g>
      <path d="M18 60Q54 73 96 59m-76 8q36 15 74-1m-70 8q33 14 66-2m-59 8q30 8 53-3" fill="none" stroke="#a57348" stroke-width="1.3"/>
      <path d="M19 62q8 3 17 5m3 0 11 2m17 0 11-2m3-1 11-3m-69 6q14 6 28 7m15 0q11-1 21-5m-55 9q21 8 48-1" fill="none" stroke="#f0cf91" stroke-width=".95" opacity=".75"/>
      <path d="M13 46Q56 59 99 45l.5 6q-36 17-85 4Z" fill="url(#wicker-rim)"/>
      <path d="m20 50 3 5m5-2 3 5m6-3 3 5m7-4 3 5m7-4 3 4m7-5 3 4m7-5 3 4m7-6 3 4m5-7 3 4" fill="none" stroke="#a87a4c" stroke-width="1" opacity=".66"/>
      <path d="M51 62q4-1 10-1l3 11q-7 3-15 0Z" fill="#ead1a3" stroke="#996e42" stroke-width="1.05"/>
      <path d="M56 69q-5-2-3-4q2-2 3 0q3-3 4-1q1 3-4 5Z" fill="#a4744c" stroke="none"/>
    </g>
    ''', defs)


def scene_finish(parts, index, kind):
    """Keep painted wood and wicker construction, with original shop palette families."""
    if index == 0:
        return parts
    # Body-light, half-tone, side shade, rim-light, rim-shade, wood seam, and gold cloth.
    colors = [
        ('#b6c482', '#94a86e', '#657954', '#ede9b9', '#a8a26d', '#708451', '#e4e6a9'),
        ('#9fbcc4', '#7fa4b0', '#527b8a', '#e8eece', '#98b7b1', '#557d86', '#d9eac6'),
        ('#d09b98', '#b68086', '#82566a', '#f6dec9', '#bf8a87', '#8c5e66', '#efd1b3'),
    ][index - 1]
    body_hi, body_mid, body_low, rim_hi, rim_low, seam, cloth = colors
    if kind == 'cart':
        # Face paint stays on the planks; wheel tread and shaft remain natural wood.
        palette = dict(zip(('#ddac75', '#c99462', '#a47047', '#f5deb3', '#bd8955',
                            '#905e37', '#ead09a', '#f8d8a3', '#9a6a44'),
                           (body_hi, body_mid, body_low, rim_hi, rim_low,
                            seam, cloth, rim_hi, seam)))
        old = 'M61 65q-7-3-5-7q2-2 5 2q5-4 6 0q0 3-6 5Z'
        new = [
            'M57 64q-1-7 9-6q0 6-7 6l-3 2 0-1Z',
            'M61 56q9 6 2 9q-3 1-5-2q-1-2 3-7Z',
            'M61 61a2.5 2.5 0 1 1-5 0a2.5 2.5 0 1 1 5 0Zm5 0a2 2 0 1 1-4 0a2 2 0 1 1 4 0Zm-6-3q1-4 5-3q0 3-5 3Z',
        ][index - 1]
        mark = '#9a7046'
    else:
        palette = dict(zip(('#e7c184', '#cc9a64', '#9b6c45', '#f5dcb1', '#b68a55',
                            '#a57348', '#ead1a3', '#f0cf91', '#c39462', '#efd0a0', '#886340'),
                           (body_hi, body_mid, body_low, rim_hi, rim_low,
                            seam, cloth, rim_hi, rim_low, rim_hi, body_low)))
        old = 'M56 69q-5-2-3-4q2-2 3 0q3-3 4-1q1 3-4 5Z'
        new = [
            'M52 68q-1-5 8-5q0 6-7 6l-2 1 0-1Z',
            'M56 63q6 5 1 7q-3 1-4-2q0-2 3-5Z',
            'M55.5 67a1.9 1.9 0 1 1-3.8 0a1.9 1.9 0 1 1 3.8 0Zm4.8 0a1.9 1.9 0 1 1-3.8 0a1.9 1.9 0 1 1 3.8 0Zm-5.1-2q1-3 4-3q0 3-4 3Z',
        ][index - 1]
        mark = '#a4744c'
    for before, after in palette.items():
        parts = parts.replace(before, after)
    return parts.replace(f'd="{old}" fill="{mark}"', f'd="{new}" fill="{body_low}"')


def cart(index, _main, _light, _deep):
    return scene_finish(straw_cart(), index, "cart")


def basket(index, _main, _light, _deep):
    return scene_finish(straw_basket(), index, "basket")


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
