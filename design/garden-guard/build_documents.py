"""Render the two design contracts. Source art and active game stay unchanged."""
from pathlib import Path
import html
import io
import json
import re

from PIL import Image as PILImage
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.lib.utils import ImageReader
from reportlab.platypus import BaseDocTemplate, Frame, PageTemplate, Paragraph, Preformatted, LongTable, TableStyle, Flowable

ROOT = Path(__file__).resolve().parent
WORK = ROOT.parents[1]
WIDTH = A4[0]-88
pdfmetrics.registerFont(TTFont("GGBody","C:/Windows/Fonts/msyh.ttc",subfontIndex=0))
pdfmetrics.registerFont(TTFont("GGBold","C:/Windows/Fonts/msyhbd.ttc",subfontIndex=0))
pdfmetrics.registerFont(TTFont("GGMono","C:/Windows/Fonts/simsun.ttc",subfontIndex=0))
pdfmetrics.registerFontFamily("GGBody",normal="GGBody",bold="GGBold",italic="GGBody",boldItalic="GGBold")
S={
 "title":ParagraphStyle("Title",fontName="GGBold",fontSize=22,leading=30,spaceAfter=12,wordWrap="CJK"),
 "meta":ParagraphStyle("Meta",fontName="GGBody",fontSize=9,leading=14,textColor=colors.HexColor("#666666"),spaceAfter=11,wordWrap="CJK"),
 "body":ParagraphStyle("Body",fontName="GGBody",fontSize=10,leading=16,spaceAfter=7,wordWrap="CJK",allowWidows=0,allowOrphans=0),
 "h1":ParagraphStyle("H1",fontName="GGBold",fontSize=15,leading=21,spaceBefore=15,spaceAfter=8,keepWithNext=True,wordWrap="CJK"),
 "h2":ParagraphStyle("H2",fontName="GGBold",fontSize=11.5,leading=17,spaceBefore=11,spaceAfter=5,keepWithNext=True,wordWrap="CJK"),
 "table":ParagraphStyle("Table",fontName="GGBody",fontSize=8.6,leading=13,wordWrap="CJK",splitLongWords=True),
 "th":ParagraphStyle("TH",fontName="GGBold",fontSize=8.6,leading=13,wordWrap="CJK"),
 "bullet":ParagraphStyle("Bullet",fontName="GGBody",fontSize=10,leading=16,leftIndent=11,firstLineIndent=-9,spaceAfter=5,wordWrap="CJK"),
 "code":ParagraphStyle("Code",fontName="GGMono",fontSize=8.2,leading=12,leftIndent=7,spaceAfter=9),
}


def inline(value):
    value=html.escape(value)
    value=re.sub(r"\*\*(.+?)\*\*",r"<b>\1</b>",value)
    value=re.sub(r"`([^`]+)`",r'<font name="GGMono">\1</font>',value)
    return value


