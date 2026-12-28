"""Author the M9 fire-painted vector atlas, without any external art or generator dependencies.
Four closed cubic silhouettes per flame; an eight-pose loop; source-rasterized once in game.
Run explicitly to rebuild the isolated copy. No production art or palette changes.
"""
from math import sin, cos, tau
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "game/tests/m9_fire/fire_atlas.svg"
HEADER = '''<svg xmlns="http://www.w3.org/2000/svg" width="512" height="192" viewBox="0 0 512 192">
<defs>
<linearGradient id="shell" x1="0%" y1="100%" x2="12%" y2="0%"><stop stop-color="#982d24"/><stop offset=".31" stop-color="#e24a21"/><stop offset=".73" stop-color="#ff8531"/><stop offset="1" stop-color="#ffc25c"/></linearGradient>
<linearGradient id="inner" x1="0%" y1="85%" x2="34%" y2="0%"><stop stop-color="#ffbe3e"/><stop offset=".55" stop-color="#ff9b20"/><stop offset="1" stop-color="#ffec89"/></linearGradient>
<linearGradient id="root" x1="20%" y1="0%" x2="60%" y2="100%"><stop stop-color="#ffcf65"/><stop offset=".28" stop-color="#fa932e"/><stop offset=".62" stop-color="#e76223"/><stop offset="1" stop-color="#ac382c"/></linearGradient>
<radialGradient id="bed"><stop stop-color="#ffb844" stop-opacity=".9"/><stop offset=".35" stop-color="#ff822c" stop-opacity=".85"/><stop offset=".7" stop-color="#e95029" stop-opacity=".42"/><stop offset="1" stop-color="#a23527" stop-opacity="0"/></radialGradient>
<radialGradient id="shade"><stop stop-color="#533833" stop-opacity=".7"/><stop offset=".65" stop-color="#765448" stop-opacity=".35"/><stop offset="1" stop-color="#765448" stop-opacity="0"/></radialGradient>
</defs>'''
def path(d, fill, stroke="", width=1):
    extra = f' stroke="{stroke}" stroke-width="{width}" stroke-linejoin="round" stroke-linecap="round"' if stroke else ""
    return f'<path d="{d}" fill="{fill}"{extra}/>'
def flames(frame, fork):
    t=frame*tau/8+(1.7 if fork else 0)
    x=round(33+7*sin(t),2); y=round((12 if fork else 5)+3*cos(t),2)
    l=round(13+3*cos(t+.5),2); r=round(48+3*cos(t-.7),2)
    # A scalloped cap curls over itself; its outline is rounded at the fuel bed.
    body=f'M31 57 C18 58 10 53 12 42 C13 37 {l} 34 {l} 28 C18 29 21 32 21 37 C23 30 18 24 25 17 C28 14 {x} 13 {x} {y} C{x+6} {y+8} 31 23 35 28 C38 32 38 34 39 37 C42 34 {r} 28 {r-2} 20 C{r+8} 30 46 39 49 42 C50 44 52 43 52 39 C57 50 46 58 31 57Z'
    inner=f'M30 55 C23 56 17 50 18 44 C20 47 23 46 23 43 C22 37 25 33 29 30 C27 35 31 34 32 26 C39 35 33 38 37 42 C39 43 44 39 44 35 C48 46 43 54 34 55Z'
    core=f'M30 54 C25 54 23 51 23 48 C27 50 27 44 31 41 C31 45 34 46 35 39 C40 46 37 53 33 54Z'
    if fork:
        body=body.replace('C18 58 10 53 12 42','C18 58 6 52 9 40').replace('C23 30 18 24 25 17','C25 29 27 26 25 17')
    return path(body,"url(#shell)","#bc4c30",.85)+path(inner,"url(#inner)")+path(core,"#fff09a")
def carrot():
    p=[]
    p.append(path("M23 23C16 22 17 14 8 9Q7 18 17 29C12 25 8 26 4 21Q2 33 18 34Q9 37 8 43Q18 45 24 34Z","#65874c","#66432f",2))
    p.append(path("M19 27Q11 14 11 14Q20 17 23 26M18 31Q9 29 7 26","#aec360"))
    p.append(path("M19 22C12 28 17 41 28 42C38 43 46 36 58 35C58 32 53 32 50 31C42 27 39 21 31 19C26 17 22 18 19 22Z","url(#root)","#78412d",2.4))
    p.append(path("M19 26C21 19 28 18 34 21Q26 20 22 28Z","#ffde86"))
    p.append(path("M21 35C25 39 31 42 42 36Q28 44 22 39Z","#c24b29"))
    p.append(path("M28 20Q32 22 30 26 M36 37Q39 35 40 34 M24 32L27 30","none","#ad532b",1.6))
    p.append(path("M52 34Q56 34 58 36Q61 38 62 35","none","#9e502e",1.3))
    return "".join(p)
def tile(x,y,content):
    return f'<g transform="translate({x*64} {y*64})">{content}</g>\n'
def svg():
    tiles=[tile(i,row,flames(i,row)) for row in range(2) for i in range(8)]
    tiles.append(tile(0,2,carrot()))
    tiles.append(tile(1,2,'<ellipse cx="32" cy="32" rx="30" ry="25" fill="url(#bed)"/>'))
    tiles.append(tile(2,2,'<ellipse cx="32" cy="32" rx="30" ry="25" fill="url(#shade)"/>'))
    tiles.append(tile(3,2,path("M14 45Q15 32 38 15Q42 12 48 6Q48 21 36 35Q27 46 14 45Z","#f58532")+path("M17 43Q23 31 38 23Q29 41 17 43Z","#ffea92")))
    return HEADER+"\n"+"".join(tiles)+"</svg>\n"
if __name__=="__main__":
    OUT.parent.mkdir(parents=True,exist_ok=True)
    OUT.write_text(svg(),encoding="utf-8",newline="\n")

