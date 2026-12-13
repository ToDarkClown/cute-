"""Produce S7-5B reproducible real-clock video and check canonical simulation traces."""
from __future__ import annotations
import argparse
import json
import subprocess
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

LEVELS = ('G050','G100','G150','G200','G300')

def report(path: Path, name: str) -> dict:
    return json.loads((path / (name + '.json')).read_text(encoding='utf-8'))

def compare(before: Path, after: Path) -> dict:
    gate = 's7_5b_regional_boss_test'
    a, b = report(before,gate),report(after,gate)
    if a['failures'] or b['failures'] or a['outcomes'] != b['outcomes']:
        raise ValueError('An acceptance run failed or gameplay traces differ.')
    return {'before_assertions':a['assertions'],'after_assertions':b['assertions'],
            'matching_cases': list(a['outcomes']), 'events':sum(len(v['events']) for v in a['outcomes'].values())}

def encode(src: Path,dst: Path):
    meta = report(src,'s7_5b_live_capture')
    if meta['failures']:
        raise ValueError('Do not encode a failed evidence run.')
    dst.mkdir(parents=True,exist_ok=True)
    for key, case in meta['live'].items():
        if case['speed'] != 1.5 or len(case['samples']) < 15:
            raise ValueError('Expected a real 1.5x run.')
        lines = ['ffconcat version 1.0']
        for i, sample in enumerate(case['samples']):
            f = (src / f'{key}_{i:04}.jpg').resolve().as_posix()
            span = (case['samples'][i+1][0]-sample[0])/1000000 if i+1<len(case['samples']) else .05
            lines += [f"file '{f}'",f'duration {span:.7f}']
        lines.append(f"file '{f}'")
        listfile = src / f'{key}_ffconcat.txt'
        listfile.write_text('\n'.join(lines)+'\n',encoding='utf-8')
        subprocess.run(['ffmpeg','-v','error','-y','-f','concat','-safe','0','-i',str(listfile),
                        '-vf','fps=30,scale=1280:720,format=yuv420p','-c:v','libx264',
                        '-preset','veryfast','-crf','20','-movflags','faststart',
                        str(dst/(key+'.mp4'))],check=True)

def collage(d: Path, out: Path):
    canvas=Image.new('RGB',(1280,1214),'#f6ecd8')
    draw=ImageDraw.Draw(canvas)
    title=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',31)
    fa=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',21)
    draw.text((28,20),'S7-5B｜五区首领 · Godot 实机',font=title,fill='#493321')
    names=('厚壳石犰 · 张壳破绽','犁沟滚团 · 拦截','荆篱召集者 · 吹号','萤灯伏壳 · 张壳反击','古根召集者 · 根脉召唤')
    content=report(d,'s7_5b_live_capture')['live']
    for i,(key,name) in enumerate(zip(LEVELS,names)):
        c=content[key]
        event=next((e for e in c['events'] if e['kind']=='boss_cast'),None)
        if event is None: raise ValueError(key+' no cast')
        frame=next((j for j,s in enumerate(c['samples']) if s[1]>=event['tick']+3),0)
        original=d/f'{key}_{frame:04}.jpg'
        with Image.open(original) as img:
            chunk=img.convert('RGB')
            chunk=chunk.resize((604,340),Image.Resampling.LANCZOS)
        x=24+(i%2)*626; y=78+(i//2)*370
        draw.text((x,y),key+'  '+name,font=fa,fill='#493321')
        canvas.paste(chunk,(x,y+31))
    canvas.save(out,quality=91,optimize=True)

if __name__ == '__main__':
    p=argparse.ArgumentParser()
    p.add_argument('before_gate',type=Path);p.add_argument('after_gate',type=Path)
    p.add_argument('before_live',type=Path);p.add_argument('after_live',type=Path)
    p.add_argument('output',type=Path)
    x=p.parse_args()
    x.output.mkdir(parents=True,exist_ok=True)
    summary=compare(x.before_gate,x.after_gate)
    a=report(x.before_live,'s7_5b_live_capture'); b=report(x.after_live,'s7_5b_live_capture')
    if a['failures'] or b['failures']: raise ValueError('Live check failed.')
    if any(a['live'][k]['events'] != b['live'][k]['events'] for k in LEVELS):
        raise ValueError('Actual 1.5x casts changed between runs')
    summary['matching_live_cases']=list(LEVELS)
    for src,name in [(x.before_live,'before'),(x.after_live,'after')]:
        encode(src,x.output/'clips'/name)
    collage(x.after_live,x.output/'S7-5B-五区首领实机.jpg')
    (x.output/'comparison.json').write_text(json.dumps(summary,indent=2,ensure_ascii=False)+'\n',encoding='utf-8')
    print(json.dumps(summary,ensure_ascii=False))

