"""Publish original Godot evidence and small review sheets; never ingest Gemini's composites."""
import argparse,hashlib,json,shutil
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
R=Path(__file__).resolve().parents[1]
def read(p):return json.loads(p.read_text(encoding="utf-8"))
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument("--minimum",type=int,required=True);ap.add_argument("--baseline",type=Path,required=True);ap.add_argument("--out",type=Path,required=True)
    a=ap.parse_args();a.baseline=a.baseline.resolve();out=a.out
    if not out.resolve().is_relative_to((R/"design/garden-guard").resolve()):raise ValueError("deliver only inside the project's design evidence area")
    out.mkdir(exist_ok=True,parents=True)
    approved={}
    for path in (R/"tmp/checks").glob("m32b2-P*-*/m32_play.json"):
        try:
            stamp=int(path.parent.name.rsplit("-",1)[-1])
            if stamp<a.minimum:continue
            d=read(path);ready=d["ready"]
            if not(d["complete"] and not d["failures"] and ready["native"] and ready.get("m3c_art") and ready["scenery"]=="B2"):continue
            for im in path.parent.glob("*.png"):
                if Image.open(im).size!=(1280,720):continue
                key=(ready["sample"],im.name)
                if key not in approved or stamp>approved[key][0]:approved[key]=(stamp,im,path)
        except (ValueError,KeyError,OSError):continue
    manifest={};regions={"P01":"秋","P02":"春","P03":"夏","P04":"雪","P05":"林","P06":"夏","P07":"雪","P08":"古","P09":"古","P10":"春","P11":"秋","P12":"林"}
    font=ImageFont.truetype("C:/Windows/Fonts/msyh.ttc",16)
    def listed(key,path,report):
        p=out/key;p.parent.mkdir(exist_ok=True,parents=True)
        if not p.is_file() or sha(p)!=sha(path):shutil.copyfile(path,p)
        manifest[key]={"source":path.relative_to(R).as_posix(),"report":report.relative_to(R).as_posix(),"sha256":sha(p)}
        return p
    def asset(sample,name,folder): 
        _,p,r=approved[(sample,name)]
        return listed(folder+"/"+sample+"-"+name,p,r)
    def sheet(name,arr,cols,w=480,h=270):
        canvas=Image.new("RGB",(cols*w,((len(arr)+cols-1)//cols)*(h+30)),(245,240,229));draw=ImageDraw.Draw(canvas)
        for ix,(label,p) in enumerate(arr):
            x=(ix%cols)*w;y=(ix//cols)*(h+30);draw.text((x+10,y+4),label,font=font,fill=(64,55,39))
            with Image.open(p) as im: canvas.paste(im.convert("RGB").resize((w,h),Image.Resampling.LANCZOS),(x,y+30))
        canvas.save(out/name,optimize=True)
    picks=sorted(regions)
    if all((p,"01-opening.png") in approved for p in picks):sheet("十二图-真实开局.png",[(p+" · "+regions[p],asset(p,"01-opening.png","开局")) for p in picks],3)
    battle=[]
    for p in ("P01","P02","P03","P07","P09","P12"):
        opts=[n for s,n in approved if s==p and n.startswith(("06-W","08-W")) and ("live" in n or "boss" in n)]
        name=sorted(opts)[-1] if opts else "03-live-2.png"
        if (p,name) in approved:battle.append((p+" · "+regions[p],asset(p,name,"战斗")))
    if len(battle)==6:sheet("六区-真实战斗.png",battle,3)
    pairs=[]
    for s in ("P02","P04","P07"):
        baseline=a.baseline/s/"01-scene.png"; key=(s,"01-opening.png")
        if not baseline.is_file() or key not in approved:continue
        left=listed("对照/"+s+"-before.png",baseline,baseline.parent/"m32_play.json")
        right=asset(s,key[1],"对照")
        pairs.extend([(s+" · 原表现",left),(s+" · M3-C",right)])
    if len(pairs)==6:sheet("三个关卡-同图新旧.png",pairs,2,640,360)
    dense=[]
    for sample in ("P05","P09","P12"):
        candidates=[]
        for (s,name),(_,im,report) in approved.items():
            if s!=sample or not name.startswith("04-live-"):continue
            rec=read(report); stamp=int(name[8:-4])/100
            for row in rec["steps"]:
                if row.get("elapsed_requested")==stamp and rec["ready"].get("stress"):
                    candidates.append((int(row["enemies"]),stamp,name,int(row["guards"])))
        if candidates:
            peak,tm,name,num=max(candidates)
            dense.append((f"{sample} · 人工富粮 · {num}守卫 / {peak}在场敌人",asset(sample,name,"密集")))
    if len(dense)==3:sheet("三图-高密集实战.png",dense,1,880,495)
    specials=[]
    for sample in ("P03","P04","P06","P08","P10","P11","P12"):
        rows=[(name,asset(sample,name,"特殊机制/"+sample)) for s,name in sorted(approved) if s==sample and (name.startswith("field-special-") or name.startswith("08-W"))]
        if not rows and sample in ("P08","P10"):
            middle=sorted(name for s,name in approved if s==sample and name.startswith("06-W") and name.endswith("-live.png"))
            for name in dict.fromkeys(middle[:1]+middle[-1:]):
                rows.append((sample+" · "+("订单" if sample=="P08" else "双筐")+" · 第"+name[4:6]+"波",asset(sample,name,"特殊机制/"+sample)))
        if rows:
            sheet(sample+"-特殊机制动态.png",rows,3,440,248); specials.append((sample+" · "+rows[-1][0],rows[-1][1]))
    if specials:sheet("晚波-特殊机制.png",specials,2,600,338)
    wanted=[("P01","c-hunt-", "宝物"),("P08","seal-","封格"),("P07","gate-","雪洞"),("P06","gate-","水闸入口"),("P02","field-evo-","进化")]
    for sample,prefix,label in wanted:
        legends={"01-intact":"完整宝物","02-focus":"选中集火","03-real-contact":"首批真实命中","04-damaged_light":"轻度破损（阈值夹具）","04-damaged_heavy":"重度破损（阈值夹具）","05-break-a":"最后一击","06-break-b":"破碎过渡","07-break-c":"碎片退场","08-release":"不再占格","09-claimed":"已领取后重玩","10-claimed-break-quiet":"减动模式再破箱","01-confirm":"单击文字提示","02-insufficient":"粮食不足","03-open-a":"双击开地","04-open-b":"木栅退场","05-cleared":"可部署无残影","00-preparation":"准备期入口","10-live":"入口激活","11-live":"出怪脉冲","12-live":"脉冲退场","00-draft":"三个伙伴方向","1-ready":"可进化","1-feedback":"首次支付4粮","2-ready":"可二进","2-feedback":"二次支付4粮"}
        rank={k:i for i,k in enumerate(legends)}
        items=[(name,name[len(prefix):-4]) for s,name in approved if s==sample and name.startswith(prefix)]
        items.sort(key=lambda q:rank.get(q[1],99))
        rows=[(sample+" · "+legends.get(short,short),asset(sample,name,"交互/"+label)) for name,short in items]
        if rows:sheet(label+"-连续窗口.png",rows,2,530,298)
    (out/"证据索引.json").write_text(json.dumps(manifest,indent=2,ensure_ascii=False),encoding="utf-8")
    print(len(manifest),"verified original window files")
if __name__=="__main__":main()
