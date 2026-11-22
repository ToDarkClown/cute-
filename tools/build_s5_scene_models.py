"""Draw the original scene silhouettes and register their game assets."""
from build_s5_scene_shop import CROPS, GAME, ROOT, SHADOW, svg, write
from hashlib import sha256

FOLDER = 'assets/garden_guard_s5_scene_models'
CATALOG = 'data/s5_shop_scene_models.json'
POLICY = 'tools/policy_garden_guard_s5_scene_models.json'


def soil(x, y, scale=1):
    return f'''<g transform="translate({x} {y}) scale({scale})">
    <path d="M-60 19L-42-15Q-6-21 43-15L61 19L50 27Q0 35-52 26Z" fill="#99704d"/>
    <path d="M-60 19L-43-15Q-7-22 43-15L61 19Q6 28-60 19Z" fill="#c89965"/>
    <path d="M-53 15Q-40 10-32-12M-28 18Q-19 12-15-14M-3 20Q3 10 3-14M23 20Q26 9 22-13M49 18Q49 12 39-11" fill="none" stroke="#8a5f41" stroke-width="3"/>
    <path d="M-43 14l9-14m14 15 5-12m20 14 2-15m22 14-2-11" fill="none" stroke="#e4b582" stroke-width="1.7"/>
    </g>'''


def wheel(x, y, radius, tire='#805a49', hub='#f9d495'):
    return f'''<g transform="translate({x} {y}) scale({radius / 14})">
    <circle r="14" fill="{tire}"/><circle r="9" fill="#bd9068" stroke-width="1.5"/>
    <path d="M-7-5L7 5M-7 5L7-5M0-8V8" fill="none" stroke="{hub}" stroke-width="2"/>
    <circle r="3" fill="{hub}" stroke-width="1.5"/></g>'''


def vegetables(x, y, scale=1):
    return f'''<g transform="translate({x} {y}) scale({scale})" stroke-width="2.2">
    <path d="M-25 6Q-26-6-17-7Q-17-16-9-13Q-3-22 4-11Q12-16 16-7Q29-8 29 6Z" fill="#92b26b"/>
    <path d="M-16 3Q-10-3-10-9M5 5V-9M19 3l-3-6" fill="none" stroke="#607e53"/>
    <path d="M-24 5Q-28-7-18-7Q-5-7-7 5L-13 13Z" fill="#faaf76"/>
    <path d="M9 5Q8-5 17-5Q27-5 26 5L21 12Z" fill="#ffe4bd"/></g>'''


def ground(width, height, body, bottom, spread):
    return svg(width, height, f'''<ellipse cx="{width / 2}" cy="{bottom}" rx="{spread}" ry="5"
        fill="{SHADOW}" opacity=".17" stroke="none"/>{body}''')


DEFAULT_FIELD = '''
<path d="M7 51L20 35L120 33L138 50L131 59L107 62L37 62L11 58Z" fill="#aab477"/>
''' + soil(72, 36, .95) + '''
<path d="M15 51l4-4 4 4-2 3-5 0Zm104 6 4-4 5 2-2 4h-6Z" fill="#c7b996" stroke-width="1.4"/>
<path d="M7 53l2-7 3 6m118-3 3-7 3 7m-105 10 3-4 3 4" fill="none" stroke="#718453" stroke-width="1.6"/>
<path d="M41 54l3-3m35 6 3-4m23-25 3-2m-69 6 3-2" fill="none" stroke="#f0cc9c" stroke-width="1.5"/>
'''

