"""Verify the seven authored vector masters without importing or running Godot.
Reads only the M19 source; no external dependencies. --write supplies an optional
developer contact sheet + registration record (not runtime screenshots)."""
from __future__ import annotations
import argparse, hashlib, html, json, os, re, xml.etree.ElementTree as ET
from pathlib import Path
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[2]
SOURCE=ROOT/'game/scripts/garden_guard/m19/honor_illustration.gd'
DEST=HERE/'evidence/honor-art'
def getmap(s,key):
    block=re.search(r'^const '+key+r' := (\{.*?\})',s,re.M|re.S)
    assert block,key
    return json.loads(block[1])
def getfmt(s,key):
    m=re.search(r"var "+key+r":='([^']+)'%\[([^\n]+)\]",s)
    assert m,key
    args=m[2]
    parts=re.findall(r'c\[([0-9]+)\]|(shape)',args)
    return m[1],[(int(i) if i else k) for i,k in parts]
def compile_set():
    s=SOURCE.read_text('utf8');pals=getmap(s,'PALETTES');titles=getmap(s,'TITLES');owners=getmap(s,'SHAPES')
    motifs={k:v.strip() for k,v in re.findall(r'const (\w+) := """(.*?)"""',s,re.S)}
    assert set(pals)==set(titles)==set(owners)=={'spring','summer','autumn','forest','snow','ancient','graduation'}
    fmts={k:getfmt(s,k) for k in ('defs','cloth','bezel','branch')}
    raw=re.search(r"var garnish:=branch\+'([^']+)'\+branch\+'([^']+)'",s)
    opening=re.search(r"return '(<svg [^']+)'\+defs\+cloth\+bezel",s)[1]
    vectors={};rows={}
    for k,p in pals.items():
        assert len(p)==5 and all(re.fullmatch('[0-9a-f]{6}',x) for x in p)
        components={n:fmt%tuple(p[i] if isinstance(i,int) else owners[k] for i in args) for n,(fmt,args) in fmts.items()}
        motif=motifs['TROPHY' if k=='graduation' else k.upper()]
        raw_svg=opening+components['defs']+components['cloth']+components['bezel']+motif+components['branch']+raw[1]+components['branch']+raw[2]+'</svg>'
        el=ET.fromstring(raw_svg);nodes=list(el.iter());paths=[n for n in nodes if n.tag.endswith('}path')]
        assert len(paths)>=11 and el.get('viewBox')=='0 0 256 256' and el.get('width')=='256'
        assert all(n.tag.split('}')[-1] in {'svg','g','defs','linearGradient','stop','path','circle'} for n in nodes)
        assert all(not any(c in attr for c in ('href','src','onload')) for n in nodes for attr in n.attrib)
        rows[k]=dict(title=titles[k],canvas=[256,256],raster=[512,512],path_count=len(paths),source=SOURCE.relative_to(ROOT).as_posix(),vector_sha256=hashlib.sha256(raw_svg.encode()).hexdigest(),original_motif_sha256=hashlib.sha256(motif.encode()).hexdigest())
        vectors[k]=raw_svg
    assert len({v['original_motif_sha256'] for v in rows.values()})==len(rows)
    assert len(set(owners.values()))==len(rows)
    return rows,vectors
def main():
    a=argparse.ArgumentParser();a.add_argument('--write',action='store_true');a.add_argument('--test-user',action='store_true',required=True);args=a.parse_args()
    isolated={os.environ.get(k,'') for k in ('APPDATA','LOCALAPPDATA','TEMP','TMP')};assert len(isolated)==4 and all(Path(v).is_dir() and Path(v).resolve().is_relative_to((ROOT/'tmp/checks').resolve()) for v in isolated),'Run through M19 acceptance isolation'
    rows,vec=compile_set()
    if args.write:
        DEST.mkdir(exist_ok=True,parents=True)
        data=dict(source='M19 original author-created vector paths in GDScript; no external input or font in illustration payload.',source_sha256=hashlib.sha256(SOURCE.read_bytes()).hexdigest(),scope='Offline vector structure & illustrative contact sheet, not native visual acceptance.',entries=rows)
        (DEST/'vector-registry.json').write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n','utf8')
        # Each small drawing has its own SVG document so identical local gradient IDs never collide.
        import base64
        tiles=''.join('<figure><img src="data:image/svg+xml;base64,'+base64.b64encode(v.encode()).decode()+'"><figcaption><small>'+str(i+1).zfill(2)+' / '+html.escape(k.upper())+'</small>'+html.escape(rows[k]['title'])+'</figcaption></figure>' for i,(k,v) in enumerate(vec.items()))
        page='<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>旅途纪念匣 · 原创印章</title><style>body{margin:0;background:#ece3d2;color:#463d30;font-family:system-ui,sans-serif}main{max-width:1100px;margin:auto;padding:40px 24px}h1{margin:0;color:#355744}p{max-width:60em}section{display:grid;grid-template-columns:repeat(auto-fit,minmax(185px,1fr));gap:14px}figure{margin:0;padding:12px;border-radius:17px;border:1px solid #cebb95;box-shadow:0 4px 10px #745a3415;background:linear-gradient(145deg,#fff7df,#e8ddc1)}img{display:block;width:100%;height:160px;object-fit:contain}figcaption{font-weight:600;text-align:center;padding:7px}small{display:block;font-size:10px;letter-spacing:2px;color:#776f57;margin-bottom:4px}</style><main><h1>旅途纪念匣</h1><p>六枚地域珐琅章，一座守护者纪念杯。这里是独立矢量原稿对照，不是游戏截图或实际获得记录。</p><section>'+tiles+'</section></main></html>'
        (DEST/'honor-art-contact-sheet.html').write_text(page,'utf8')
    print('7 distinct masters; 7 distinct contours; XML, local references, render envelopes and path structures valid.')
if __name__=='__main__':main()

