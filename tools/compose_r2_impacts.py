"""Native frame contact sheets, never synthesized. Optional Pillow + system CJK font."""
import argparse,json,re,math
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont

def txt(im,xy,text,font,color=(55,44,39)):
    ImageDraw.Draw(im).text(xy,text,font=font,fill=color)

def point(value):
    if isinstance(value,(list,tuple)):return list(map(float,value))
    return list(map(float,re.findall(r"[-+]?[0-9]*\.?[0-9]+",value)))

def main():
    a=argparse.ArgumentParser();a.add_argument("evidence",type=Path);a.add_argument("--font",default="C:/Windows/Fonts/msyh.ttc");args=a.parse_args()
    root=args.evidence; data=json.loads((root/"rework_play.json").read_text(encoding="utf-8"))
    title=ImageFont.truetype(args.font,25);sm=ImageFont.truetype(args.font,16)
    captures={r["capture"]:r for r in data["steps"] if "capture" in r}
    phases=["launch","flight","contact","impact","decay"];titles=["起手","飞行","触地 / 接触","反馈","消散"]
    board=(250,157); tile=(252,181)
    def crop(r,src):
        xf=point(r["screen_origin"]); z=point(r["screen_scale"]); canvas=point(r["viewport"])
        fx=[e for e in r["fx"] if e["kind"] in ("shot","rescue","relay")]
        coords=[point(e[k]) for e in fx for k in ('a','b')];xs=[p[0] for p in coords];ys=[p[1] for p in coords]
        native=src.size
        xx=(xf[0]+z[0]*(max(xs)+min(xs))/2)*native[0]/canvas[0];yy=(xf[1]+z[1]*((max(ys)+min(ys))/2-14))*native[1]/canvas[1]
        w=max(board[0],math.ceil((max(xs)-min(xs)+82)*z[0]*native[0]/canvas[0]));h=round(w*board[1]/board[0]);h=max(h,math.ceil((max(ys)-min(ys)+70)*native[1]/canvas[1]));w=round(h*board[0]/board[1])
        l=max(0,min(native[0]-w,round(xx-w/2)));t=max(0,min(native[1]-h,round(yy-h/2)))
        src=src.crop((l,t,l+w,t+h)).resize(board,Image.Resampling.LANCZOS)
        return src
    def page(name,pairs):
        margin=12; left=102
        bg=Image.new("RGB",(margin*2+left+tile[0]*5,82+tile[1]*len(pairs)+24),(248,241,225));txt(bg,(12,10),name,title)
        for j,p in enumerate(titles):txt(bg,(left+margin+j*tile[0],48),p,sm)
        for i,(key,label) in enumerate(pairs):
            row=captures[key];drawn={s['stage']:s for s in row['shared_clock_frames']};y=78+i*tile[1]
            txt(bg,(12,y+45),label,sm)
            for j,stage in enumerate(phases):
                fr=drawn[stage]
                with Image.open(root/fr['filename']) as src:pic=crop(row,src)
                x=left+margin+j*tile[0];bg.paste(pic,(x,y));txt(bg,(x+2,y+board[1]),f"{fr['rendered_s']*1000:.0f} ms",sm)
        txt(bg,(margin,bg.height-22),"同一行来自同一次已结算的真实施放。数字是原生画面采到时的战场表现时钟；不同施放不会拼作一条时间线。",sm)
        bg.save(root/(name+".jpg"),quality=92)
    if set(("01-mushroom","02-longneck","03-healer")).issubset(captures):page("三位守卫 · 同一次施放的五个时刻",[("01-mushroom","蘑菇炸弹"),("02-longneck","长颈叶箭"),("03-healer","医师治疗")])
    if "06-mushroom-II" in captures:page("蘑菇落点 · 普通与两次进化",[("01-mushroom","普通"),("05-mushroom-I","一次进化"),("06-mushroom-II","二次进化")])
    if (root/"eight-treasure-native.json").is_file():
        rows=json.loads((root/"eight-treasure-native.json").read_text(encoding='utf-8'))
        if len(rows)!=8 or len({r["actor"] for r in rows})!=8:return # incomplete native collection, not an eight-role sheet
        aliases={"bigmouth":"大嘴 · 咬扣","healer":"医师 · 扫叶","fog":"雾团 · 卷雾","bell":"铃铛 · 敲铃","longneck":"长颈 · 叶箭","mushroom":"蘑菇 · 投弹","deepseek":"鸡太美 · 弹球","claude":"萝卜猫 · 折符"}
        bg=Image.new("RGB",(4*302+20,2*188+55),(248,241,225));txt(bg,(10,7),"八伙伴 · 根据真实宝箱扣耐久回执绘制",title)
        for i,row in enumerate(rows):
            x=10+i%4*302;y=48+i//4*188; f=row["frames"][1]
            with Image.open(root/f["filename"]) as src:bg.paste(src.resize((298,157),Image.Resampling.LANCZOS),(x,y))
            txt(bg,(x,y+157),aliases[row["actor"]],sm)
        bg.save(root/"八伙伴 · 寻宝实景.jpg",quality=90)
if __name__=="__main__":main()