PLOTS = [
    ('terraces', '溪谷梯田', '''
    <path d="M9 58L23 29L50 12L122 12L130 26L137 33L130 57Q74 73 9 58Z" fill="#879266"/>
    <path d="M29 31l20-17h69l12 17-30 9-66 0Z" fill="#b68855"/>
    <path d="M29 31l5 9h66l30-9-3 11-26 10H26Z" fill="#d9bc8c"/>
    <path d="M12 53l17-14 70 1 30-8-5 19-27 11-66 1Z" fill="#c69965"/>
    <path d="M13 53l18 10h66l27-12-2 9-25 7H29L10 60Z" fill="#e2cba2"/>
    <path d="M51 29l10-12m12 14 10-14m12 13 10-11M32 56l15-12m9 16 15-16m8 16 16-15m8 11 13-13" fill="none" stroke="#8d5e42" stroke-width="2.4"/>
    <path d="M116 18q18 6 8 18l-11 5 4 8-8 6-6-9 10-12-3-13Z" fill="#92c6cb"/>
    '''),
    ('keyhole', '钥匙孔菜园', '''
    <path d="M16 43Q18 10 71 9Q126 8 130 41Q126 62 98 67H46Q20 62 16 43Z" fill="#ad9b81"/>
    <path d="M16 38Q22 8 71 8Q118 7 130 38Q123 59 98 60H46Q23 57 16 38Z" fill="#dbcbad"/>
    <path d="M26 38Q31 15 71 15Q110 15 120 38Q113 54 87 54L81 39Q96 31 82 25Q68 17 60 28Q53 35 65 39L59 55Q32 52 26 38Z" fill="#bc8657"/>
    <path d="M36 36q9-11 21-12m-18 22 15-8m32-15q12 3 22 13m-16 1 13 8" fill="none" stroke="#87583b" stroke-width="3"/>
    <path d="M51 57v8m-19-12v7m59-3v8m17-12v8m11-42 5 7M29 18l-6 8" fill="none" stroke="#a69375"/>
    '''),
    ('canals', '十字水渠田', '''
    <path d="M12 34L28 11H117L135 34L126 61Q73 67 20 59Z" fill="#8a9d62"/>
    <path d="M12 34L28 11H117L135 34L126 53Q73 60 20 53Z" fill="#abbd79"/>
    <path d="M21 33L33 16H113L125 34L119 48H25Z" fill="#bc9060"/>
    <path d="M67 16h10l-1 13h46l3 7H76v13H65l1-13H22l4-7h40Z" fill="#88c2cb"/>
    <path d="M36 26l6-7m8 7 5-7m30 7 2-7m13 7v-7M35 46l4-7m11 7 3-7m32 7-2-7m17 7-4-7" fill="none" stroke="#82583c"/>
    <path d="M59 30h24v6H59Z" fill="#ead5ab" stroke-width="1.4"/><path d="M66 31v4m7-4v4" fill="none" stroke-width="1.3"/>
    '''),
    ('hotbed', '半棚暖床', soil(72, 37, 1) + '''
    <path d="M17 52L17 34Q20 11 38 11L92 7Q72 8 63 35v10Z" fill="#a9d4ca" fill-opacity=".82"/>
    <path d="M17 34L63 29Q72 9 92 7L38 11Q23 12 17 34Z" fill="#deeee1" fill-opacity=".86"/>
    <path d="M36 47V30q6-18 18-20M17 34l46-5m-40-4 43-6" fill="none" stroke="#6e9d8f" stroke-width="2"/>
    <path d="M64 46v-9Q69 12 89 8Q104 6 108 25" fill="none" stroke="#e9e4c6" stroke-width="4"/>
    <path d="M103 43l13-7m-28 13 12-9" fill="none" stroke="#8a5f41"/>
    '''),
    ('stump', '树墩菜圃', '''
    <path d="M15 32Q14 16 69 13Q129 11 131 32L126 56L138 62L115 61L103 67H47L35 63L7 64L21 55Z" fill="#9d6547"/>
    <path d="M16 32Q15 15 70 13Q124 12 131 32Q114 48 68 49Q25 46 16 32Z" fill="#e3b282"/>
    <path d="M29 31Q31 19 71 19Q113 18 119 31Q103 41 70 42Q43 40 29 31Z" fill="#ad794f"/>
    <path d="M48 35l8-11m10 14 8-14m11 14 8-13m-68 14 5 15m13-9 5 15m21-11v15m17-16 4 12m23-19-2 13" fill="none" stroke="#795339"/>
    <path d="M17 53q13-9 21 2l-2 7-19 1-8-2Z" fill="#9cac6b"/>
    '''),
    ('sundial', '向日轮作圃', '''
    <path d="M74 8Q93 10 103 17Q126 18 133 36Q140 54 115 62Q83 73 52 66Q20 66 9 49Q4 31 26 21Q46 7 74 8Z" fill="#dfb474"/>
    <path d="M72 15Q112 15 124 38Q128 58 73 62Q23 58 19 40Q19 22 72 15Z" fill="#b68150"/>
    <path d="M71 38L108 23M71 38l47 12M71 38l11 22M71 38l-24 21M71 38 25 45M71 38 36 25M71 38l-4-22" fill="none" stroke="#f0c18a" stroke-width="3.5"/>
    <ellipse cx="71" cy="38" rx="12" ry="7" fill="#e8d2a1"/><path d="m65 37 9-13 3 14Z" fill="#a78f67"/>
    <path d="M46 30l6 2m47 10 6 1m-46 8 5-4m36-17 6-1m-22 21 2 4" fill="none" stroke="#83583a" stroke-width="2"/>
    '''),
]

