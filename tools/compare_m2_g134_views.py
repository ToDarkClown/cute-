"""Build reproducible contact sheets from actual before/after native screenshots.
Uses Windows GDI+ (stdlib + Windows PowerShell), no image packages or network.
Order: B-off, B-on, C2-off, C2-on, output directory.
"""
import argparse, base64, json, re, subprocess
from pathlib import Path
from statistics import mean
def collect(paths,out):
    out=out.resolve();out.mkdir(parents=True,exist_ok=True)
    rows=[json.loads((p/'m2-visual.json').read_text(encoding='utf8')) for p in paths]
    q=lambda s:"'"+str(s).replace("'","''")+"'"
    def img(i,name):return q((paths[i]/name).resolve())
    ps=["$ErrorActionPreference='Stop';Add-Type -AssemblyName System.Drawing",r"""
function Canvas($width,$height) {
 $script:sheet=New-Object Drawing.Bitmap $width,$height; $script:g=[Drawing.Graphics]::FromImage($sheet)
 $g.Clear([Drawing.ColorTranslator]::FromHtml('#f9f2e8')); $g.TextRenderingHint=[Drawing.Text.TextRenderingHint]::AntiAliasGridFit
 $g.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
}
function Label($text,$x,$y,$size) {
 $f=New-Object Drawing.Font('Microsoft YaHei',[float]$size,[Drawing.FontStyle]::Regular,[Drawing.GraphicsUnit]::Pixel)
 $brush=New-Object Drawing.SolidBrush([Drawing.ColorTranslator]::FromHtml('#453d32'))
 $g.DrawString($text,$f,$brush,[float]$x,[float]$y);$brush.Dispose();$f.Dispose()
}
function Crop($path,$x,$y,$w,$h,$sx,$sy,$sw,$sh) {
 $im=[Drawing.Image]::FromFile($path)
 $g.DrawImage($im,(New-Object Drawing.Rectangle $x,$y,$w,$h),$sx,$sy,$sw,$sh,[Drawing.GraphicsUnit]::Pixel)
 $im.Dispose()
}
function SavePic($f) {$sheet.Save($f,[Drawing.Imaging.ImageFormat]::Jpeg);$g.Dispose();$sheet.Dispose()}
"""]
    def do(s):ps.append(s)
    do('Canvas 1064 888')
    do("Label 'G134｜同格同阵对照 · 默认状态不悬停' 22 10 26")
    do("Label '左：M1 旧版　　右：M2 新版　　保留真实道路、风景、守卫大小和脚格' 22 52 17")
    for i,r in enumerate(rows):
        dx=18+i%2*528;dy=89+i//2*392
        feet=[list(map(float,re.findall(r'[-+]?\d+(?:\.\d+)?',g['native']))) for g in r['feet1280']]
        left=max(0,round(mean(f[0] for f in feet))-152);top=max(0,round(mean(f[1] for f in feet))-135)
        label=('原道路 B · 3×3' if len(r['group'])==9 else '新道路 C2 · 2×2')+(' · M1' if r['baseline'] else ' · M2')
        do(f'Label {q(label)} {dx} {dy} 19');do(f"Crop {img(i,'m2-02-idle-natural.png')} {dx} {dy+29} 504 338 {left} {top} 304 204")
    do('SavePic '+q(out/'G134-M2-常态紧邻前后对照.jpg'));do('Canvas 1140 758')
    do("Label 'G134｜C2 / 960×540 大字 · 同一守卫属性卡实景' 16 8 21")
    for j,i in enumerate([2,3]):
        y=45+j*352
        do(f"Crop {img(i,'m2-07-small-card.png')} 12 {y} 614 345 0 0 960 540")
        do(f"Label {q('旧 M1 · 实际窗口' if j==0 else '新 M2 · 实际窗口')} 643 {y+2} 21")
        do(f"Crop {img(i,'m2-07-small-card.png')} 643 {y+38} 481 262 0 85 481 262")
    do('SavePic '+q(out/'G134-C2-小窗卡片前后对照.jpg'))
    do('Canvas 1024 812')
    do("Label 'C2｜常态、悬停、低血与护盾' 18 12 23")
    for j,i in enumerate([2,3]):
        y=54+j*374
        do(f"Label {q('M1 原版' if j==0 else 'M2 新版')} 21 {y} 18")
        for col,(name,caption) in enumerate([('m2-02-idle-natural.png','常态'),('m2-03-hover-rear.png','悬停后排'),('m2-05-hud-low-shield.png','低血与护盾')]):
            x=17+col*337
            do(f"Label {q(caption)} {x} {y+30} 16")
            do(f"Crop {img(i,name)} {x} {y+59} 319 261 13 190 220 180")
    do('SavePic '+q(out/'G134-C2-默认与锁定后排的差别.jpg'))
    command=base64.b64encode('\n'.join(ps).encode('utf-16le')).decode()
    subprocess.run(['powershell','-NoProfile','-NonInteractive','-EncodedCommand',command],check=True)
    data=[]
    for p,r in zip(paths,rows):
        main=json.loads((p/'rework_play.json').read_text(encoding='utf8'))
        data.append({'dir':p.name,'switch':not r['baseline'],'formation':r['group'],'passed':sum(e.get('ok') is True for e in main['steps']),'failures':main['failures'],'prep':r.get('prep_perf'),'wave':r.get('real_fight_frame_intervals')})
    (out/'m2-comparison.json').write_text(json.dumps(data,ensure_ascii=False,indent=2),encoding='utf8')
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('before_B',type=Path);p.add_argument('after_B',type=Path);p.add_argument('before_C2',type=Path);p.add_argument('after_C2',type=Path);p.add_argument('output',type=Path)
    a=p.parse_args();collect([a.before_B,a.after_B,a.before_C2,a.after_C2],a.output)
