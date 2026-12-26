"""Make review-only contact sheets (Pillow). Never edits source sprites or starts Godot.
Each sheet groups the approved original and four actual registered atlas directions;
the bare model keeps the native door size; road contact belongs to actual window captures.
"""
from __future__ import annotations
import argparse, json
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont

ROOT=Path(__file__).resolve().parents[1]
GAME=ROOT/"game"
DIRECTIONS=(("west","西门"),("east","东门"),("north","北门"),("south","南门"))
def font(n):
    for s in ("C:/Windows/Fonts/msyh.ttc","C:/Windows/Fonts/msyhbd.ttc","DejaVuSans.ttf"):
        try:return ImageFont.truetype(s,n)
        except OSError:pass
    return ImageFont.load_default()
def draw(theme,rows,out):
    cw,ch=190,151
    img=Image.new("RGB",(cw*5,ch*len(rows)+52),(248,244,232)); d=ImageDraw.Draw(img)
    for col,name in enumerate(["原画（对照）"]+[s for _,s in DIRECTIONS]):
        d.text((col*cw+12,12),name,fill="#4c4334",font=font(18))
    for row,skin in enumerate(rows):
        ref=GAME/skin["battle_texture"].removeprefix("res://");base=GAME/"tests/m32_home_art"/theme/ref.stem
        meta=json.loads((base/"anchors.json").read_text("utf-8-sig")) if (base/"anchors.json").exists() else {}
        for j,face in enumerate(["reference"]+[k for k,_ in DIRECTIONS]):
            x=j*cw;y=52+row*ch
            d.rectangle([x+1,y+1,x+cw-1,y+ch-1],fill=("#f2eadb" if not j else "#e8ecdb"),outline="#c9c6af")
            p=ref if j==0 else base/(face+".png")
            if not p.exists():d.text((x+25,y+45),"未交付",font=font(15),fill="#93584a");continue
            src=Image.open(p).convert("RGBA")
            crop=src.getchannel("A").getbbox()
            if not crop:continue
            small=src.crop(crop);scale=min(151/small.width,105/small.height)
            sm=small.resize((max(1,round(scale*small.width)),max(1,round(scale*small.height))),Image.Resampling.LANCZOS)
            px=x+(cw-sm.width)//2;py=y+(121-sm.height)//2
            # Do not paint a road the width of the doorway; real game roads and real
            # camera fits are documented separately in the native window collection.
            img.paste(sm,(px,py),sm)
            d.text((x+8,y+124),skin["name"] if not j else str(skin["skin_id"]).removeprefix("s74_landmark_home_"+theme+"_"),font=font(11 if j else 15),fill="#4b4a3b")
    img.save(out)
if __name__=="__main__":
    a=argparse.ArgumentParser(description=__doc__);a.add_argument("out",type=Path);a.add_argument("--theme",default="");p=a.parse_args()
    p.out.mkdir(parents=True,exist_ok=True)
    skins=json.loads((GAME/"data/s7_4_landmark_homes.json").read_text("utf8"))["skins"]
    for theme in sorted(set(r["theme"] for r in skins)):
        if p.theme and p.theme!=theme:continue
        draw(theme,[r for r in skins if r["theme"]==theme],p.out/(theme+"-four-facing-review.png"))