# The inset on each vessel uses the same crop silhouettes as the first collection.
SEEDS = [
    ('sack', '束口麻布种袋', (31, 42, .50), '''
    <path d="M42 21L32 11Q40 8 58 13Q67 5 87 9L78 23Q100 42 99 76Q95 94 61 93Q23 92 21 76Q21 43 42 21Z" fill="#c7a572"/>
    <path d="M43 21Q59 26 79 21L80 28Q61 32 40 28Z" fill="#e0bd72"/>
    <path d="M75 27q21 8 20 18-15 1-20-18l-2 18" fill="none"/><path d="M28 72q9 17 32 16m28-43 4 14" fill="none" stroke="#9c7750"/>
    <path d="M40 44Q60 40 82 44v34Q61 84 39 78Z" fill="#faebc5"/>
    '''),
    ('jar', '玻璃种子罐', (32, 36, .49), '''
    <path d="M38 23H82v9q16 7 16 18v30Q98 91 86 92H34Q22 91 22 80V48q1-11 16-16Z" fill="#a5d0c7"/>
    <path d="M27 59Q59 71 93 57V80Q93 87 86 87H34q-7 0-7-7Z" fill="#dbb982"/>
    <path d="M36 15q24-8 48 0l-4 16H40Z" fill="#b68760"/><path d="M34 23H86v9H34Z" fill="#e3bd82"/>
    <path d="M30 49v15m58-18 2 7" fill="none" stroke="#e5f4df" stroke-width="3"/>
    <rect x="39" y="44" width="42" height="32" rx="8" fill="#fff2d5"/>
    '''),
    ('envelope', '种子邮封', (33, 31, .45), '''
    <path d="M11 31Q13 26 19 26L102 20Q109 21 111 29l-1 47q-1 5-7 6l-83 7q-8 0-9-7Z" fill="#ebbf95"/>
    <path d="m13 79 36-33 20 0 40 28M12 31l45 34 51-39" fill="#fae7c2"/>
    <path d="m13 32 45 31 50-39-10-3-82 6Z" fill="#f6d6ac"/>
    <path d="M19 34l10-1m-9 7 10-1m63 24 9-1m-9 7 9-1" fill="none" stroke="#ad7460" stroke-width="1.5"/>
    <circle cx="60" cy="54" r="18" fill="#d89482"/>
    '''),
    ('tin', '掀盖种子铁盒', (31, 35, .49), '''
    <path d="M20 40L26 16Q28 11 34 11H91q8 0 9 8l3 25Z" fill="#77928d"/>
    <path d="M28 33l4-16h59l3 18Z" fill="#a9c5a8"/>
    <path d="M13 47Q13 38 22 38H101q8 0 8 9l-6 31q-2 9-12 10H28q-9-1-12-10Z" fill="#bd805e"/>
    <path d="M16 47H107L99 63H23Z" fill="#edb680"/>
    <path d="M34 54Q62 46 88 54L82 80H40Z" fill="#fff1d0"/><path d="M24 64l5 13m66-12-4 12" fill="none" stroke="#8d674d"/>
    '''),
    ('gourd', '葫芦种子瓶', (30, 45, .51), '''
    <path d="M48 16Q50 11 56 12Q69 12 70 17L69 23Q69 28 82 33Q92 43 81 51Q101 61 93 79Q87 94 61 94Q31 94 24 78Q19 60 39 51Q28 38 41 32Q51 27 48 16Z" fill="#e5ac63"/>
    <path d="M48 19l-1-8q11-6 24 0l-1 8Z" fill="#ad7b50"/>
    <path d="M40 49q20 6 42 0l-2 7q-21 6-38 0Z" fill="#8cac82"/>
    <path d="M31 72q6-13 30-13t28 13q-7 17-28 17T31 72Z" fill="#fae0a8"/>
    <path d="M42 40l4-5m35 38-2 6" fill="none" stroke="#b78249"/>
    '''),
    ('pouch', '叶片折叠种包', (32, 35, .49), '''
    <path d="M61 18Q36 12 16 25q9 17 5 35Q22 87 59 93Q96 91 102 69Q96 53 107 29Q84 18 61 18Z" fill="#a7bb79"/>
    <path d="M16 25q26 2 43 26q21-25 48-22L83 62 60 78 37 61Z" fill="#cdd78e"/>
    <path d="M17 26q26 10 42 25m47-22Q81 38 59 51m0 0v40M24 60l14 4m58-3-18 7" fill="none" stroke="#658357" stroke-width="2"/>
    <path d="M30 59q27 9 62 0l-1 9q-33 10-59 0Z" fill="#d69d70"/>
    <ellipse cx="60" cy="58" rx="21" ry="18" fill="#f7e7b8"/>
    '''),
]

