"""Two short original non-musical Foley accents. No BGM, voice or borrowed audio."""
from pathlib import Path
import math, struct, random, wave
def build():
    target=Path(__file__).resolve().parents[1]/"game/tests/m12_corgi"
    for name,seed in [('bite',788),('paw',239)]:
        rng=random.Random(seed)
        count=2400 if name=='bite' else 2880
        samples=[]; prev=0.0; lo=0.0; low2=0.0; sr=24000
        for i in range(count):
            t=i/sr; white=rng.uniform(-1,1)
            lo=lo*.75+white*.25; low2=low2*.968+white*.032
            if name=='bite':
                # Soft double jaw-click, followed by a short leaf brushed past the muzzle.
                body=.54*(white-prev)*math.exp(-((t-.018)/.0028)**2)+.38*lo*math.exp(-((t-.034)/.0057)**2)
                body+=.30*(white-lo)*math.exp(-((t-.046)/.014)**2)
            else:
                # Cloth-padded foot landing: felt thud, then a much softer scrape.
                body=3.7*low2*math.exp(-((t-.028)/.016)**2)+.48*(lo-low2)*math.exp(-((t-.055)/.018)**2)
                body+=.09*white*math.exp(-((t-.086)/.012)**2)
            prev=white;samples.append(body*min(1,t/.003)*min(1,(count-i)/72))
        gain=.58/max(abs(s) for s in samples)
        with wave.open(str(target/f"{name}.wav"),"wb") as w:
            w.setparams((1,2,sr,0,'NONE','not compressed'))
            w.writeframes(b''.join(struct.pack('<h',round(32767*x*gain)) for x in samples))
if __name__=='__main__':build()
