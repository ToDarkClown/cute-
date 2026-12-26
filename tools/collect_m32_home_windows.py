"""Collect real native window crops separately from model renders. Pillow required.
Does not launch Godot, render new art, or change original/native screenshots.
Requires successful serial per-theme verification matching the present PNG hashes.
"""
import argparse,json,re
from pathlib import Path
from PIL import Image,ImageDraw
from audit_m32_home_art import ROOT,audit
from preview_m32_home_art import font
from verify_m32_home_art import SAMPLES

def read(p):return json.loads(Path(p).read_text("utf8"))
def current_sources(rows,theme):
    return {(r["skin_id"],r["facing"]):(r.get("sha256"),r.get("sill_a"),r.get("sill_b")) for r in rows if r["skin_id"].startswith("s74_landmark_home_"+theme+"_")}
def pair(v):
    return tuple(float(x) for x in re.findall(r"[-+]?[0-9]+(?:[.][0-9]+)?",v))

def collect(out):
    base=ROOT/"tmp/checks";out.mkdir(parents=True,exist_ok=True); inv=audit();result={};missing=[]
    for theme,code in SAMPLES.items():
        found=False
        indices=sorted(base.glob("M32-four-homes-*/index.json"),key=lambda p:p.stat().st_mtime,reverse=True)
        for i in indices:
            rows=read(i)
            tasks={r["label"]:r for r in rows if r["idle"] and not r["error"]}
            if theme+"/native-shop" not in tasks or theme+"/technical-and-all-actual" not in tasks:continue
            if current_sources(read(i.parent/"asset-inventory.json")["skins"],theme)!=current_sources(inv["skins"],theme):continue
            tech=read(Path(tasks[theme+"/technical-and-all-actual"]["evidence"])/"m32_home_four_test.json")
            folder=Path(tasks[theme+"/native-shop"]["evidence"]);q=read(folder/"m32_play.json")
            if not q["complete"] or q["failures"] or not q["ready"]["native"] or pair(str(q["ready"]["size"]))!=(1280.0,720.0):continue
            if not (folder/"purchase-feedback.png").is_file():continue
            if not all(r.get("ui_purchase", False) for r in q["ready"]["home_shop"][1:]):continue
            result[theme]={"index":str(i.relative_to(ROOT)),"technical_checks":tech["checks"],"technical":tech["technical"],"actual":tech["actual"],"windows":[]}
            shops=q["ready"]["home_shop"];cw,ch=202,187; canvas=Image.new("RGB",(cw*3,ch*2+44),"#f2ece1");draw=ImageDraw.Draw(canvas)
            draw.text((10,8),theme+" · "+code+" · 真实窗口原尺寸局部",font=font(17),fill="#3f382c")
            for j,r in enumerate(shops):
                short=r["id"].split("s74_landmark_home_"+theme+"_")[1]
                shot=folder/("home-"+short+".png")
                geom=next(g for g in tech["rows"] if g["test"].startswith(code+"/") and g["skin"]==r["id"])
                assert geom["path"]==r["path"] and shot.is_file() and not any(r[k] for k in ("cap_visible","covered_feet","treasure_conflicts")),r
                x,y=pair(geom["origin"]);w,h=pair(geom["size"])
                # S5 MAP_ORIGIN=(12,90) in the 1280x720 captured viewport.
                # Keep the HP plate and entry; no scaling/overpainting of the crop.
                l=round(x+w/2+12-cw/2);t=round(y+h/2+90-87)
                with Image.open(shot) as im:
                    assert im.size==(1280,720)
                    l=max(0,min(l,im.width-cw));t=max(0,min(t,im.height-156))
                    crop=im.crop((l,t,l+cw,t+156))
                ox=(j%3)*cw;oy=44+(j//3)*ch;canvas.paste(crop,(ox,oy))
                name=next(c["name"] for c in read(ROOT/"game/data/s7_4_landmark_homes.json")["skins"] if c["skin_id"]==r["id"])
                draw.text((ox+4,oy+160),name+" · "+{"west":"西","east":"东","north":"北","south":"南"}[r["face"]]+"门",font=font(13),fill="#4c4537")
                result[theme]["windows"].append({"id":r["id"],"face":r["face"],"image":str(shot.relative_to(ROOT)),"crop":[l,t,l+cw,t+156]})
            canvas.save(out/(theme+"-actual-windows.png"));found=True;break
        if not found:missing.append(theme)
    if not missing:
        theme_names={"spring":"春","summer":"夏","autumn":"秋","forest":"幽林","snow":"雪地","ancient":"古森"}
        cat={r["skin_id"]:r["name"] for r in read(ROOT/"game/data/s7_4_landmark_homes.json")["skins"]}
        for chosen,label in [(0,"六区默认仓"),(-1,"六区商城仓示例")]:
            canvas=Image.new("RGB",(606,426),"#f2ece1");draw=ImageDraw.Draw(canvas)
            draw.text((10,7),label+" · 原生窗口实景（1:1局部）",font=font(18),fill="#3f382c")
            for n,theme in enumerate(["spring","summer","autumn","snow","forest","ancient"]):
                t=result[theme]["windows"][chosen]
                with Image.open(ROOT/t["image"]) as im:
                    piece=im.crop(tuple(t["crop"]))
                x=n%3*202;y=n//3*189+42;canvas.paste(piece,(x,y))
                draw.text((x+4,y+160),SAMPLES[theme]+" "+theme_names[theme]+" · "+cat[t["id"]],font=font(13),fill="#4c4537")
            canvas.save(out/("six-default-actual.png" if chosen==0 else "six-shop-actual.png"))
    summary={"count":sum(len(v["windows"]) for v in result.values()),"missing":missing,"themes":result,"note":"Crops of 1280x720 native screenshots only. No image synthesis or scale."}
    (out/"native-evidence-index.json").write_text(json.dumps(summary,ensure_ascii=False,indent=2),encoding="utf8")
    print(summary["count"],"real window crops; missing",missing)
    return int(bool(missing))
def compare_original_doors(out,previous):
    """Pair the same six real screenshots; keep viewport pixels at 1:1."""
    old=read(previous/"native-evidence-index.json"); new=read(out/"native-evidence-index.json")
    selected=("snow","forest","ancient")
    page=Image.new("RGB",(606,398),"#f2ece1");d=ImageDraw.Draw(page)
    for row,(label,index,book) in enumerate((("修正前 · 斜门与加宽入口",old,previous),("修正后 · 原门比例、南向正视",new,out))):
        y=row*199;d.text((8,y+2),label,font=font(16),fill="#453b30")
        for col,theme in enumerate(selected):
            entry=index["themes"][theme]["windows"][0]
            if (ROOT/entry["image"]).is_file():
                with Image.open(ROOT/entry["image"]) as im: crop=im.crop(tuple(entry["crop"]))
            else:
                # The saved default tile is an exact unscaled crop of this index.
                with Image.open(book/(theme+"-actual-windows.png")) as ref: crop=ref.crop((0,44,202,200))
            page.paste(crop,(202*col,y+28));d.text((202*col+7,y+180),SAMPLES[theme],font=font(11),fill="#544b36")
    page.save(out/"P07-P12-P08-before-after-1to1.png")

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument("out",type=Path);parser.add_argument("--compare-to",type=Path)
    a=parser.parse_args();rc=collect(a.out)
    if not rc and a.compare_to:compare_original_doors(a.out,a.compare_to)
    raise SystemExit(rc)