HOMES = [
    ('toadstool', '蘑菇粮仓', '''
    <path d="M46 55H117L122 95Q117 109 80 108Q43 107 41 97Z" fill="#eee0b9"/>
    <path d="M12 58Q18 39 34 29Q47 10 78 9Q109 8 127 32Q145 43 149 59Q123 78 80 70Q40 77 12 58Z" fill="#ce8677"/>
    <path d="M13 58Q43 64 79 61Q113 64 148 59Q114 79 80 70Q41 78 13 58Z" fill="#a95954"/>
    <path d="M33 44q10-15 23-10 6 9-6 15-12 6-17-5Zm35-21q13-13 25-3 2 9-15 11-11 1-10-8Zm43 25q7-11 17-5 10 8-2 10-9 2-15-5Z" fill="#f7e2b7" stroke-width="1.4"/>
    <path d="M66 107V88q1-12 15-12t15 12v19Z" fill="#a37250"/><path d="M81 78v29m-12-19 24 14" fill="none" stroke-width="1.7"/>
    <circle cx="52" cy="83" r="6" fill="#a4bac0"/><path d="M100 107h36m-31-7h23" fill="none" stroke="#ad956d"/>
    '''),
    ('silo', '麦穗圆筒仓', '''
    <path d="M36 36H120V98Q120 110 78 111Q36 110 36 99Z" fill="#dfb687"/>
    <path d="M36 36Q40 26 76 9Q87 7 120 36Q101 47 78 47Q52 47 36 36Z" fill="#87aeac"/>
    <path d="M76 12L64 42m18-30 12 30" fill="none" stroke="#618889"/>
    <path d="M36 59q42 17 84 0v8q-42 16-84 0Zm0 25q42 16 84 0v8q-42 16-84 0Z" fill="#a58061"/>
    <path d="M61 109V83q1-11 14-11t14 11v26Z" fill="#9a7556"/><path d="M75 76v31m-10-19 20 14" fill="none"/>
    <path d="M125 51h11v54h-11Z" fill="#d4bf91"/><path d="M125 64h11m-11 10h11m-11 10h11m-11 10h11" fill="none" stroke-width="1.6"/>
    <path d="M79 69V53m0 7q-9 0-8-7 5 0 8 7Zm0 5q10-1 8-8-5 1-8 8Z" fill="#f9d795" stroke-width="1.6"/>
    '''),
    ('windmill', '风车粮仓', '''
    <path d="M54 40L107 41L124 100L108 108H43Z" fill="#e9cea6"/>
    <path d="M41 41L79 13L116 39L104 51L79 40L52 51Z" fill="#9c856b"/>
    <path d="M55 78h62m-65 10h68m-66-21h59" fill="none" stroke="#bd9872" stroke-width="1.6"/>
    <path d="M64 108V90q0-10 14-10t14 10v18Z" fill="#ab7958"/><path d="M78 83v24" fill="none"/>
    <path d="M78 42L104 12m-26 30 28 27M78 42L51 70m27-28L53 15" fill="none" stroke-width="4"/>
    <path d="M101 8l14 7-22 20-9-5ZM110 65l-6 15-20-22 4-11ZM49 74l-14-7 23-20 10 5ZM49 14l7-13 21 22-5 10Z" fill="#e8deb9"/>
    <circle cx="78" cy="42" r="6" fill="#d3a26f"/>
    '''),
    ('burrow', '山丘地窖', '''
    <path d="M6 94Q9 69 28 62Q41 25 80 25Q117 26 137 60Q151 66 154 93Q127 110 84 110Q32 109 6 94Z" fill="#9aae70"/>
    <path d="M11 90q21-14 35-5l4 17m70 0 7-15q13-8 24 6M27 72q21-13 35-11m60 8 13 4" fill="none" stroke="#71875b" stroke-width="2"/>
    <path d="M46 103V76Q49 55 79 54Q111 55 116 76V102Q80 112 46 103Z" fill="#c6b9a0"/>
    <path d="M55 105V78Q57 64 79 64Q101 64 106 77V105Z" fill="#9b6d4f"/>
    <path d="M79 65v43M59 80l38 24m4-24-39 24M51 70l8 5m5-16 4 7m14-11v9m16-6-4 9m13 3-7 6" fill="none" stroke-width="1.8"/>
    <path d="M11 67q-4-12 11-12Q26 66 11 67Zm115-23q-2-13 12-11-1 13-12 11Z" fill="#e1d985" stroke-width="1.6"/>
    '''),
    ('pagoda', '飞檐谷阁', '''
    <path d="M45 93h68l17 12-89 4-15-7Z" fill="#c5a180"/>
    <path d="M39 60h79v36H39Z" fill="#dba681"/><path d="M26 58Q51 54 65 35L94 34Q108 54 138 55L129 67H34Z" fill="#799a86"/>
    <path d="M52 35h52v16H52Z" fill="#e7c19b"/><path d="M37 35Q62 30 78 10Q97 27 122 31l-10 11H47Z" fill="#a7b687"/>
    <path d="M44 34l67-1M31 59q48 5 101-2" fill="none" stroke="#637d6b"/>
    <path d="M64 96V71H95V96Z" fill="#a66853"/><path d="M79 72v23m-8-11h17M48 70v26m59-26v26" fill="none"/>
    <path d="M47 97h66m-63 5h65" fill="none" stroke="#9c795c" stroke-width="1.7"/>
    '''),
    ('pumpkin', '南瓜谷堡', '''
    <path d="M67 27Q70 18 66 12Q77 4 87 13L83 27Z" fill="#83965c"/>
    <path d="M24 47Q35 29 55 32Q65 20 80 26Q96 19 112 31Q140 30 148 58Q161 94 124 104Q82 117 36 104Q8 96 14 70Q15 57 24 47Z" fill="#e9a066"/>
    <path d="M55 33q-26 26-15 56l8 17m69-74q23 28 13 56l-8 17M71 30Q56 48 61 69m28-40q15 19 13 39" fill="none" stroke="#b46c46" stroke-width="2.4"/>
    <path d="M62 108V84Q65 68 81 68Q99 68 102 84v23Z" fill="#93644e"/><path d="M82 72v37m-14-20 29 14m0-14-28 14" fill="none"/>
    <ellipse cx="40" cy="66" rx="7" ry="9" fill="#f7d38a"/><ellipse cx="123" cy="66" rx="7" ry="9" fill="#f7d38a"/>
    <path d="M103 32q10-17 29-12-8 13-29 12Z" fill="#a5b16d"/>
    '''),
]

