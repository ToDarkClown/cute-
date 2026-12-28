"""Read-only M10 dedicated regional-boss alpha measurements, no Godot or image edit."""
import struct
from pathlib import Path
from m10_measure_enemy_bodies import rgba_crop,measure
ROOT=Path(__file__).resolve().parents[1]/"game/assets/garden_guard_s7_5b"
WIDTH={"g050":106,"g100":116,"g150":116,"g200":113,"g300":132}
for level,width in WIDTH.items():
    for clip in ("idle","cast"):
        file=ROOT/level/(clip+".png")
        if not file.is_file():
            assert level=="g300" and clip=="cast"
            continue
        iw,ih,*_=struct.unpack(">IIBBBBB",file.read_bytes()[16:29])
        a=rgba_crop(file,0,0,iw,ih)
        size=measure(a,width/iw)
        size[1]=round(size[1]*(width*.75/ih)/(width/iw),1)
        print(level,clip,iw,ih,size)
print("G250 uses authored oval/polygon bounds; no image approximation from texture.")
print("Other boss ActorView 1.02 / ordinary .68 = 1.5.")