class Diagram(Flowable):
    def __init__(self,kind):
        super().__init__();self.kind=kind;self.width=WIDTH;self.height=170 if kind=="modes" else 245
    def draw(self):
        c=self.canv;c.setFont("GGBody",9);c.setStrokeColor(colors.HexColor("#bbbbbb"))
        if self.kind=="modes":
            def box(x,y,w,h,title,lines):
                c.setFillColor(colors.HexColor("#f5f5f5"));c.roundRect(x,y,w,h,5,stroke=1,fill=1)
                c.setFillColor(colors.black);c.setFont("GGBold",11);c.drawCentredString(x+w/2,y+h-21,title)
                c.setFont("GGBody",9)
                for n,t in enumerate(lines):c.drawCentredString(x+w/2,y+h-43-n*16,t)
            box(3,51,190,108,"主模式：布阵守护",["准备 → 自动战斗 → 关卡成长","失焦或转桌边：主线暂停","真实伙伴、道路、攻击与治疗"])
            box(WIDTH-193,51,190,108,"桌边模式：陪伴营地",["一兔、一田、一个守护位","后台在线生长，休眠不补跑","补给限量，下一次出征使用"])
            c.line(198,110,WIDTH-198,110);c.line(198,107,198,113);c.line(WIDTH-198,107,WIDTH-198,113)
            c.setFont("GGBody",8);c.drawCentredString(WIDTH/2,123,"保存后切换")
            c.setFillColor(colors.HexColor("#666666"));c.drawCentredString(WIDTH/2,25,"两种节奏，共享进度；此图为方案示意，不是已实现截图")
        else:
            plan=json.loads((ROOT/"asset_plan.json").read_text(encoding="utf8"))
            for n,a in enumerate(plan["actors"]):
                col=n%4;row=n//4;x=col*(WIDTH/4);y=132-row*104
                clip=next(c for c in a["clips"] if c["name"]=="idle")
                e=next(e for e in plan["files"] if e["alias"]==clip["source_alias"])
                with PILImage.open(WORK/plan["source_root"]/e["source_path"]) as im:
                    tile=im.convert("RGBA").crop((0,0,*a["cell"]))
                    c.drawImage(ImageReader(tile),x+18,y+23,width=88,height=66,preserveAspectRatio=True,anchor="c",mask="auto")
                c.setFillColor(colors.black);c.setFont("GGBody",9);c.drawCentredString(x+WIDTH/8,y+10,a["name"])
                c.setFont("GGBody",8);c.drawCentredString(x+WIDTH/8,y-5,a["id"]+" / "+a["stage"])
            c.setFont("GGBody",8);c.setFillColor(colors.HexColor("#666666"));c.drawString(0,0,"现有原图待机首格速查；新角色用途为本方案拟定，尚未进入活动审核基线")


class PDF(BaseDocTemplate):
    def __init__(self,path,title):
        super().__init__(str(path),pagesize=A4,leftMargin=44,rightMargin=44,topMargin=44,bottomMargin=45,title=title,author="Codex")
        self.label=title
        self.addPageTemplates(PageTemplate(id="main",frames=[Frame(44,45,WIDTH,A4[1]-89,leftPadding=0,rightPadding=0,topPadding=0,bottomPadding=0)],onPage=self.footer))
        self.index=0
    def footer(self,c,doc):
        c.saveState();c.setFillColor(colors.HexColor("#666666"));c.setFont("GGBody",8)
        c.drawString(44,24,self.label);c.drawRightString(A4[0]-44,24,str(doc.page));c.restoreState()
    def afterFlowable(self,f):
        if isinstance(f,Paragraph) and f.style.name in ("H1","H2"):
            key=f"section-{self.index}";self.index+=1
            self.canv.bookmarkPage(key);self.canv.addOutlineEntry(f.getPlainText(),key,level=0 if f.style.name=="H1" else 1)


def widths(header):
    return {
     "文件":[.31,.32,.37],"内容":[.16,.40,.44],"情形":[.24,.38,.38],
     "作物":[.23,.16,.17,.44],"伙伴":[.19,.17,.35,.29],"来客":[.18,.17,.26,.39],
     "关卡":[.34,.18,.48],"画面情形":[.20,.42,.38],"验收组":[.17,.53,.30],
     "资料":[.40,.25,.35],"素材别名":[.24,.34,.16,.26],"新素材 ID":[.23,.35,.13,.29],
     "角色 / 动画":[.24,.31,.23,.22],"关卡与场地":[.17,.08,.75],
    }.get(header)


