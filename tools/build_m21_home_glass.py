"""M21-only, reproducible original architectural underpainting. Retain frozen M18 tube PNGs.
No generative redesign, new model, stretched entrance, alternate hitbox or altered map.
Run with the imaging Python (Pillow/numpy); existing art is composited at pixel identity.
"""
from pathlib import Path
from hashlib import sha256
import json, argparse
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
ROOT=Path(__file__).resolve().parents[1]
SRC=ROOT/'game/assets/garden_guard_m18_shop/scenes/m18_home_neon'
DST=ROOT/'game/assets/garden_guard_m21/home_neon'
D=ROOT/'design/garden-guard/m21/evidence/home-production'
EXPECTED={'default':'0d379cd2c9407bc44eb8fd090b925a971227a08781a39d66de5c22753756305e','damaged':'e8b534682d9b16ea50840e198ba5ee82f915a92bf3653960f1a6a7be768f5afd','thumb':'eeb06009cf6501530e3bcd8c0eeb899e3cf9ccbf72a6a46901628003994189af'}
def art(src, variant):
    # Tubes are left at their exact original pixels. Each plane follows the factory artist's
    # original perspective. Paint order (front, eaves, roof, broken attic) preserves volume.
    w,h=src.size
    # The source thumb is its own approved crop, not a resized monochrome icon.
    thumb=variant=='thumb'; hit=variant=='damaged'
    f=.428 if thumb else 1.; dx=6.7 if thumb else 0.; dy=-9.7 if thumb else 0.
    def xy(p):return [(round(x*f+dx),round(y*f+dy)) for x,y in p]
    yy,xx=np.mgrid[:h,:w]; x=(xx-dx)/f;y=(yy-dy)/f
    buff=Image.new('RGBA',src.size)
    def plane(poly,colors,axis,rough=.65,reflect=False):
        mask=Image.new('L',src.size);ImageDraw.Draw(mask).polygon(xy(poly),fill=255)
        t=np.clip(axis,0,1); rgb=[]
        for k in range(3):
            c=colors[0][k]+(colors[1][k]-colors[0][k])*t
            # Quiet bevel plus long, thin diagonal pane highlights. No solid-color block.
            gloss=np.zeros_like(t)
            if reflect:
                u=x+y*.61
                gloss=11*np.exp(-((u-520)/32)**2)+4*np.exp(-((u-553)/3)**2)+8*np.exp(-((u-688)/10)**2)
            grain=rough*(np.sin(x*.77+y*.23)+np.sin(y*.91-x*.46))
            rgb.append(np.rint(np.clip(c+gloss+grain,0,255)).astype('uint8'))
        a=np.asarray(mask)
        buff.alpha_composite(Image.fromarray(np.stack([*rgb,a],axis=-1)))
    # Opaque midnight teal rear shell: neither the snow road nor its busy edges bleed through
    # the glass. The glass itself has tonal transparency towards the *interior*, not the lane.
    front=[(132,337),(553,302),(576,526),(120,549)]
    plane(front,[(29,66,64),(12,36,44)],(y-300)/258,reflect=True)
    plane([(133,341),(554,304),(557,329),(131,366)],[(10,28,37),(28,58,57)],(y-305)/75)
    plane([(120,522),(573,499),(576,525),(120,549)],[(26,56,53),(15,31,40)],(x-115)/465)
    if not hit:
        roofs=[[(118,345),(317,143),(594,303)]]
    else:
        roofs=[[(118,345),(289,196),(332,246),(314,281),(376,259),(350,325)],
               [(376,319),(416,275),(402,235),(465,267),(505,249),(596,375)]]
    for roof in roofs:plane(roof,[(40,90,84),(14,43,51)] if not hit else [(83,60,74),(40,38,50)],(y-150)/228,reflect=True)
    # A broken roof still has a chimney wall behind the sign; keep its distinct tilt.
    # Return face and interior gable behind the chimney survive a broken front
    # truss. They close the actual daylight opening without stretching the door.
    back=[(514,184),(544,187),(560,205),(548,257),(507,265)] if not hit else [(403,235),(452,193),(523,180),(548,190),(507,249),(465,267)]
    plane(back,[(44,76,72),(17,45,51)] if not hit else [(63,52,63),(30,37,45)],(y-181)/88,reflect=True)
    flue=[(462,241),(472,171),(526,182),(510,266)] if not hit else [(503,248),(546,185),(590,211),(537,288)]
    plane(flue,[(45,75,70),(21,48,54)] if not hit else [(71,62,62),(46,42,49)],(y-175)/115,reflect=True)
    # Dark arched vestibule behind the amber light frame and inset emerald glass behind
    # the actual four-pane window. Keep the damaged sash's slant; don't fabricate a door.
    entry=[(133,546),(135,406),(138,389),(146,375),(158,369),(170,370),(184,379),(191,395),(193,409),(194,542)]
    plane(entry,[(8,23,31),(30,53,53)],(y-380)/165)
    plane([(141,531),(185,526),(190,537),(139,541)],[(74,86,73),(38,59,57)],(x-132)/60)
    glass=[(364,361),(471,351),(481,461),(374,470)] if not hit else [(382,346),(485,368),(459,475),(358,452)]
    plane(glass,[(43,105,94),(20,60,64)],(y-345)/128,reflect=True)
    # Sill seams and restrained reflections run behind—not over—the original light tube art.
    pen=ImageDraw.Draw(buff)
    def line(p,col,wide):pen.line(xy(p),fill=col,width=max(1,round(wide*f)),joint='curve')
    line([(209,517),(546,500)],(55,78,71,255),2)
    line([(216,511),(539,493)],(34,61,59,255),2)
    if hit:
        line([(420,394),(431,410),(421,425),(430,438)],(10,36,43,255),3)
        line([(430,408),(440,404)],(74,111,98,255),2)
    # Preserve original alpha, padding, scale and all artist's opaque pixels.
    return Image.alpha_composite(buff,src)
def main():
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument('--write',action='store_true');args=ap.parse_args()
    rows=[]
    for name in ['default','damaged','thumb']:
        p=SRC/(name+'.png');old=p.read_bytes();digest=sha256(old).hexdigest()
        if digest!=EXPECTED[name]:raise RuntimeError('M18 original source identity changed: '+name)
        src=Image.open(p).convert('RGBA');made=art(src,name);dst=DST/p.name
        a=np.asarray(src);b=np.asarray(made)
        same=np.equal(a[a[:,:,3]==255],b[a[:,:,3]==255]).all()
        if not same or made.getbbox()!=src.getbbox():raise AssertionError((name,same,made.getbbox(),src.getbbox()))
        if args.write:
            DST.mkdir(parents=True,exist_ok=True);made.save(dst,compress_level=9)
        elif not dst.exists() or not np.array_equal(b,np.array(Image.open(dst).convert('RGBA'))):
            raise ValueError('production copy differs '+name)
        rows.append(dict(variant=name,source=p.relative_to(ROOT).as_posix(),source_sha256=digest,path=dst.relative_to(ROOT).as_posix(),sha256=sha256(dst.read_bytes()).hexdigest(),alpha_bounds=src.getbbox(),size=src.size,all_original_opaque_pixels_identical=bool(same)))
    if args.write:
        D.mkdir(parents=True,exist_ok=True);(D/'authored-panes.json').write_text(json.dumps(rows,indent=2)+'\n','utf8')
    print(json.dumps(rows,indent=2))
if __name__=='__main__':main()
