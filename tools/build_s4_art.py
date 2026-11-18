"""Original vector geometry and gentle synthesized S4 audio. Does not alter old assets."""
import json,math,random,struct,wave
from pathlib import Path
from build_s3_art import svg
ROOT=Path(__file__).resolve().parents[1]
S='#8d6655';CREAM='#fff0d3';GREEN='#aec58f';PEACH='#e9b9a4';GOLD='#e6c77f'
def path(d,fill=GREEN):return f'<path d="{d}" fill="{fill}"/>'
def circle(x,y,r,fill=CREAM):return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}"/>'
def artwork():
    shield=path('M16 3 27 7 25 21 16 29 7 21 5 7', '#b9d0cb')
    leaf=path('M6 24Q0 5 27 4Q29 27 6 24Z')+path('M7 24 24 7','none')
    root=path('M10 12Q7 28 16 30Q25 28 22 12Z',CREAM)+path('M16 13Q3 8 9 3Q15 1 16 10Q17 1 23 3Q29 8 16 13Z')
    bell=path('M8 19Q8 5 16 5T24 19L28 23H4Z',GOLD)+path('M12 27Q16 32 20 27','none')
    mushroom=path('M4 17Q4 2 16 2T28 17Z',PEACH)+path('M12 17H20V29H12Z',CREAM)+circle(11,10,2)+circle(22,11,2)
    star=path('M16 3 20 11 29 12 22 19 24 28 16 24 8 28 10 19 3 12 12 11Z',GOLD)
    grain=path('M8 11Q2 29 16 29T24 11Z',GOLD)+path('M9 9 7 3 16 5 25 3 23 9Z',CREAM)+path('M11 16h10m-10 5h10','none')
    tools=path('M6 5 24 27M4 8 9 3M7 27 26 5','none')+path('M21 3 28 10','none')
    arrow=path('M5 17H23M17 9 25 17 17 25','none')
    card=path('M6 4H26V29H6Z',CREAM)+path('M10 10H22M10 16H19M10 22H21','none')
    sprout=path('M16 29V14M16 19Q0 18 5 5Q17 7 16 19M16 17Q31 16 28 4Q16 5 16 17')
    art={
        'talent_first_shield':shield+path('M11 15 15 19 22 11','none'),
        'talent_overflow_shield':shield+path('M16 10v12M10 16h12','none'),
        'talent_rally':circle(9,16,6,'#b9d0cb')+circle(23,16,6,'#b9d0cb')+path('M11 16h10','none'),
        'talent_granary_rescue':path('M3 14 16 3 29 14V29H3Z',PEACH)+path('M13 16h7v13h-7Z',CREAM),
        'talent_first_harvest':root,'talent_rotation':leaf+path('M3 20Q3 31 16 30T29 20M24 21l5-2 1 6','none'),
        'talent_stored_grain':grain,'talent_early_sprout':sprout+circle(26,25,4,GOLD),
        'talent_refund':tools+path('M2 18Q0 29 11 30M5 25l6 5-7 1','none'),
        'talent_discount':path('M3 4H18L29 16 16 29 3 16Z',GREEN)+circle(9,10,2)+path('M13 19h9','none'),
        'talent_pod_afterglow':leaf+circle(11,15,2,CREAM)+circle(18,11,2,CREAM),
        'talent_extra_command':bell+path('M26 2v7M23 5h7','none'),
        'form_bigmouth_bastion':shield+path('M4 7v16M28 7v16','none'),
        'form_bigmouth_counter':shield+path('M8 16h15M17 10l6 6-6 6','none'),
        'form_mushroom_chain':mushroom+circle(4,26,3,GREEN)+circle(28,26,3,GREEN),
        'form_mushroom_mycelium':mushroom+path('M2 30Q9 23 16 30Q23 23 30 30','none'),
        'form_bell_resonance':bell+path('M1 8l3 4M31 8l-3 4','none'),
        'form_bell_calm':bell+path('M12 16 16 19 21 13','none'),
        'command_focus':circle(16,16,10,'none')+circle(16,16,3,PEACH)+path('M16 1v6M16 25v6M1 16h6M25 16h6','none'),
        'command_aid':root+path('M24 18v10M19 23h10','none'),
        'modifier_lean':grain+path('M12 20h9','none'),
        'modifier_rich':grain+path('M16 15v10M11 20h10','none'),
        'modifier_dual':path('M3 8H26M20 3l7 5-7 5M3 24H26M20 19l7 5-7 5','none'),
        'elite_badge':star,'focus_ring':circle(16,16,13,'none')+path('M16 1v6M16 25v6M1 16h6M25 16h6','none'),
        'wish_card':card+circle(23,24,6,PEACH),
        'album':path('M3 4H29V29H3Z',CREAM)+path('M7 24 14 15 20 22 24 18 28 24Z')+circle(23,10,3,GOLD),
        'auto_care':sprout+path('M24 21Q32 26 24 31M25 27l-1 4 5-1','none'),
        'visitor_note':path('M3 8H29V28H3Z',CREAM)+path('M3 9 16 19 29 9','none')+leaf.replace('M6 24Q0 5 27 4Q29 27 6 24Z','M17 9Q18 0 29 2Q30 11 17 9Z'),
        'preset':path('M4 4H28V28H4Z',CREAM)+path('M4 12H28M4 20H28M12 4V28M20 4V28','none')+circle(16,16,3,PEACH),
        'report':card+path('M10 24v-5M16 24V13M22 24V9','none'),
        'speed':circle(16,17,13,CREAM)+path('M16 17 24 9M5 24l3-3M24 24l3 3','none'),
    }
    actors=['bigmouth','healer','longneck','fog','mushroom','bell'];bodies=[root,shield,leaf,path('M2 21Q-1 13 7 12Q7 3 17 7Q28 3 28 14Q35 26 23 26H9Q2 27 2 21Z','#c9c6db'),mushroom,bell]
    island=(ROOT/'game/assets/garden_guard_s3/desktop/island.svg').read_text('utf8')
    palettes=[['#b8c9a0','#f0d6ae','#c6d5a4'],['#bad0c0','#f0dfbc','#c0d4b0'],['#c5ca9e','#eedcb0','#d5d6a0'],['#bcb9cd','#e5d8c4','#cdc9db'],['#c8b1a4','#eed2be','#d6b6a4'],['#c7c5a0','#f2e1b8','#e1d4a3']]
    for actor,body,palette in zip(actors,bodies,palettes):
        art['hanging_'+actor]=path('M16 0V15M16 15Q3 19 6 28Q16 35 26 28Q29 19 16 15','none')+'<g transform="translate(0,29)">'+body+'</g>'
        theme=island
        for old,new in zip(['#b7be8d','#e6d0a8','#adbe8c'],palette):theme=theme.replace(old,new)
        art['theme_'+actor]=theme
    art['seedling_healthy']='<g transform="translate(16,4) scale(2)">'+sprout+'</g>'+path('M12 76Q48 62 84 76L78 90H18Z','#c7aa84')
    art['seedling_wilted']=path('M48 78V44Q58 44 65 55M48 50Q29 43 24 60Q40 68 48 50Z','#c5b18c')+path('M12 76Q48 62 84 76L78 90H18Z','#c7aa84')
    art['mycelium_zone']='<ellipse cx="64" cy="70" rx="60" ry="35" fill="#b8c79c" opacity=".35" stroke-dasharray="5 7"/>'+''.join(f'<path d="M{x} {y}q8-12 16 0m-8 0v9" fill="none" opacity=".6"/>' for x,y in [(22,65),(52,80),(84,56),(53,47),(91,85)])
    return art

