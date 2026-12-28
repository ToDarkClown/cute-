"""Rebuild original M11 nonmusical one-shots. Only this directory is written.
No audio samples, external libraries, music sequences, or network input.
"""
import array
import hashlib
import json
import math
import random
import sys
import wave
import zlib
from pathlib import Path

HERE = Path(__file__).resolve().parent
SR = 24000
TAU = 2 * math.pi
# family, duration, fundamental/contact speed, noise mix, sweep, material overtone
DESIGN = {
    'launch': ('snap', .130, 445, .19, .49, 2.83),
    'charge': ('swell', .365, 250, .28, 2.11, 1.71),
    'flight': ('air', .168, 460, .65, .52, 1.77),
    'hit': ('tap', .138, 286, .37, .70, 2.81),
    'burst': ('burst', .310, 106, .68, .44, 2.34),
    'pierce': ('cut', .202, 750, .48, .60, 2.41),
    'interrupt': ('break', .203, 405, .33, .53, 2.39),
    'heal': ('water', .325, 582, .10, 1.09, 2.52),
    'shield': ('shell', .222, 380, .13, .81, 2.82),
    'control': ('air', .266, 302, .45, .57, 2.35),
    'fire': ('ember', .246, 227, .63, .61, 2.61),
    'rain': ('drip', .277, 783, .27, .81, 2.88),
    'buff': ('ring', .267, 622, .07, .98, 2.76),
    'super': ('bloom', .460, 196, .32, 1.12, 2.31),
    'unlock': ('bloom', .582, 438, .11, 1.08, 2.66),
    'launch_bigmouth': ('snap', .108, 193, .33, .66, 1.62),
    'launch_healer': ('water', .166, 648, .07, 1.06, 2.21),
    'launch_fog': ('air', .228, 367, .58, 1.22, 1.83),
    'launch_bell': ('ring', .198, 712, .06, .98, 2.71),
    'launch_deepseek': ('rubber', .153, 254, .15, .52, 1.72),
    'launch_claude': ('ember', .151, 580, .51, .66, 1.93),
    'launch_longneck': ('cut', .152, 907, .31, .66, 2.41),
    'launch_mushroom': ('rubber', .167, 182, .21, .46, 2.63),
    'hit_bigmouth': ('tap', .141, 157, .32, .58, 2.07),
    'hit_healer': ('water', .224, 608, .05, 1.11, 2.49),
    'hit_fog': ('drip', .200, 713, .33, .75, 1.88),
    'hit_bell': ('ring', .202, 557, .08, .97, 2.68),
    'hit_deepseek': ('rubber', .134, 267, .13, .42, 1.66),
    'hit_claude': ('ember', .196, 325, .55, .62, 1.91),
    'hit_longneck': ('cut', .131, 465, .47, .40, 2.39),
    'hit_mushroom': ('burst', .251, 128, .57, .47, 2.82),
}
def render(key, spec):
    family, duration, base, dirt, end, overtone = spec
    rng = random.Random(zlib.crc32(('m11:20261227:'+key).encode()))
    n = round(duration * SR)
    tau = TAU / SR
    samples, phase, slow, fast, click, p2 = [], 0., 0., 0., 0., 0.
    delayed = family in ('water','drip','break','bloom')
    atk = {'air':.025,'swell':.055,'bloom':.009,'water':.006,'ring':.0035}.get(family,.0028)
    # Compact edge events make brittle bark, crackling embers and falling water
    # physically different rather than resampling a single beep.
    grains = [(.012,.092),(.038,.083),(.074,.044),(.103,.032)]
    if family=='drip': grains=[(.001,.12),(.048,.09),(.129,.061),(.178,.042)]
    if family=='bloom': grains=[(.012,.045),(.063,.038),(.129,.031),(.201,.025)]
    for i in range(n):
        t=i/SR; x=i/(n-1); noise=rng.uniform(-1.,1.)
        slow += .045*(noise-slow); fast += .34*(noise-fast)
        band = 1.62*(fast-slow)
        f = base*(1.+(end-1.)*(1.-math.exp(-4*x))/(1.-math.exp(-4)))
        if family in ('rubber','water'):
            f *= 1.+(.22 if family=='water' else .5)*math.exp(-t/.016)
        phase += tau*f; p2 += tau*f*overtone
        a = math.sin(phase); b = math.sin(p2)
        if family=='burst':
            body = (.64*a+.16*b)*math.exp(-8*x)+band*.97*math.exp(-4.8*x)
        elif family=='swell':
            body = (.22*a+.15*b+band*.77)*math.sin(math.pi*x)**1.15*(.63+.37*x)
        elif family=='air':
            body=(band*.93+(.09*a+.11*b)*(1.-x))*math.sin(math.pi*x)**.65*(1.-.38*x)
        elif family=='break':
            gap = 1.0 if t<.043 else (.86*math.exp(-max(t-.072,0)/.07) if t>.070 else 0.)
            body=(.50*a+.25*b+band*.6)*math.exp(-3.0*x)*gap
        elif family in ('water','drip'):
            body=(.49*a+.27*b)*math.exp(-5*x)+.50*band*math.exp(-20*x)
        elif family=='bloom':
            body=(.42*a+.30*b*math.exp(-4*x)+.15*math.sin(p2*1.643+math.sin(phase)*.18))*math.exp(-2.9*x)+.28*band*math.exp(-14*x)
        elif family=='ring' or family=='shell':
            body=(.48*a+.30*b*math.exp(-4*x)+.17*math.sin(p2*1.417))*math.exp(-3.9*x)+.44*band*math.exp(-39*x)
        elif family=='cut':
            body=(.23*a+.11*b+band*.98)*max(.001,1.-x)**2.7+band*.20*math.exp(-28*x)
        elif family=='ember':
            body=(.34*a+.16*b)*math.exp(-6*x)+band*(.32+.68*(.5+.5*math.sin(t*134))**6)*math.exp(-3.2*x)
        else:
            body=(.64*a+.23*b)*math.exp(-(6.2 if family=='rubber' else 8.)*x)+band*.70*math.exp(-27*x)
        if delayed or family=='ember':
            for k,(when,strength) in enumerate(grains):
                life=t-when
                if .0<=life<.067:
                    env=(1.-math.exp(-life/.0018))*math.exp(-life/(.012 if family=='drip' else .008))
                    body+=env*strength*(2.8*math.sin(TAU*life*base*(1.31+.217*k)) if family in ('drip','water','bloom') else 4.4*band)
        body=(body*(1.-.24*dirt)+dirt*band*math.exp(-12*x))
        smooth=min(1.,t/atk)**1.1 * min(1.,(n-1-i)/(.016*SR))**2
        samples.append(body*smooth)
    # Real values at both boundaries are zero, retain ~5 dB transient reserve.
    peak=max(map(abs,samples))
    return array.array('h',[round(v/peak*19000) for v in samples])
def build():
    clips={}; bank=array.array('h')
    for key,spec in DESIGN.items():
        x=render(key,spec); clips[key]={'start':len(bank),'frames':len(x),'material':spec[0]}
        bank.extend(x)
    if sys.byteorder!='little':bank.byteswap()
    payload=bank.tobytes()
    with wave.open(str(HERE/'one_shots.wav'),'wb') as out:
        out.setnchannels(1);out.setsampwidth(2);out.setframerate(SR);out.writeframes(payload)
    schema={'version':1,'source':'Original procedural nonmusical one-shots. No samples or external source. See build_bank.py.','sample_rate':SR,'pcm_sha256':hashlib.sha256(payload).hexdigest(),'clips':clips}
    (HERE/'manifest.json').write_text(json.dumps(schema,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print(f'{len(clips)} original one-shots; {len(bank)} mono frames / {len(payload)} bytes')
if __name__=='__main__':build()
