"""Calibrate only Q guard visuals; strictly read real idle AtlasTexture source.
No Pillow required. Ground shadows/bars/hats and trajectory ink are separate
nodes. Drop translucent shadows and detached particle pixels; measure all
idle poses, not attack animation bounds or transparent atlas cell dimensions.
"""
from collections import deque
from pathlib import Path
from statistics import median
import json, math, re, struct, zlib

ROOT = Path(__file__).resolve().parents[1] / 'game'
ACTORS = 'deepseek bigmouth healer longneck mushroom fog bell claude'.split()
ORIGINAL = .68
PROFILE = ROOT / 'tests' / 'm45_v5_guard_scale.json'

def unpack_rgba(src):
    data = src.read_bytes()
    w, h, depth, mode, comp, fil, inter = struct.unpack('>2I5B', data[16:29])
    if (depth, mode, comp, fil, inter) != (8, 6, 0, 0, 0):
        raise ValueError(f'{src} needs lossless RGBA8, noninterlaced')
    pos, blocks = 8, []
    while pos < len(data):
        n = int.from_bytes(data[pos:pos+4], 'big')
        if data[pos+4:pos+8] == b'IDAT':
            blocks.append(data[pos+8:pos+8+n])
        pos += n + 12
    raw = zlib.decompress(b''.join(blocks))
    stride, pos, prev, rows = w*4, 0, bytearray(w*4), []
    for _ in range(h):
        mode = raw[pos]
        out = bytearray(raw[pos+1:pos+1+stride])
        pos += 1 + stride
        for x in range(stride):
            a = out[x-4] if x >= 4 else 0
            b = prev[x]
            c = prev[x-4] if x >= 4 else 0
            if mode == 0: break
            if mode == 1: pred = a
            elif mode == 2: pred = b
            elif mode == 3: pred = (a+b)//2
            elif mode == 4:
                p = a+b-c
                pa,pb,pc = abs(p-a), abs(p-b), abs(p-c)
                pred = a if pa <= pb and pa <= pc else b if pb <= pc else c
            else: raise ValueError(mode)
            out[x] = (out[x] + pred) & 255
        rows.append(out)
        prev = out
    return w, h, rows

def primary_component(rows, rect):
    x0,y0,w,h = rect
    ink = {(x,y) for x in range(w) for y in range(h)
           if rows[y0+y][(x0+x)*4+3] >= 160}
    main = set()
    while ink:
        seed=ink.pop(); comp={seed}; queue=deque([seed])
        while queue:
            x,y=queue.popleft()
            for p in ((x-1,y),(x+1,y),(x,y-1),(x,y+1)):
                if p in ink: ink.remove(p); comp.add(p); queue.append(p)
        if len(comp)>len(main): main=comp
    if not main: raise ValueError('no body')
    xs,ys=zip(*main)
    return len(main), [min(xs),min(ys),max(xs)+1,max(ys)+1]

def sample(actor, manifest):
    tres=(ROOT/manifest[actor][6:]).read_text(encoding='utf8')
    ext=dict((eid,p) for p,eid in re.findall(r'path="res://([^"]+)" id="([^"]+)"',tres))
    atlases={g[0]: (ext[g[1]], tuple(map(int,g[2:]))) for g in re.findall(
        r'\[sub_resource type="AtlasTexture" id="([^"]+)"\]\s*atlas = ExtResource\("([^"]+)"\)\s*region = Rect2\((\d+), (\d+), (\d+), (\d+)\)', tres)}
    # Parse each animation dictionary (not a greedy scan from the preceding clip).
    clip=next(x for x in tres.split('"frames":')[1:] if re.search(r'"name": &"idle"',x))
    ids=re.findall(r'SubResource\("([^"]+)"\)',clip)
    memo={}; samples=[]
    for key in ids:
        src, rect=atlases[key]
        if src not in memo: memo[src]=unpack_rgba(ROOT/src)[2]
        samples.append(primary_component(memo[src],rect))
    return dict(source=atlases[ids[0]][0],frames=len(samples),
                area=median(r[0] for r in samples),idle_first_bbox=samples[0][1],
                median_extent=[median(r[1][2+i]-r[1][i] for r in samples) for i in (0,1)])

def measure():
    manifest=json.loads((ROOT/'data/art_library.json').read_text(encoding='utf8'))['actors']
    rows={a:sample(a,manifest) for a in ACTORS}
    ref=rows['deepseek']['area']
    for a,v in rows.items():
        # Preserve distinct silhouettes; shrink oversized idle bodies to within
        # 5% of the chicken; avoid upscaling smaller partners beyond the -10% band.
        raw=math.sqrt(v['area']/ref)
        weight=max(.90,min(1.05,raw))
        v['ratio']=round(weight/raw,6)
        v['before_equivalent_px']=round(math.sqrt(v['area'])*ORIGINAL,3)
        v['after_equivalent_px']=round(v['before_equivalent_px']*v['ratio'],3)
    return {'reference':'deepseek','original_sprite_factor':ORIGINAL,'tier_scale':[1,1.08,1.15],'actors':rows}

if __name__=='__main__':
    import argparse
    p=argparse.ArgumentParser()
    p.add_argument('--write-profile',action='store_true')
    args=p.parse_args(); out=measure()
    if args.write_profile: PROFILE.write_text(json.dumps(out,indent=2)+'\n',encoding='utf8')
    else:
        current=json.loads(PROFILE.read_text(encoding='utf8'))
        if current!=out: raise SystemExit('V5 body profile no longer matches real idle PNGs')
    for a,r in out['actors'].items(): print(a,r['area'],r['median_extent'],r['ratio'],r['before_equivalent_px'],r['after_equivalent_px'])