CARTS = [
    ('barrow', '独轮菜车', vegetables(81, 48) + '''
    <path d="M8 74L58 57L114 61L118 67L48 68L10 81Z" fill="#b88960"/>
    <path d="M57 67L49 90H59l13-24" fill="#9d7657"/>
    <path d="M38 50Q64 45 115 45L108 67Q81 77 57 69Z" fill="#799e86"/>
    <path d="M40 53q34 4 72-5L109 58Q74 65 47 61Z" fill="#bcce99"/>
    ''' + wheel(102, 78, 16)),
    ('covered', '布篷菜车', '''
    <path d="M33 54V34Q38 12 61 13H88Q107 14 108 38v19Z" fill="#d49c84"/>
    <path d="M34 31Q40 14 57 14Q79 18 78 55H33Z" fill="#f4d6ae"/>
    <path d="M43 31q-4 7-4 21h29q0-18-9-25-8-5-16 4Z" fill="#886558"/>
    ''' + vegetables(54, 49, .48) + '''
    <path d="M10 76l21-14 7 6-24 13Z" fill="#9f7455"/>
    <path d="M24 55H111L110 73Q61 80 25 76Z" fill="#ad7656"/><path d="M25 61q41 6 85-1" fill="none" stroke="#f4c898"/>
    ''' + wheel(44, 79, 12) + wheel(95, 78, 13)),
    ('tram', '田间小轨车', '''
    <path d="M24 32h15v34h-15Z" fill="#7e9b8d"/><path d="M21 31h21v7H21Z" fill="#b1c5a6"/>
    <path d="M9 71l10-13h88l10 14Z" fill="#a58b76"/>
    ''' + vegetables(78, 51, 1.03) + '''
    <path d="M41 49h71l-7 24H47Z" fill="#86a9b1"/><path d="M40 50h73v8H41Z" fill="#c1d8d3"/>
    <path d="M26 65h83v10H26Z" fill="#b77c66"/><path d="M114 69h14v7h-14Z" fill="#b79575"/>
    ''' + wheel(33, 78, 10) + wheel(61, 78, 10) + wheel(95, 78, 10)),
    ('handtruck', '立式推货车', '''
    <path d="M38 16L48 13L81 70L102 72V82H63Z" fill="#749993"/>
    <path d="M29 13l15-5 6 8-17 5Z" fill="#c29065"/>
    <path d="M43 49l26-17 27 36-27 15Z" fill="#b28760"/>
    <path d="M50 27l25-14 22 30-26 16Z" fill="#dbb680"/>
    <path d="M47 51l28-17m-20 30 28-17m-19 26 27-17M55 32l26-14m-20 26 27-16" fill="none" stroke="#a07550" stroke-width="1.6"/>
    ''' + vegetables(73, 24, .57) + wheel(67, 81, 15)),
    ('bicycle', '脚踏运菜三轮', '''
    <path d="M17 43l11-11 12 2m26 8 10-18h16m-14 1 20 51" fill="none" stroke="#6f9f90" stroke-width="4"/>
    ''' + vegetables(44, 52, .9) + '''
    <path d="M14 55h48l-6 20H21Z" fill="#d8aa77"/><path d="M14 56h48v6H14Z" fill="#f3d1a0"/>
    ''' + wheel(98, 75, 16) + wheel(32, 80, 11) + '''
    <path d="M56 77l21-23 21 21H56l9-16-7-13m-6 0h13m-4 36 10-5" fill="none" stroke="#6e8d78" stroke-width="3"/>
    '''),
    ('flatbed', '竹筐板车', '''
    <path d="M101 64l20-33 7 4-19 39Z" fill="#ab825e"/>
    <path d="M13 68h102v9H13Z" fill="#c79767"/>
    ''' + vegetables(37, 45, .72) + vegetables(83, 44, .72) + '''
    <path d="M15 47q23-5 43 0l-5 20H20Zm46-1q22-5 43 0l-5 21H65Z" fill="#e1c694"/>
    <path d="M18 55h37m-34 7h32m11-8h37m-36 8h35M29 48l2 18m12-18-2 18m32-19 2 19m12-19-1 19" fill="none" stroke="#a4865c" stroke-width="1.5"/>
    ''' + wheel(27, 79, 9) + wheel(97, 79, 9)),
]

