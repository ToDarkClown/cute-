"""G252 / The jade steps. Original fixed-seed decorative relief, no game runtime.
Run with python -B tools/build_g252_vista.py (numpy + Pillow).
The transparent layer contains terrain only. All silhouettes remain separate
registered sprites. Anchors use top-left board pixels, never cell coordinates.
"""
from pathlib import Path
from io import BytesIO
import hashlib
import json
import math
from random import Random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter


ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "game/data"
TARGETS = [ROOT / p / "ancient/vistas/g252_terrain.png" for p in
           ("design/s7-4-battle-map-kit/assets", "game/assets/garden_guard_s7_4")]
PLACEMENT = DATA / "s7_vistas/g252.json"
W, H, S = 960, 540, 2
# Each described prop has its own hit/visibility rectangle; no new spritesheets.
ISLANDS = [
    # Root overhang and shrine.
    ("sprite_006", 3, 3, 221, 183),
    ("hero_jade_archive", 225, 17, 120, 108),
    ("sprite_003", 350, 42, 43, 33),
    ("hero_tiny_ground_cover", 236, 129, 29, 23),
    ("sprite_001", 116, 204, 60, 57),
    # A gap of moonlit grass before the far timber line.
    ("sprite_005", 712, 5, 244, 121),
    ("sprite_002", 641, 56, 69, 51),
    ("sprite_003", 813, 134, 39, 30),
    # The stepwell's broken coping, abandoned pots, and the forest fringe.
    ("sprite_019", 3, 480, 193, 56),
    ("sprite_016", 311, 442, 190, 60),
    ("hero_moss_stone", 596, 453, 65, 52),
    ("hero_tiny_ground_cover", 550, 426, 28, 22),
    ("sprite_002", 849, 461, 104, 76),
]

# HUD clearance adjusts the live prop pose without changing the terrain bake.
HUD_CLEAR_POSES = {
    "sprite_006": ("sprite_006", 3, 48, 181, 150),
    "sprite_005": ("sprite_005", 748, 27, 208, 103),
}

def placements():
    return dict(level="G252", terrain="s74_g252_vista_terrain", sprites=[
        dict(alias="s74_ancient_" + name, anchor_board_px=[x, y],
             pivot_px=[0, 0], draw_size_board_px=[w, h])
        for name, x, y, w, h in (HUD_CLEAR_POSES.get(row[0], row) for row in ISLANDS)])


def pts(seq):
    return [(round(x*S), round(y*S)) for x, y in seq]


def tint(c, delta):
    return tuple(max(0, min(255, int(q+delta))) for q in c[:3])


def smooth(p, repeat=2):
    for _ in range(repeat):
        p = [p[0]] + [(x*(1-t)+u*t, y*(1-t)+v*t)
                      for (x, y), (u, v) in zip(p, p[1:])
                      for t in (.25, .75)] + [p[-1]]
    return p