def table(rows):
    weights=widths(rows[0][0]) or [1/len(rows[0])]*len(rows[0])
    if len(weights)!=len(rows[0]):weights=[1/len(rows[0])]*len(rows[0])
    values=[[Paragraph(inline(c),S["th" if n==0 else "table"]) for c in row] for n,row in enumerate(rows)]
    t=LongTable(values,colWidths=[WIDTH*w for w in weights],repeatRows=1,hAlign="LEFT")
    t.setStyle(TableStyle([("GRID",(0,0),(-1,-1),.4,colors.HexColor("#d7d7d7")),("BACKGROUND",(0,0),(-1,0),colors.HexColor("#eaeaea")),("ROWBACKGROUNDS",(0,1),(-1,-1),[colors.white,colors.HexColor("#fafafa")]),("VALIGN",(0,0),(-1,-1),"TOP"),("LEFTPADDING",(0,0),(-1,-1),6),("RIGHTPADDING",(0,0),(-1,-1),6),("TOPPADDING",(0,0),(-1,-1),5),("BOTTOMPADDING",(0,0),(-1,-1),5),("NOSPLIT",(0,max(1,len(values)-2)),(-1,-1))]))
    t.spaceBefore=3;t.spaceAfter=9
    return t


def inject(path,tag,fragment):
    text=path.read_text(encoding="utf8")
    start,end=f"<!-- {tag}:START -->",f"<!-- {tag}:END -->"
    insertion=start+"\n"+fragment.read_text(encoding="utf8").rstrip()+"\n"+end
    if start in text:text=re.sub(re.escape(start)+r"[\s\S]*?"+re.escape(end),lambda _:insertion,text)
    else:text=text.replace(f"<!-- {tag} -->",insertion)
    path.write_text(text,encoding="utf8")


def build(path,title):
    lines=path.read_text(encoding="utf8").splitlines();flow=[];i=0
    while i<len(lines):
        line=lines[i].strip();i+=1
        if not line or line.startswith("<!--"):continue
        if line.startswith("# "):
            flow.append(Paragraph(inline(line[2:]),S["title"]));continue
        if line.startswith("版本 "):
            flow.append(Paragraph(inline(line)+"<br/>PDF书签可跳转章节与素材清单。",S["meta"]));continue
        if line.startswith("## "):
            heading=line[3:];flow.append(Paragraph(inline(heading),S["h1"]))
            if heading.startswith("4 两模式"):flow.append(Diagram("modes"))
            if heading.startswith("1 数量"):flow.append(Diagram("actors"))
            continue
        if line.startswith("### "):
            flow.append(Paragraph(inline(line[4:]),S["h2"]));continue
        if line.startswith("|"):
            rows=[]
            while True:
                cells=[c.strip() for c in line.strip("|").split("|")]
                if not all(re.fullmatch(r":?-+:?",c) for c in cells):rows.append(cells)
                if i>=len(lines) or not lines[i].strip().startswith("|"):break
                line=lines[i].strip();i+=1
            flow.append(table(rows));continue
        if line.startswith("```"):
            code=[]
            while i<len(lines) and not lines[i].strip().startswith("```"):
                code.append(lines[i]);i+=1
            i+=1;flow.append(Preformatted("\n".join(code),S["code"]));continue
        if line.startswith("- ") or re.match(r"^\d+\.\s",line):
            value="• "+line[2:] if line.startswith("- ") else line
            flow.append(Paragraph(inline(value),S["bullet"]));continue
        group=[line]
        while i<len(lines) and lines[i].strip() and not re.match(r"^(#|\||```|- |\d+\.\s|<!--)",lines[i].strip()):
            group.append(lines[i].strip());i+=1
        flow.append(Paragraph(inline(" ".join(group)),S["body"]))
    out=path.with_suffix(".pdf");PDF(out,title).build(flow);print(out.name,out.stat().st_size)


if __name__=="__main__":
    inject(ROOT/"守住萝卜田_双模式开发总纲.md","LEVEL_APPENDIX",ROOT/"level_appendix.generated.md")
    inject(ROOT/"素材调用与登记规范.md","ASSET_APPENDIX",ROOT/"asset_appendix.generated.md")
    build(ROOT/"守住萝卜田_双模式开发总纲.md","守住萝卜田  双模式开发总纲 GG1.0.0")
    build(ROOT/"素材调用与登记规范.md","守住萝卜田  素材调用与登记规范 GG-ART1.0")
