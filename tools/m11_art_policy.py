"""Original isolated M11 attack atlas and procedural non-musical audio bank."""
from pathlib import Path
import json,hashlib,wave
from xml.etree import ElementTree as ET
from check_assets import exact_file,IMAGE_SUFFIXES
ART="tests/m11_fx/attack_atlas.svg"
WAV="tests/m11_fx_audio/one_shots.wav"
MAN="tests/m11_fx_audio/manifest.json"
AUTHOR="tests/m11_fx_audio/build_bank.py"
HASH={
ART:"013ea04927c38eeceaf35fdf4675f6aec788cf487772c52ccd92ecadb0d1e395",
WAV:"0a7326bded3ab1fafd0d9ecc4eca6853b56992d6232d5f7da00fcb4011c27c0b",
MAN:"863512159f648acf43ebf7ff6a024f4ed390222d43b2a8af47b57a071666f14f",
AUTHOR:"2cc5e25fe82692f71708d9bbc5bb8eb61b047a791213476a654f0abb6ebd4515"}
ACTORS=["bigmouth","healer","fog","bell","deepseek","claude","longneck","mushroom"]
def registration(root):
    game=Path(root)/"game"
    if not any((game/p).exists() for p in ("tests/m11_fx","tests/m11_fx_audio","tests/m11_attack_layer.gd")):return {},[],0
    try:
        for rel,digest in HASH.items():
            if hashlib.sha256(exact_file(game,rel).read_bytes()).hexdigest()!=digest:raise ValueError("M11 independent resource hash drift: "+rel)
        svg=ET.fromstring(exact_file(game,ART).read_bytes())
        if (svg.get("width"),svg.get("height"),svg.get("viewBox"))!=("640","1024","0 0 320 512"):raise ValueError("M11 atlas dimensions")
        groups=[x for x in svg if x.tag.rsplit("}",1)[-1]=="g"]
        if len(groups)!=40:raise ValueError("M11 40 visual states required")
        for i,g in enumerate(groups):
            if g.get("id")!=f"{ACTORS[i//5]}_{i%5}" or g.get("transform")!=f"translate({32+64*(i%5)} {32+64*(i//5)})" or len(list(g.iter()))<5:raise ValueError("M11 missing or reordered independent state")
        for node in svg.iter():
            if node.tag.rsplit("}",1)[-1] in ("image","script","foreignObject"):raise ValueError("M11 external image/script")
            for k,v in node.attrib.items():
                if k.rsplit("}",1)[-1]=="href" and not v.startswith("#"):raise ValueError("M11 external reference")
        images={f.relative_to(game).as_posix() for d in ("tests/m11_fx","tests/m11_fx_audio") for f in (game/d).rglob("*") if f.is_file() and f.suffix.lower() in IMAGE_SUFFIXES}
        if images!={ART}:raise ValueError("M11 unexpected image")
        reg=json.loads(exact_file(game,MAN).read_bytes())
        with wave.open(str(exact_file(game,WAV)),"rb") as w:
            if (w.getnchannels(),w.getsampwidth(),w.getframerate())!=(1,2,24000):raise ValueError("M11 PCM layout")
            frames=w.getnframes();raw=w.readframes(frames)
        if len(reg["clips"])!=31 or hashlib.sha256(raw).hexdigest()!=reg["pcm_sha256"]:raise ValueError("M11 original audio clips/PCM mismatch")
        for name,v in reg["clips"].items():
            if int(v["start"])<0 or int(v["frames"])<1 or int(v["start"])+int(v["frames"])>frames:raise ValueError("M11 audio span "+name)
        return {ART:HASH[ART]},[],31
    except (OSError,ValueError,ET.ParseError,KeyError,wave.Error) as exc:return {},[str(exc)],0