BASKETS = [
    ('crate', '木格粮箱', vegetables(56, 42, 1.3) + '''
    <path d="M12 46H99L96 82L76 91L15 84Z" fill="#c18e60"/>
    <path d="M76 51L99 46L96 82L76 91Z" fill="#a87853"/>
    <path d="M12 45l63 5 24-5 1 8-24 6-64-6Z" fill="#f0cc96"/>
    <path d="M15 66l61 6 21-7M15 77l61 5 20-7M24 55v29m42-25v29" fill="none" stroke="#976944" stroke-width="1.8"/>
    <path d="M39 50h16v5H39Z" fill="#9b7254"/>
    '''),
    ('tub', '双耳存粮桶', '''
    <path d="M24 39L17 22h-8q-4 13 4 20l13 8m65-11 7-17h8q4 13-4 20l-13 8" fill="#ac8056"/>
    <path d="M17 37Q55 16 95 37L86 82Q55 99 26 82Z" fill="#b78c63"/>
    <ellipse cx="56" cy="36" rx="39" ry="14" fill="#9b7151"/>
    <path d="M23 37Q45 18 62 24Q77 25 89 37Q61 54 23 37Z" fill="#ead29a"/>
    <path d="M20 49q38 15 72 0l-2 8q-35 15-68 0Zm5 24q32 14 63-1l-1 7q-31 16-60 1Z" fill="#81948a"/>
    <path d="m33 33 4-2m7 6 5-3m10-5 4 2m10 6 4-1M37 63l2 13m15-10v15m16-17-2 14" fill="none" stroke="#956b4c" stroke-width="1.7"/>
    '''),
    ('crock', '陶瓮储粮筐', '''
    <path d="M35 30Q21 36 16 53Q8 87 49 92h16q35-1 36-28Q103 46 80 31Z" fill="#c98061"/>
    <path d="M18 56q38 20 80-1l1 12q-39 22-84 0Z" fill="#e6ac82"/>
    <path d="M35 21H78l7 15Q57 48 27 36Z" fill="#e8b483"/>
    <ellipse cx="56" cy="22" rx="22" ry="8" fill="#a76c55"/>
    <path d="M36 22q12-13 28-10 12 3 14 10-19 8-42 0Z" fill="#efcf91"/>
    <path d="M21 49q-17-11-14 6 1 7 10 11M96 48q17-11 15 6-1 7-10 11" fill="none" stroke="#9e654e" stroke-width="3.5"/>
    <path d="M31 67l7-4 7 7 8-4 8 7 8-8 8 3 8-7" fill="none" stroke="#a86250" stroke-width="1.8"/>
    '''),
    ('trug', '长柄扁篮', vegetables(56, 57, 1.36) + '''
    <path d="M5 53Q54 40 108 53L92 81Q56 94 21 81Z" fill="#d3b682"/>
    <path d="M5 53Q55 47 108 53l-4 9Q55 74 10 62Z" fill="#eee0b1"/>
    <path d="M20 60Q23 12 56 12Q86 13 92 59" fill="none" stroke="#8e684a" stroke-width="7"/>
    <path d="M21 57Q24 14 56 14Q84 16 90 57" fill="none" stroke="#e0bb82" stroke-width="3"/>
    <path d="M14 69q41 14 85 0M21 78q34 13 71-1m-63-10 4 16m15-12 2 15m13-15-1 16m16-20-4 17" fill="none" stroke="#a58a5f" stroke-width="1.6"/>
    '''),
    ('hamper', '掀盖藤粮箱', '''
    <path d="M27 45L19 20Q30 8 66 8Q85 10 93 20L92 43Z" fill="#a38860"/>
    <path d="M27 22Q47 12 82 20l2 15-51 5Z" fill="#e3c993"/>
    <path d="M32 27l48-5m-44 12 46-5M43 20l2 16m14-17 2 15m13-16 2 15" fill="none" stroke="#a88d5c" stroke-width="1.5"/>
    ''' + vegetables(57, 53, 1.16) + '''
    <path d="M12 50Q55 44 100 50l-3 34q-7 10-40 10T17 84Z" fill="#b9a671"/>
    <path d="M12 50q44 8 88 0v9q-43 11-87 0Z" fill="#e7d39a"/>
    <path d="M15 68q42 11 83 0M16 77q41 12 81 1M17 84q40 11 78 0M29 63l4 26m14-23 2 26m14-26-2 26m17-29-3 27" fill="none" stroke="#8f8259" stroke-width="1.5"/>
    <path d="M50 61h13v13H50Z" fill="#dbad6b"/>
    '''),
    ('leafwrap', '荷叶兜粮篮', '''
    <path d="M12 49Q22 29 43 39Q42 14 68 17Q80 29 73 42Q95 28 104 39L94 59Z" fill="#a4b777"/>
    ''' + vegetables(57, 49, .99) + '''
    <path d="M9 45q20-4 38 18 10-13 23 0 15-21 34-19Q100 82 70 91Q28 100 11 67Z" fill="#8da775"/>
    <path d="M9 45q24 5 39 21L36 88Q15 77 9 45Z" fill="#aebe83"/>
    <path d="M104 44Q83 51 70 67l8 21q20-11 26-44Z" fill="#afbe82"/>
    <path d="M14 50q21 8 33 23m53-24Q82 62 72 77m-50-15 11 3m54-2-7 10" fill="none" stroke="#63865b" stroke-width="1.8"/>
    <path d="M17 72Q52 85 96 69l-4 8q-37 16-71 3Z" fill="#d8b484"/>
    <path d="M53 84q-19-11-17-15 11-2 20 12 4-15 14-15 4 7-11 17l8 7-2 4-10-8-9 9-4-3Z" fill="#dbad77"/>
    '''),
]


