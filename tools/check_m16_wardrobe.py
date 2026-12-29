"""Offline M16 stock/landmark audit. Never starts Godot, reads a player profile or
changes a catalogue. --write-report updates only design/garden-guard/m16/wardrobe.
Computer-rendered mock/contact sheet is explicitly NOT an in-game screenshot.
"""
from pathlib import Path
import argparse, base64, hashlib, json, re, struct, zlib
from xml.etree.ElementTree import fromstring
R=Path(__file__).resolve().parents[1]
D=R/'game/data'
O=R/'design/garden-guard/m16/wardrobe'
def load(name):return json.loads((D/(name+'.json')).read_text('utf8'))
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def datauri(p,mime):return 'data:'+mime+';base64,'+base64.b64encode(p.read_bytes()).decode()
def pixels(p):
    raw=p.read_bytes();off=8;pack=[]
    while off<len(raw):
        size=struct.unpack_from('>I',raw,off)[0];code=raw[off+4:off+8];data=raw[off+8:off+8+size];off+=size+12
        if code==b'IHDR':w,h,depth,typ,_,_,inter=struct.unpack('>IIBBBBB',data)
        if code==b'IDAT':pack.append(data)
    assert (depth,typ,inter)==(8,6,0)
    raw=zlib.decompress(b''.join(pack));stride=w*4;up=bytearray(stride);rows=[]
    for j in range(h):
        i=j*(1+stride);kind=raw[i];line=bytearray(raw[i+1:i+1+stride])
        for k in range(stride):
            a=line[k-4] if k>=4 else 0;b=up[k];c=up[k-4] if k>=4 else 0;t=a+b-c
            d=[abs(t-v) for v in (a,b,c)]
            add=(0,a,b,(a+b)//2,(a,b,c)[d.index(min(d))])[kind]
            line[k]=(line[k]+add)&255
        rows.append(line);up=line
    return lambda x,y:list(rows[y][4*x:4*x+4])
def audit():
    a,b,c=map(load,['s5_shop_catalog','s5_shop_expansion','s5_battle_support'])
    items=[*a['items'],*b['items'],*c['items'],*load('s5_shop_disguises')['items'],load('s5_shell_thrower')['item'],load('s7_chestnut_slinger')['item']]
    actors=['bigmouth','claude','slime','armadillo',*b['targets'],'shell_thrower','chestnut_slinger',*c['enemies']]
    assert len(set(actors))==22
    all_hats={i['id'] for i in items if i['slot']=='head' and (i['kind']=='hat' or (i['kind']=='accessory' and i['targets']==['shell_thrower']))}
    assert len(all_hats)==29
    rules=(R/'game/scripts/garden_guard/m16_wardrobe.gd').read_text('utf8')
    def arr(name):return json.loads(re.search(r'^const '+name+r' := (\[[^\n]+\])',rules,re.M)[1])
    wear=arr('HAT_WEARERS');assert wear==['fog','longneck']
    assert sorted(arr('SUPPORT_HATS'))==sorted(set(all_hats)-set(load('s5_hat_fit')['hats']))
    targets=arr('MOTH_TARGETS');assert len(targets)==len(set(targets))==17
    matrix=[]
    for who in actors:
        old=[i for i in items if who in i['targets']];h=[i['id'] for i in old if i['id'] in all_hats]
        kept=h if who in wear else []
        pins=[i['id']for i in old if i['id'] not in all_hats and i['slot']=='head']
        if who in ['bigmouth','claude']:pins.append('m16_folded_leaf_cuff')
        au=[i['id'] for i in old if i['slot']=='aura']+(['m16_paper_moth'] if who in targets else [])
        matrix.append(dict(actor=who,old_hats=h,live_hats=kept,pins=pins,orbit=au))
    ar=R/'game/assets/garden_guard_m16_wardrobe'
    orig=R/'game/tests/m12_corgi/battle_default.png'; skin=R/'game/tests/m12_corgi/battle_bigmouth_garden.png'
    ear=[tuple(map(int,x)) for x in re.findall(r'Vector2\((\d+),(\d+)\)',rules.split('const BATTLE_EAR := [',1)[1].split(']',1)[0])];assert len(ear)==28
    for p in (orig,skin):
        pix=pixels(p)
        for i,(x,y) in enumerate(ear):
            rgb=pix(i%7*128+x,i//7*128+y)
            assert rgb[3]>=224,(p.name,i,rgb)
    assets={}
    for p in sorted(ar.glob('*.svg')):
        base=fromstring(p.read_bytes());assert base.attrib['width']==base.attrib['height']=='128'
        assert all('href' not in key for obj in base.iter() for key in obj.attrib)
        assets[p.name]=dict(sha256=digest(p),source='M16, original inline vector geometry; no fonts, external links or third-party inputs.')
    assert len(assets)==2
    result={'archive_skus':len(all_hats),'fully_retired_skus':len(all_hats-{i for row in matrix for i in row['live_hats']}),'published_skus':len({i for row in matrix for i in row['live_hats']}),'matrix':matrix,'assets':assets,'anchor_opaque_probe':{'battle_base_and_garden':len(ear)*2,'measure':'ear attachments on nontransparent F1 art; not a visual acceptance or a real-window receipt'}}
    return result,orig,ear,(ar/'folded_leaf_cuff.svg'),(ar/'paper_moth.svg')
def main():
    ap=argparse.ArgumentParser();ap.add_argument('--write-report',action='store_true');args=ap.parse_args()
    result,p,ear,pin,moth=audit()
    print('M16: 22 actor rows, %d retired, %d retained of 29; two original vectors; 56/56 opaque anchor checks.'%(result['fully_retired_skus'],result['published_skus']))
    if not args.write_report:return
    O.mkdir(parents=True,exist_ok=True)
    (O/'inventory-and-assets.json').write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n','utf8')
    art=datauri(p,'image/png');cuff=datauri(pin,'image/svg+xml');wing=datauri(moth,'image/svg+xml')
    cells=[]
    for i,(x,y) in enumerate(ear):
        coord=f'{-128*(i%7)}px {-128*(i//7)}px'
        cells.append(f'<div><div class="frame" style="background-position:{coord}"><img src="{cuff}" style="left:{x}px;top:{y}px"></div><small>F1战斗格 {i:02d}</small></div>')
    text=f'''<!doctype html><meta charset="utf-8"><title>M16 柯基耳根 · 原画合成校验</title>
<style>*{{box-sizing:border-box}}body{{margin:26px auto;max-width:1080px;padding:0 18px;background:#faf5ea;color:#483a31;font:17px system-ui}}main{{display:grid;grid-template-columns:repeat(auto-fit,minmax(132px,1fr));gap:12px}}main>div{{background:#fffaf0;border-radius:12px;text-align:center;padding:4px}}.frame{{position:relative;width:128px;height:128px;margin:auto;background-image:url("{art}")}}.frame img{{position:absolute;transform:translate(-50%,-50%);width:35.84px}}small{{color:#766853}}header{{display:flex;align-items:center;gap:16px}}header img{{width:82px;border:1px solid #dcccb8;border-radius:12px;background:#fff8e6}}</style>
<header><img src="{cuff}"><img src="{wing}"><h1>折叶琥珀耳扣 · 纸鸢夜蛾</h1></header><p>下列 28 格是实际战斗图集和配饰素材按耳根坐标排版的美术对照，不是原生窗口截图；游戏还跟随朝向与动作旋转。</p><main>{''.join(cells)}</main>'''
    (O/'corgi-ear-contact.html').write_text(text,'utf8')
if __name__=='__main__':main()