class Relief:
    def __init__(self):
        self.rng = Random(252)
        self.layer = Image.new("RGBA", (W*S, H*S))
        self.draw = ImageDraw.Draw(self.layer)
        self.fr = self.rng.uniform

    def fill(self, points, col):
        self.draw.polygon(pts(points), col)

    def line(self, points, col, width=1):
        self.draw.line(pts(points), col, max(1, round(width*S)), joint="curve")

    def soft(self, p, color, blur):
        # Constrain temporary buffers to the local bank, never clip to a square brush.
        x, y = zip(*pts(p))
        m = int(blur*S*3.7 + 2)
        left, top = min(x)-m, min(y)-m
        tmp = Image.new('L', (max(x)-left+m, max(y)-top+m))
        ImageDraw.Draw(tmp).polygon([(u-left, v-top) for u, v in zip(x, y)], color[3])
        cloud = Image.new("RGBA", tmp.size, color[:3])
        cloud.putalpha(tmp.filter(ImageFilter.GaussianBlur(blur*S)))
        self.layer.alpha_composite(cloud, (left, top))

    def patch(self, x, y, a, b, col, blur, slope=0):
        self.soft([(x+a*math.cos(i*.15708), y+b*math.sin(i*.15708) +
                    slope*a*math.cos(i*.15708)) for i in range(40)], col, blur)

    def leaf(self, x, y, a, b, c, w=1.8):
        n = max(.1, math.hypot(a, b))
        u, v = -b*w/n, a*w/n
        p, q = (x, y), (x+a, y+b)
        self.fill([p, (x+.35*a+u, y+.35*b+v), q,
                   (x+.45*a-u, y+.45*b-v)], c)
        self.line([p, (x+.6*a, y+.6*b)], tint(c, -18), .5)

    def grass(self, x, y, height, col=(109, 141, 94)):
        for i in range(5):
            t = (i-2)*.43+self.fr(-.17, .17)
            h = height*self.fr(.5, 1.2)
            self.leaf(x, y, math.sin(t)*h, -math.cos(t)*h, tint(col, self.fr(-23, 23)), .27*h)

    def ledge(self, front, height, color, crown, drape=False):
        # A continuous, chipped basalt stratum. Perspective follows the top lip,
        # not a pattern of disconnected decorative rocks.
        x, y = zip(*smooth(front))
        def lip(u):
            return float(np.interp(u, x, y)) + 1.5*math.sin(.112*u)+.5*math.sin(.51*u)
        nose = [(i, lip(i)) for i in range(int(x[0]), int(x[-1])+1)]
        cap = [*nose, (x[-1], -40), (x[0], -40)]
        self.soft([(u+6, v+height+6) for u,v in cap], (22, 44, 48, 140), 8)
        self.fill([(u, v+height) for u,v in cap], tint(color, -28))
        left = x[0]-1
        while left < x[-1]:
            right = min(left+self.fr(16, 50), x[-1])
            top = [(u, lip(u)-6) for u in np.linspace(left-2, right+2, 8)]
            drop = height*self.fr(.80, 1.04)
            offset = self.fr(-4, 3)
            base = [(u+offset, lip(u)+drop+self.fr(-1, 1)) for u in np.linspace(left+2, right-2, 8)]
            stone = tint(color, self.fr(-13, 12))
            self.fill(top+base[::-1], stone)
            self.fill([top[-4], top[-1], base[-1], base[-2]], tint(stone, -14))
            self.line([top[0], (left+2, lip(left)+drop*.68), base[0]], tint(stone, 12), 1.7)
            self.line(base, tint(stone, -12), 2)
            for j in range(3):
                a = self.fr(.11, .91)*drop
                b = self.fr(0, .55)
                self.line([(u, lip(u)+a) for u in np.linspace(left+(right-left)*b, right-3, 9)],
                          tint(stone, self.fr(-9,9)), self.fr(.5,1.8))
            left = right
        self.fill(cap, crown)
        self.line([(u,v+2.4) for u,v in nose], tint(crown, -26), 4.0)
        self.line(nose, tint(crown, 8), 3.6)
        for j in range(54):
            u=self.fr(x[0], x[-1]); v=lip(u)
            self.patch(u, v-7, self.fr(6,23), self.fr(3,9),
                       self.rng.choice([(166,181,119,72),(54,91,77,89)]),4)
        if not drape:
            return
        for j in range(114):
            u = self.fr(x[0], x[-1]-8)
            v = lip(u)
            length = self.fr(2,14)
            c = tint((118, 146, 91), self.fr(-21,23))
            self.line([(p, lip(p)-self.fr(.5,3)) for p in np.linspace(u,u+length,8)], c, self.fr(2,5))
            if self.rng.random()<.18:
                self.grass(u,v-1,self.fr(3,8))
        for u in (7,14,18,64,68,86,133,155,159,164,203,263,271,280,298,301,339,356,362,379):
            v=lip(u)
            length = self.fr(6, height+7)
            points = [(u+1.8*math.sin(h*.35),v+h) for h in np.arange(0,length,1.8)]
            self.line(points, (65,91,69), 1.4)
            for i, (a,b) in enumerate(points[::2]):
                self.leaf(a, b, (-1)**i*self.fr(2,5), self.fr(2,5),
                          tint((124,151,91),self.fr(-17,17)),2)

    def ruin(self):
        # Heavy incomplete arc of masonry going out of frame, not a pad or target.
        self.patch(501,558,235,136,(33,64,58,143),16, .065)
        self.patch(496,554,192,114,(59,66,63,154),6, .07)
        def arch(radius, a):
            return (488+radius*math.sin(a), 616-.79*radius*math.cos(a)+16*math.sin(a))
        def voussoir(a, b, r, depth, h, value):
            arc=[arch(r,k) for k in np.linspace(a,b,8)]
            inner=[arch(r-depth,k) for k in np.linspace(a+.012,b-.012,8)]
            p=arc+inner[::-1]
            self.soft([(u+3,v+h+1) for u,v in p],(23,46,52,186),3)
            self.fill([(u,v+h) for u,v in p], tint(value,-46))
            self.fill(inner+[(u,v+h-1) for u,v in inner[::-1]],tint(value,-30))
            self.line([(u,v+2) for u,v in inner],tint(value,-13),2)
            self.fill(p, value)
            self.line(arc[:-1], tint(value,23),1.6)
            self.line([arc[0],inner[0]],tint(value,11),1.3)
            self.line(inner,tint(value,-8),1.7)
            if self.rng.random()<.45:
                x,y=arc[4]
                self.line([(x,y),(x+3,y+5),(x,y+7),(x+1,y+12)],tint(value,-22),1.15)
        self.patch(488,555,121,57,(48,71,71,215),5)
        for j, (radius, depth, step, height) in enumerate(((228,19,.21,5),(206,29,.31,11),
                                                            (170,23,.24,9),(139,18,.23,7))):
            start=-1.25+.037*j
            for i in range(12):
                k=start+i*step
                if k>1.12 or (i,j) in {(3,0),(2,1),(9,0),(8,2)}:
                    continue
                voussoir(k,k+step-.012,radius+self.fr(-4,3),depth+self.fr(-2,2),
                          height, tint((110,130,136),self.fr(-14,15)+j*3))
        for x,y,a,b in [(339,479,56,14),(400,455,21,8),(510,444,22,5),
                        (635,489,37,12),(582,524,20,8),(380,515,32,12)]:
            self.patch(x,y,a,b,(87,113,81,204),4)
            for j in range(23):
                u,v=self.fr(x-a,x+a),self.fr(y-b,y+b)
                self.leaf(u,v,self.fr(-6,6),self.fr(-6,0),
                          tint((120,145,98),self.fr(-22,20)),self.fr(1.0,3))

    def paint(self):
        self.patch(292,70,244,134,(37,71,62,70),24,-.24)
        self.patch(128,132,216,103,(42,69,56,124),11,-.23)
        self.patch(638,42,116,91,(196,221,183,52),32,-.23)
        self.patch(355,116,94,49,(194,216,180,51),16,-.20)
        self.patch(808,63,212,93,(36,70,63,123),19,.13)
        self.patch(40,541,205,106,(44,69,62,109),24,-.02)
        self.patch(947,538,137,73,(36,68,60,116),14,-.22)
        self.ledge([(-15,202),(51,203),(95,207),(131,202),(167,181),(232,193),
                    (270,160),(323,156),(359,139),(400,94),(446,64),(462,-23)],
                    15,(77,98,95),(99,127,93))
        self.ledge([(-15,162),(41,161),(73,182),(130,171),(162,159),(187,161),
                    (234,153),(268,131),(326,130),(362,96),(391,74),(423,32),(432,-18)],
                    32,(81,101,104),(113,143,106),True)
        self.patch(160,19,142,95,(68,94,75,97),22)
        self.patch(290,78,81,41,(199,221,161,71),14,-.13)
        self.ruin()
        for x,y,sx,sy,n in ((104,210,92,30,61),(303,149,44,23,36),
                             (720,125,100,40,43),(123,465,126,47,55),
                             (324,474,82,39,46),(591,481,119,52,72),(861,493,94,42,61)):
            for _ in range(n):
                u,v=x+self.fr(-sx,sx),y+self.fr(-sy,sy)
                if self.rng.random()<.2:
                    self.grass(u,v,self.fr(3,9))
                else:
                    col = self.rng.choice([(92,120,86),(139,159,108),(176,153,98),(94,120,113)])
                    self.leaf(u, v,self.fr(-6,6),self.fr(-4,4),
                              tint(col,self.fr(-16,16)),self.fr(.8,2))
        for _, x, y, w, h in ISLANDS:
            self.patch(x+w*.53,y+h*.82,w*.43,h*.18,(24,47,46,106),max(w*.043,3))
        return self.layer.resize((W,H),Image.Resampling.LANCZOS)