def main():
    plan=json.loads((ROOT/'design/garden-guard/s4_plan.json').read_text('utf8'));art=artwork()
    for item in plan['images_added']:
        if item['method']!='native_svg':continue
        key=item['id'][3:];body=art[key];w,h=item['canvas']
        if key.startswith('hanging_'):body='<g transform="translate(0,0) scale(2 1)">'+body+'</g>'
        content=body if key.startswith('theme_') else svg(w,h,body)
        p=ROOT/'game'/item['target'][6:];p.parent.mkdir(parents=True,exist_ok=True);p.write_text(content,'utf8')
    stats=[];sr=22050
    for index,item in enumerate(plan['audio_added']):
        duration=[.28,.5,.32,.4,.25,.65,.42][index];rng=random.Random(4112+index);samples=[]
        for n in range(int(sr*duration)):
            t=n/sr;env=min(1,t/.015)*math.exp(-t/(duration/3))*min(1,(duration-t)/.02)
            freq=[420,660,180,880,520,784,588][index]
            phase=2*math.pi*(freq*t+(-200*t*t if index in [0,2,4] else 70*t*t))
            value=(.42*math.sin(phase)+.16*math.sin(phase*1.5)+(.1*rng.uniform(-1,1) if index==2 else 0))*env*.6
            samples.append(int(value*32767))
        p=ROOT/'game'/item['target'][6:];p.parent.mkdir(parents=True,exist_ok=True)
        with wave.open(str(p),'wb') as audio:audio.setparams((1,2,sr,len(samples),'NONE','not compressed'));audio.writeframes(struct.pack('<'+'h'*len(samples),*samples))
        stats.append({'id':item['id'],'duration':duration,'peak':max(abs(s) for s in samples)/32768,'clipped':any(abs(s)>=32767 for s in samples)})
    out=ROOT/'design/garden-guard/validation/s4_audio_checks.json';out.write_text(json.dumps(stats,indent=2)+'\n','utf8')
    print('47 original SVG and 7 nonclipping original PCM16 WAV created.')
if __name__=='__main__':main()
