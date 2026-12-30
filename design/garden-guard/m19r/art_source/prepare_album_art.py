"""Reproduce the M19R binding textures from the three approved-task ImageGen originals.
Usage (Pillow with WebP support): python -B prepare_album_art.py --check
No Godot, savegame or network access. Never modifies original PNGs or the M19 card plates.
"""
from __future__ import annotations
import argparse, hashlib, io, json
from pathlib import Path
from PIL import Image, features, __version__ as pillow_version
HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
OUT = ROOT / 'game/assets/garden_guard/m19r_album'
NAMES = {"open_album":["3ae6e4869f933aca3777a6ac476bbbe9e23efb75ea0aabea5475658a49240d1b",2657538,1881,836],"closed_album":["96e3e514adb47dcbfc9d9990b6c76ec14afd8d8a8c8028f73bf988f81e49ad1b",2229674,1254,1254],"botanical_seal":["efb19176b9ef0b47651571a96b546a4d4dd621d8a339c003e2e3e19daf1949c7",2324807,1254,1254]}
ORIGIN = 'OpenAI ImageGen; newly generated from original text-only art direction for this project. No external input image, font or third-party content.'
def sha(data):
    return hashlib.sha256(data).hexdigest()
def bbox16(im):
    return im.getchannel('A').point(lambda a: 255 if a > 16 else 0).getbbox()
def convert(n, check):
    source = HERE / (n + '-original.png')
    raw = source.read_bytes()
    orig_sha, length, w, h = NAMES[n]
    if (sha(raw),len(raw)) != (orig_sha,length):
        raise ValueError('Frozen generated original does not match: '+source.name)
    with Image.open(io.BytesIO(raw)) as opened:
        opened.load()
        assert opened.size == (w,h)
        im = opened.convert('RGB' if n=='open_album' else 'RGBA')
    if n=='open_album':
        canvas=im
        rule='Uncropped complete 1881x836 spread. Preserve all four metal corner caps, visible cloth, deckled paper and pressed botanical details. No baked text.'
        bbox=None
    else:
        bbox=bbox16(im)
        if not bbox or im.getchannel('A').getextrema()!=(0,255):
            raise ValueError('Expected a real transparent cutout: '+n)
        x0,y0,x1,y1=bbox
        padded=(max(0,x0-6),max(0,y0-6),min(w,x1+6),min(h,y1+6))
        cut=im.crop(padded)
        canvas=Image.new('RGBA',(512,512))
        cut.thumbnail((472,472),Image.Resampling.LANCZOS)
        canvas.alpha_composite(cut,((512-cut.width)//2,(512-cut.height)//2))
        rule='Preserve true source alpha. Crop to alpha>16 bounding box plus 6px bleed and Lanczos fit within 472 of a centered 512px transparent canvas. No redraw, no squeeze.'
    stream=io.BytesIO()
    canvas.save(stream,format='WEBP',quality=94 if n=='open_album' else 96,method=6,alpha_quality=100,exact=True)
    cooked=stream.getvalue()
    dest=OUT / (n+'.webp')
    if check:
        assert dest.read_bytes()==cooked, 'Reproduction mismatch: '+dest.name
    else:
        if not dest.exists() or dest.read_bytes()!=cooked: dest.write_bytes(cooked)
    with Image.open(io.BytesIO(cooked)) as released:
        released.load()
        assert released.size==canvas.size
        alpha=bbox16(released) if released.mode=='RGBA' else None
    return {'id':n,'file':'res://assets/garden_guard/m19r_album/'+dest.name,'source':source.relative_to(ROOT).as_posix(),'source_sha256':orig_sha,'source_bytes':length,'source_canvas':[w,h],'source_subject_bbox_gt16':bbox,'sha256':sha(cooked),'bytes':len(cooked),'canvas':list(canvas.size),'runtime_alpha_bbox_gt16':alpha,'origin':ORIGIN,'processing':rule,'import_guidance':'Godot 2D texture, sRGB, no VRAM compression, linear filtering. No generated text or input hit area. Original PNG outside game/.'}
def main():
    ap=argparse.ArgumentParser();ap.add_argument('--check',action='store_true');ap.add_argument('--only',choices=NAMES);a=ap.parse_args()
    if not features.check('webp'): raise SystemExit('Pillow WebP required')
    images=[convert(k,a.check) for k in ([a.only] if a.only else NAMES)]
    if not a.only:
        manifest={'schema':'garden-guard.m19r.binding-art/1','origin':ORIGIN,'origin_date_local':'2026-12-30','purpose':'Visual-only album binding, entry icon, collector seal; current card plates and gameplay content unchanged.','prompt_file':'generation_prompts.json','producer':'prepare_album_art.py','pillow':pillow_version,'webp_codec':features.version('webp'),'images':images}
        data=(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n').encode('utf-8')
        file=HERE/'album_art_manifest.json'
        if a.check: assert file.read_bytes()==data,'Manifest mismatch'
        elif not file.exists() or file.read_bytes()!=data: file.write_bytes(data)
    for r in images: print(r['id'],r['canvas'],r['runtime_alpha_bbox_gt16'],r['bytes'],r['sha256'])
if __name__=='__main__': main()