def clearance():
    recipe = json.loads((DATA / "campaign_s7/s7_3/region-06/g252.json").read_text("utf-8-sig"))["recipe"]
    def board(cell):
        return (60+56*cell[0], 88+56*cell[1])
    y,x = np.ogrid[:H,:W]
    gap = np.full((H,W), np.inf)
    def protect(x0,y0,x1,y1,r):
        d = np.hypot(x-np.clip(x,x0,x1),y-np.clip(y,y0,y1))-r
        np.minimum(d,gap,out=gap)
    for key,radius in (("pad_cells",31),("facility_cells",36)):
        for cell in recipe[key]:
            p = board(cell)
            protect(*p,*p,radius)
    assert not recipe["wetland_cells"]
    for variant in recipe["variants"]:
        for path in variant["paths"]:
            route = [board(c) for c in path]
            protect(*route[0], *route[0], 52)
            protect(*route[-1], *route[-1], 66)
            route.insert(0,(0,route[0][1]))
            for (u,v),(a,b) in zip(route,route[1:]):
                assert u==a or v==b
                protect(min(u,a),min(v,b),max(u,a),max(v,b),33)
    protect(800,205,960,375,6)
    return gap


def render(gap):
    src = np.asarray(Relief().paint(),dtype=float)
    y,x = np.ogrid[:H,:W]
    rng = np.random.default_rng(252)
    detail = rng.normal(0,8,(H,W))
    for size, amp in ((5,4.7),(21,5.3),(50,3.8)):
        noise = rng.normal(0,amp,(H//size, W//size)).astype(np.float32)
        detail += np.asarray(Image.fromarray(noise).resize((W,H),Image.Resampling.BICUBIC))
    src[:,:,:3] += detail[:,:,None]
    src[:,:,3] *= np.clip((gap-1)/17,0,1)
    src[src[:,:,3]<3] = 0
    return Image.fromarray(np.uint8(src.clip(0,255)))


def verify(img, gap):
    registry = (DATA / "art_library.json").read_text("utf-8-sig")
    props = np.zeros((H,W),dtype=bool)
    for part in placements()["sprites"]:
        x,y = part["anchor_board_px"]
        w,h = part["draw_size_board_px"]
        assert 3<=x<x+w<=957 and 3<=y<y+h<=537
        assert '"' + part["alias"] + '"' in registry
        assert not props[y:y+h,x:x+w].any()
        assert gap[y:y+h+1,x:x+w+1].min() >= 0
        props[y:y+h,x:x+w]=True
    assert img.size == (W,H) and img.mode == "RGBA"
    mask = np.asarray(img)[:,:,3]>0
    assert not mask[gap<=0].any()
    print("G252:", len(ISLANDS), "props; protected pixels clear; nonzero terrain:",
          round(100 * mask.mean(), 2), "%; extra prop margin:", round(gap[props].min(),1))


def main():
    gap = clearance()
    img = render(gap)
    verify(img, gap)
    buf=BytesIO()
    img.save(buf,"PNG")
    payload = (json.dumps(placements(),indent=2,ensure_ascii=False)+"\n").encode()
    for path, content in [(PLACEMENT,payload)] + [(p,buf.getvalue()) for p in TARGETS]:
        path.parent.mkdir(parents=True,exist_ok=True)
        path.write_bytes(content)
        print(path.relative_to(ROOT),hashlib.sha256(path.read_bytes()).hexdigest())


if __name__=="__main__":
    main()
