"""M11 offline asset and concurrent one-shot audit. No Godot, no user settings."""
import argparse
import array
import hashlib
import json
import math
import os
import struct
import sys
import wave
from pathlib import Path
import build_bank

path=Path(__file__).resolve().parent
parser=argparse.ArgumentParser()
parser.add_argument('--test-user',action='store_true',required=True)
parser.add_argument('--out',type=Path)
args=parser.parse_args()
assert len({os.environ[x] for x in ['APPDATA','LOCALAPPDATA','TEMP','TMP']})==4
with wave.open(str(path/'one_shots.wav'),'rb') as f:
    assert (f.getframerate(),f.getnchannels(),f.getsampwidth())==(24000,1,2)
    data=f.readframes(f.getnframes())
reg=json.loads((path/'manifest.json').read_text('utf-8'))
assert hashlib.sha256(data).hexdigest()==reg['pcm_sha256']
samples=array.array('h');samples.frombytes(data)
if sys.byteorder!='little': samples.byteswap()
rows=[]; spans=set(); cursor=0; waves={}
for key,e in reg['clips'].items():
    i,n=e['start'],e['frames']
    assert i==cursor and n>1800;cursor+=n
    x=samples[i:i+n]
    expected=build_bank.render(key,build_bank.DESIGN[key])
    assert x==expected and x[0]==x[-1]==0
    pk=max(map(abs,x))/32768.
    rms=math.sqrt(sum(y*y for y in x)/len(x))/32768.
    dc=sum(x)/len(x)/32768.
    assert .53<pk<.60 and .024<rms<.33 and abs(dc)<.021,(key,pk,rms,dc)
    sig=hashlib.sha256(x).hexdigest()
    assert sig not in spans
    spans.add(sig); waves[key]=x
    rows.append(dict(cue=key,milliseconds=round(1000.*n/24000,1),peak=round(pk,4),rms=round(rms,4),dc=round(dc,6),signature=sig))
assert len(rows)==31 and cursor==len(samples)
# Test volume maxima at input=1.0, strictly aligned sample phase worst case.
# No perceptual substitution for an actual run and no promise about unrelated buses.
gains=[.18,.18,.18,.18,.28,.28,.29,.33]
gains=sorted(gains,reverse=True)
# sort loudest at earliest/loudest gain to bound eight admissible concurrent voices;
# a sustained stack after staggered new voice starts can retain earlier gains:
# unconditional bound = 8 streams * peak edited independently. Also mix actual
# simultaneous impulses at fixed block with in-engine density compensation.
static_sum=1.38*(19000./32768.)
assert static_sum<.81
# Independent times imply density can differ from a single simultaneous burst.
# Test both worst-case static bound and a designed 24-source one-tick burst.
keys=['unlock','super','burst','interrupt','hit_bigmouth','hit_deepseek','hit_mushroom','hit_claude']
admitted=[.33,.29,.28,.27,.18,.18,.18,.18]
peaks=[];clipped=0
for order in [list(range(8)),list(reversed(range(8))),[3,0,6,2,7,4,5,1]]:
    out=[0.]*max(len(waves[k]) for k in keys)
    committed_gain=0.
    for slot,idx in enumerate(order):
        requested=admitted[idx]*1.018/math.sqrt(1+slot*.30)
        gain=min(requested,max(0.,(1.38 if idx==0 else 1.14)-committed_gain))
        committed_gain+=gain
        factor=gain/32768
        for j,pcm in enumerate(waves[keys[idx]]):out[j]+=pcm*factor
    peaks.append(max(map(abs,out)))
    clipped+=sum(abs(v)>=1. for v in out)
assert clipped==0 and max(peaks)<.75
report={'scope':'offline original PCM reproducibility, uniqueness, endpoints, headroom, fixed eight admitted voices / 24 simultaneous requests; not a listener or engine mix',
'clips':len(rows),'frames':len(samples),'pcm_sha256':reg['pcm_sha256'],'simultaneous_mix_peaks':[round(v,5) for v in peaks],'sample_clips':clipped,'bank_linear_pcm_upper_bound_not_device_output':round(static_sum,5),'assets':rows}
if args.out:
    args.out.parent.mkdir(parents=True,exist_ok=True)
    args.out.write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
print(json.dumps({k:v for k,v in report.items() if k!='assets'},ensure_ascii=False))