def main():
    items, visuals, images = [], {}, {}

    def save(name, artwork):
        path = f'{FOLDER}/{name}.svg'
        destination = GAME / path
        destination.parent.mkdir(parents=True, exist_ok=True)
        contents = artwork.encode('utf8')
        destination.write_bytes(contents)
        images[path] = sha256(contents).hexdigest()
        return f'res://{path}'

    default = save('field_default', ground(144, 72, DEFAULT_FIELD, 62, 62))
    groups = [
        ('scene_plot', PLOTS, 24, 144, 72, 63, 62),
        ('scene_seed', SEEDS, 16, 120, 100, 91, 38),
        ('scene_home', HOMES, 40, 160, 120, 106, 69),
        ('scene_cart', CARTS, 32, 132, 104, 86, 53),
        ('scene_basket', BASKETS, 24, 112, 100, 88, 46),
    ]
    for target, designs, price, width, height, bottom, spread in groups:
        for slug, name, *design in designs:
            product = f'{target}_{slug}'
            items.append({'id': product, 'name': name, 'kind': 'scene', 'slot': 'skin',
                          'price': price, 'targets': [target]})
            if target == 'scene_seed':
                (x, y, scale), body = design
                variants = {}
                for crop, emblem in CROPS.items():
                    seal = f'<g transform="translate({x} {y}) scale({scale})" stroke-width="3">{emblem}</g>'
                    variants[crop] = save(f'{product}_{crop}', ground(width, height, body + seal, bottom, spread))
                thumbnail = variants['daikon']
            else:
                thumbnail = save(product, ground(width, height, design[0], bottom, spread))
                variants = {'default': thumbnail}
            visuals[product] = {'texture': thumbnail, 'variants': variants}
    write(GAME / CATALOG, {'version': 1, 'default_images': {'scene_plot': default},
                           'items': items, 'visuals': visuals})
    write(ROOT / POLICY, {'catalog_sha256': sha256((GAME / CATALOG).read_bytes()).hexdigest(),
                          'provenance': 'Original scene artwork drawn in tools/build_s5_scene_models.py',
                          'license': 'Original artwork for Garden Guard', 'images': images})


if __name__ == '__main__':
    main()
