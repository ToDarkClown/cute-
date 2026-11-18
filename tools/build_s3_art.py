"""Original S3 vector assets and synthesized audio; sealed audits are created separately."""
import hashlib
import json
import math
import random
import struct
import wave
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];GAME=ROOT/'game'

def svg(w,h,body):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}"><g stroke="#8d6655" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">{body}</g></svg>\n'

def artwork():
    art={
      's3_splash_icon':'<circle cx="16" cy="17" r="6" fill="#edc6a6"/><g fill="#c4d3a2"><circle cx="6" cy="10" r="3"/><circle cx="25" cy="8" r="3"/><circle cx="26" cy="25" r="3"/><circle cx="7" cy="26" r="2"/></g><path d="M15 3v4M3 18h4m17-2h5" fill="none"/>',
      's3_haste_icon':'<path d="M9 12q0-10 7-10t7 10l3 9H6Z" fill="#ebcb87"/><path d="M6 22h20M13 27q3 4 6 0M2 9l2 4m24-4-2 4" fill="none"/>',
      's3_facility_socket':'<ellipse cx="48" cy="36" rx="41" ry="20" fill="#e5cea9" stroke-dasharray="5 5"/><path d="M48 25v21M37 36h22" fill="none" stroke="#b89b77"/>',
      's3_root_ready':'<ellipse cx="48" cy="43" rx="37" ry="13" fill="#a6b77f"/><ellipse cx="48" cy="40" rx="30" ry="10" fill="#edd6ad"/><path d="M22 43Q6 16 27 19L39 40Q28 5 47 9L51 38Q62 6 74 20L62 42Q91 23 83 42" fill="#a8c18e"/><path d="M26 24l10 15M45 15l3 21M70 25l-9 15" fill="none" stroke="#d1dda6"/>',
      's3_root_used':'<ellipse cx="48" cy="45" rx="34" ry="8" fill="#b5bb8e"/><path d="M42 43Q12 15 8 34L31 47Q8 56 29 57L49 48Q71 63 81 49L62 44Q99 22 78 22L54 41Q61 8 45 11Z" fill="#bdcca0"/><path d="M15 34l25 10m9-25 1 24m24-13-18 14" fill="none" stroke="#93aa7c"/>',
      's3_pod_ready':'<ellipse cx="48" cy="48" rx="36" ry="9" fill="#b8be8c" stroke="none"/><path d="M13 40Q18 8 49 13Q83 8 84 34Q66 63 24 51Z" fill="#a6c28c"/><path d="M19 42Q46 18 77 24" fill="none" stroke="#dbe2b0" stroke-width="4"/><path d="M78 23q5-17 12-11" fill="none"/>',
      's3_pod_used':'<path d="M8 35Q30 10 51 26L83 49Q46 67 8 35Z" fill="#b4c79a"/><path d="M13 32Q49 41 83 49Q54 27 13 32Z" fill="#e2d9a9"/><path d="M18 39Q42 34 72 48" fill="none" stroke="#8ea67a"/><path d="M48 23Q68 4 87 23Q75 41 48 23Z" fill="#a1bb88"/><path d="M58 23l22 2" fill="none" stroke="#d6dfac"/>',
    }
    centers=[('<path d="M17 33Q20 9 33 12Q49 10 50 33Z" fill="#e6b29d"/><path d="M27 33h12v15H27Z" fill="#fff0d3"/><circle cx="28" cy="24" r="3" fill="#fff0d3"/><circle cx="40" cy="23" r="3" fill="#fff0d3"/>'),
      '<path d="M23 23q0-9 9-9t9 9l4 15H19Z" fill="#e9c77f"/><path d="M19 39h26m-15 4q3 7 6 0" fill="none"/>',
      '<path d="M42 15q-23 16-2 32q-28 1-26-19q2-17 28-13" fill="#fff0c7"/><path d="M44 26l2-5 2 5 5 1-4 3 1 5-4-3-4 3 1-5-4-3Z" fill="#eac77f"/>']
    for i,body in enumerate(centers,1):
        art[f's3_badge_c0{i}']='<path d="M19 44l-3 17 15-9 16 9-3-17" fill="#b4c393"/><circle cx="32" cy="30" r="27" fill="#edcf94"/><circle cx="32" cy="30" r="22" fill="#f7e7c8" stroke="#c9a775"/>'+body
    art['s3_desktop_island']='<path d="M8 126Q21 65 108 58Q131 14 222 26Q302 13 366 52Q460 56 474 121L467 183Q423 233 338 222Q247 244 166 221Q49 233 13 187Z" fill="#b7be8d"/><path d="M10 120Q29 62 110 59Q137 22 225 34Q301 21 364 58Q451 61 471 122Q454 182 376 187Q286 216 208 194Q92 216 29 176Z" fill="#e6d0a8"/><path d="M22 126Q95 91 166 114Q213 139 288 115Q360 91 456 126" fill="none" stroke="#d5bd97" stroke-width="5"/><g fill="#adbe8c" stroke="none"><ellipse cx="60" cy="90" rx="25" ry="10"/><ellipse cx="267" cy="94" rx="33" ry="12"/><ellipse cx="433" cy="175" rx="32" ry="14"/></g><path d="M48 99l-7-9m18 6 6-10m205 22-5-12m14 11 7-9m140 88-8-9m19 5 7-10" fill="none" stroke="#8ea47a"/>'
    return art

def audio():
    sr=22050;rng=random.Random(3110)
    for name,duration in [('spore_pop',.24),('bell_chime',.6),('root_rustle',.32),('pod_snap',.19)]:
        samples=[]
        for i in range(int(sr*duration)):
            t=i/sr;env=math.sin(min(1,t/.012)*math.pi/2)*math.exp(-t/(duration/3))
            if name=='bell_chime': signal=.5*math.sin(2*math.pi*659.25*t)+.22*math.sin(2*math.pi*988.88*t)+.1*math.sin(2*math.pi*1318.5*t)
            elif name=='root_rustle':signal=.18*rng.uniform(-1,1)+.1*math.sin(2*math.pi*180*t)
            elif name=='spore_pop':signal=.5*math.sin(2*math.pi*(420*t-550*t*t))+.05*rng.uniform(-1,1)
            else:signal=.35*math.sin(2*math.pi*290*t)+.22*rng.uniform(-1,1)
            samples.append(int(max(-.8,min(.8,signal*env*.55))*32767))
        path=GAME/'assets/audio/s3'/f'{name}.wav';path.parent.mkdir(parents=True,exist_ok=True)
        with wave.open(str(path),'wb') as w:w.setparams((1,2,sr,len(samples),'NONE','not compressed'));w.writeframes(struct.pack('<'+'h'*len(samples),*samples))

def main():
    plan=json.loads((ROOT/'design/garden-guard/s3_plan.json').read_text('utf8'));art=artwork()
    for item in plan['images_added']:
        if item['method']!='native_svg': continue
        path=GAME/item['target'][6:];path.parent.mkdir(parents=True,exist_ok=True);path.write_text(svg(*item['canvas'],art[item['id']]),'utf8')
    audio()

if __name__=='__main__':main()
