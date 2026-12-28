"""M10 original route badges. Authored vector shapes; no external input or copied glyphs."""
from pathlib import Path
from xml.sax.saxutils import escape
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/"game/tests/m10_badges/route_badges.svg"
# One ceramic seed medallion per skill; warm ink and optional watercolor-like
# two-tone fill. Readability is designed at 20–26 display pixels, not enlarged.
BADGES = [
("bigmouth_bump","反撞护田", "#efad73", '''
<path d="M9 30 L25 19 Q40 12 45 27 L52 33 Q47 41 34 44 L23 46 Q14 44 16 38 Z" fill="#d98c50"/>
<path d="M10 32 L25 20 L29 27 L36 22 L42 31 L31 34 L34 42 L22 39 L17 46 L12 39 Z" fill="#f7c584"/>
<path d="M7 18 L19 14 L17 8 L32 13 L21 22 L20 17 Z" fill="#f8dc86"/>
<path d="M34 15 L42 10 M47 15 L53 10 M48 22 L57 24" fill="none" stroke="#9e6541" stroke-width="3.3"/>
<path d="M25 24 Q16 27 15 35" fill="none" stroke="#fff0c0" stroke-width="3"/>'''),
("bigmouth_cover","替身护卫", "#86b8a1", '''
<path d="M33 9 Q44 16 52 17 L50 35 Q47 46 33 53 Q17 45 15 35 L15 17 Q24 16 33 9 Z" fill="#6eac9a"/>
<path d="M33 15 Q39 20 46 21 L44 34 Q41 41 33 45 Q24 42 21 33 L21 22 Q27 20 33 15 Z" fill="#d9e4c1" stroke="#46765d"/>
<path d="M32 26 Q40 18 44 26 Q48 32 32 42 Q18 32 22 26 Q27 20 32 26 Z" fill="#efb48c" stroke-width="2.7"/>
<path d="M20 22 L20 31" fill="none" stroke="#fff5d2" stroke-width="3"/>'''),
("healer_relay","接力救护", "#abd082", '''
<path d="M10 22 Q17 8 31 13 Q32 28 18 32 Q10 29 10 22 Z" fill="#9ac16d"/>
<path d="M30 39 Q35 25 51 28 Q58 43 41 49 Q32 47 30 39 Z" fill="#83b26a"/>
<path d="M24 21 C43 14 53 16 51 27" fill="none" stroke="#658f56" stroke-width="4"/>
<path d="M45 23 L51 29 L56 23" fill="none" stroke="#658f56" stroke-width="3.2"/>
<path d="M39 38 C24 52 11 45 13 34" fill="none" stroke="#658f56" stroke-width="3.5"/>
<path d="M11 39 L13 33 L20 38" fill="none" stroke="#658f56" stroke-width="3"/>
<path d="M18 17 L18 27 M13 22 L23 22 M42 33 L42 43 M37 38 L47 38" fill="none" stroke="#fff9d7" stroke-width="3.2"/>'''),
("healer_leaf","留一片叶", "#9fb66b", '''
<path d="M32 13 Q42 19 50 19 L48 36 Q44 47 32 52 Q17 44 15 36 L14 19 Q24 18 32 13 Z" fill="#e6ddb0"/>
<path d="M17 33 Q11 15 41 10 Q51 37 34 40 Q22 43 17 33 Z" fill="#7cb86b"/>
<path d="M19 42 Q26 26 41 16" fill="none" stroke="#346c51" stroke-width="3.3"/>
<path d="M43 29 L43 41 M37 35 L49 35" fill="none" stroke="#fff3d1" stroke-width="4"/>'''),
("fog_corridor","连绵阵雨", "#8acbd9", '''
<path d="M8 28 Q4 18 15 17 Q15 9 27 11 Q34 6 42 15 Q56 13 57 25 Q55 34 44 35 L15 35 Q9 34 8 28 Z" fill="#b3dce3"/>
<path d="M16 23 Q20 17 27 18 Q32 12 40 18" fill="none" stroke="#f8fff1" stroke-width="3.3"/>
<path d="M19 39 L13 47 M33 39 L27 48 M47 39 L41 47" fill="none" stroke="#538aa5" stroke-width="4.9"/>
<path d="M11 53 L53 53" stroke="#729aa6" fill="none" stroke-width="3.2"/>'''),
("fog_runner","追风雨", "#80b7d1", '''
<path d="M18 25 Q10 18 19 14 Q21 8 29 12 Q37 5 43 13 Q56 12 56 23 Q52 30 44 30 L25 30 Q20 30 18 25 Z" fill="#a9d9e6"/>
<path d="M14 22 L6 22 M10 31 L18 31 M10 40 L18 40" fill="none" stroke="#6c9dac" stroke-width="3.2"/>
<path d="M26 33 Q35 43 27 48 Q18 49 19 41 Z" fill="#70b9da"/>
<path d="M43 34 Q53 44 44 49 Q36 49 37 41 Z" fill="#6b9ecd"/>
<path d="M35 53 L49 53 L46 49 M49 53 L45 56" fill="none" stroke="#577f9b" stroke-width="3"/>'''),
("bell_duet","双人合奏", "#f1c36f", '''
<path d="M19 16 Q31 12 45 10 L45 36 Q41 45 31 42 Q26 38 31 33 Q37 29 40 31 L40 22 L24 25 L24 45 Q18 54 11 47 Q6 43 11 38 Q15 35 19 36 Z" fill="#edb453"/>
<path d="M24 18 L40 15" fill="none" stroke="#fff2c1" stroke-width="3"/>
<path d="M47 18 Q55 25 51 35 M52 12 Q61 24 56 39" fill="none" stroke="#bd7c42" stroke-width="2.5"/>'''),
("bell_watch","守望铃", "#d9bf78", '''
<path d="M17 38 Q23 32 23 22 Q23 11 33 10 Q43 11 43 22 Q42 32 50 38 L50 41 L17 41 Z" fill="#ebc26a"/>
<path d="M29 45 Q30 53 36 49 Q40 45 38 42" fill="#b47f40"/>
<path d="M27 22 Q27 15 34 15" fill="none" stroke="#fff1b2" stroke-width="3.5"/>
<path d="M50 34 Q56 39 57 39 L55 48 Q52 52 48 54 Q40 51 39 45 L39 40 Z" fill="#8fba9d" stroke-width="2.6"/>
<path d="M44 45 L48 49 L53 42" fill="none" stroke="#fff4cc" stroke-width="2.6"/>'''),
("deepseek_rebound","回场篮板", "#ecaa63", '''
<circle cx="29" cy="26" r="16.5" fill="#eca25c"/>
<path d="M14 21 Q25 22 41 36 M32 9 Q25 24 23 42 M45 21 Q36 30 15 30" stroke="#a7623d" fill="none" stroke-width="3.3"/>
<path d="M18 17 Q24 11 32 13" fill="none" stroke="#ffe7ad" stroke-width="3.5"/>
<path d="M8 42 Q16 54 33 51 Q45 48 50 39 L46 38 L55 32 L56 43 L52 42 Q49 53 33 56 Q15 59 8 48 Z" fill="#d6c58e" stroke-width="2.7"/>'''),
("deepseek_pool","缓冲球印", "#c6ac6a", '''
<ellipse cx="32" cy="44" rx="23" ry="10" fill="#a8c7bd"/>
<ellipse cx="32" cy="44" rx="15" ry="5" fill="none" stroke="#5f9a91" stroke-width="3"/>
<circle cx="31" cy="23" r="17" fill="#e7a05a"/>
<path d="M15 18 Q26 21 43 33 M32 7 Q25 23 25 39 M47 18 Q36 27 14 28" stroke="#a25f39" fill="none" stroke-width="3"/>
<path d="M21 14 Q26 10 33 12" fill="none" stroke="#ffefbd" stroke-width="3.1"/>
<path d="M11 51 Q17 56 26 57 M39 57 Q48 56 54 51" fill="none" stroke="#7da99b" stroke-width="2.5"/>'''),
("claude_fold","火垄", "#ec9267", '''
<path d="M8 43 Q12 24 19 30 Q15 15 27 8 Q27 23 35 27 Q41 23 40 18 Q52 28 54 42 Q43 52 31 50 L15 51 Z" fill="#df6946"/>
<path d="M17 43 Q18 35 25 34 Q22 24 28 25 Q30 38 36 37 Q44 31 44 39 Q45 47 34 48 L23 47 Z" fill="#ffc670"/>
<path d="M9 52 L55 52 M10 54 L55 54" stroke="#9b5736" fill="none" stroke-width="3.1"/>
<path d="M13 45 Q23 49 29 46 M41 46 L51 42" fill="none" stroke="#ffec9f" stroke-width="2.5"/>'''),
("claude_trap","余烬", "#e89461", '''
<path d="M34 7 Q33 19 44 29 Q52 38 44 47 Q36 56 24 50 Q12 45 14 34 Q15 26 24 20 Q22 30 28 31 Q33 25 34 7 Z" fill="#e16f45"/>
<path d="M33 28 Q32 37 39 39 Q36 49 27 47 Q20 43 26 36 Z" fill="#ffcf7e"/>
<path d="M6 25 Q12 13 25 10 M7 33 L7 23 L15 25" fill="none" stroke="#b86e43" stroke-width="3.5"/>
<path d="M48 13 L51 19 L57 21 L51 24 L49 31 L46 24 L40 21 L46 18 Z" fill="#f3b964" stroke-width="2.5"/>
<circle cx="12" cy="48" r="3" fill="#ffd379" stroke-width="1.8"/>'''),
("longneck_pierce","穿垄叶刃", "#aac482", '''
<path d="M10 50 L48 13" fill="none" stroke="#567a49" stroke-width="5.2"/>
<path d="M11 40 Q7 26 24 20 L28 35 Q24 44 11 40 Z" fill="#86b574"/>
<path d="M26 27 Q23 11 43 8 L47 21 Q40 35 26 27 Z" fill="#8ebf73"/>
<path d="M31 39 Q36 25 56 28 Q54 44 39 46 Z" fill="#a9cc76"/>
<path d="M16 36 L23 25 M31 25 L43 13 M37 38 L50 31" fill="none" stroke="#eaf3b5" stroke-width="3"/>'''),
("longneck_snipe","摘掉后援", "#a8c083", '''
<circle cx="38" cy="31" r="19" fill="#c2d7a2"/>
<circle cx="38" cy="31" r="13" fill="#f4e8c5" stroke="#7a5d44" stroke-width="3.1"/>
<circle cx="38" cy="31" r="6" fill="#dbab69" stroke="#997650" stroke-width="2.7"/>
<path d="M7 51 L37 30" stroke="#6c975f" fill="none" stroke-width="4.1"/>
<path d="M10 47 Q8 34 20 33 L26 41 Q19 49 10 47 Z" fill="#9bbf70"/>
<path d="M27 34 L37 30 L35 41" stroke="#667f51" fill="none" stroke-width="3"/>
<path d="M38 7 L38 12 M58 31 L61 31 M38 51 L38 56" stroke="#8c7851" stroke-width="3" fill="none"/>'''),
("mushroom_burst","拦截爆散", "#dfa39a", '''
<path d="M31 5 L34 14 L43 9 L42 18 L54 14 L48 23 L58 26 L48 29 L55 39 L47 37 L50 48 L40 42 L33 54 L29 46 L20 54 L21 44 L8 48 L15 37 L5 33 L15 27 L9 17 L21 21 L23 8 Z" fill="#efbc83" stroke-width="2.6"/>
<path d="M24 27 Q13 30 18 19 Q21 13 31 14 Q42 12 48 21 Q54 31 39 29 Z" fill="#d77e79"/>
<path d="M28 29 L38 29 Q44 41 40 45 Q32 50 22 45 Q22 42 28 29 Z" fill="#f5deb6"/>
<circle cx="28" cy="21" r="4" fill="#fff1cc" stroke-width="1.5"/>
<circle cx="39" cy="18" r="3.5" fill="#fff1cc" stroke-width="1.4"/>'''),
("mushroom_mat","菌毯接力", "#a9bf83", '''
<path d="M8 41 Q13 34 21 38 Q27 31 34 36 Q46 30 51 39 Q58 44 54 50 Q42 55 29 53 Q11 56 8 48 Z" fill="#91b878"/>
<path d="M22 19 Q14 21 18 29 L35 29 Q38 21 30 19 Z" fill="#de948a"/>
<path d="M24 28 L29 28 L32 45 L21 45 Z" fill="#f1dfb5" stroke-width="2.7"/>
<path d="M40 31 Q34 31 34 38 L53 38 Q53 31 45 30 Z" fill="#dca195" stroke-width="2.8"/>
<path d="M42 38 L47 38 L48 49 L40 48 Z" fill="#f3dcba" stroke-width="2.4"/>
<circle cx="25" cy="23" r="3" fill="#fff0cb" stroke-width="1.4"/>
<circle cx="45" cy="34" r="2.5" fill="#fff0cb" stroke-width="1.2"/>
<path d="M13 49 L17 44 M33 50 L36 45" fill="none" stroke="#648858" stroke-width="2.7"/>''')
]
def document():
    lines=['<svg xmlns="http://www.w3.org/2000/svg" width="512" height="128" viewBox="0 0 512 128">',
           '<defs><linearGradient id="ivory" x1="0" y1="0" x2=".22" y2="1"><stop offset="0" stop-color="#fffbed"/><stop offset=".65" stop-color="#f7e8c8"/><stop offset="1" stop-color="#e7cca4"/></linearGradient></defs>']
    for i,(key,name,accent,art) in enumerate(BADGES):
        lines.append(f'<g id="{key}" transform="translate({(i%8)*64} {(i//8)*64})"><title>{escape(name)}</title>')
        lines.append('<path d="M32 5 Q47 5 55 16 Q63 30 57 43 Q50 59 33 61 Q18 60 8 47 Q1 36 5 22 Q11 7 32 5 Z" fill="#705037" opacity=".32"/>')
        lines.append('<path d="M32 3 Q44 3 53 12 Q61 20 60 33 Q59 45 48 54 Q39 61 26 59 Q14 58 7 46 Q1 35 5 22 Q9 7 23 4 Z" fill="url(#ivory)" stroke="#75513a" stroke-width="2.8" stroke-linejoin="round"/>')
        lines.append(f'<path d="M33 8 Q49 7 55 23 Q60 41 47 50 Q30 59 15 47 Q6 37 9 24 Q15 7 33 8 Z" fill="{accent}" opacity=".16"/>')
        lines.append('<path d="M13 18 Q20 6 32 7" fill="none" stroke="#fff9e3" stroke-width="2.6" stroke-linecap="round"/>')
        lines.append(f'<g transform="translate(5 4) scale(.84)" stroke="#74543d" stroke-width="3.2" stroke-linecap="round" stroke-linejoin="round">{art}</g></g>')
    lines.append('</svg>')
    return "\n".join(lines)+"\n"
if __name__=="__main__":
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(document(),encoding="utf-8",newline="\n")
