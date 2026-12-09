"""Original foliage-road torch. Production PNGs are straight alpha, without ground/light bake."""
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import math,io,json,os,subprocess
from PIL import Image,ImageDraw,ImageFilter,ImageFont
ROOT=Path(__file__).resolve().parent
P=ROOT/'pack';O=P/'assets/torch';N=16;W,H=128,192
(O/'frames').mkdir(parents=True,exist_ok=True)
defs="""<defs>
<linearGradient id="wood" x1="0" x2="100%" y1="0" y2="10%"><stop stop-color="#47382f"/><stop offset=".29" stop-color="#775446"/><stop offset=".55" stop-color="#b68962"/><stop offset=".79" stop-color="#876447"/><stop offset="1" stop-color="#4e3d34"/></linearGradient>
<linearGradient id="metal" x1="0" y1="0" x2="91%" y2="100%"><stop stop-color="#d9ad77"/><stop offset=".24" stop-color="#ab8257"/><stop offset=".57" stop-color="#7b6554"/><stop offset="1" stop-color="#413d3b"/></linearGradient>
<linearGradient id="band" x1="0" x2="100%" y1="0" y2="0"><stop stop-color="#4d4a49"/><stop offset=".52" stop-color="#aa9375"/><stop offset=".75" stop-color="#c3a47a"/><stop offset="1" stop-color="#524740"/></linearGradient>
<linearGradient id="slate" x1="0" y1="0" x2="80%" y2="100%"><stop stop-color="#8d9987"/><stop offset=".60" stop-color="#596f69"/><stop offset="1" stop-color="#3d4e4b"/></linearGradient>
<linearGradient id="rim" x1="0" y1="0" x2="15%" y2="100%"><stop stop-color="#dec28b"/><stop offset=".35" stop-color="#a67d58"/><stop offset="1" stop-color="#594b44"/></linearGradient>
<linearGradient id="outer" x1="0" y1="0" x2="13%" y2="100%"><stop stop-color="#ffd17f" stop-opacity=".66"/><stop offset=".38" stop-color="#ff9b40"/><stop offset=".76" stop-color="#e76330"/><stop offset="1" stop-color="#91332d"/></linearGradient>
<linearGradient id="middle" x1="0" y1="0" x2="35%" y2="100%"><stop stop-color="#ffe2a2"/><stop offset=".46" stop-color="#ffc263"/><stop offset="1" stop-color="#eb8136"/></linearGradient>
<linearGradient id="core" x1="0" y1="0" x2="0" y2="100%"><stop stop-color="#fff5cc" stop-opacity=".7"/><stop offset=".48" stop-color="#fff0ba"/><stop offset="1" stop-color="#ffd780"/></linearGradient>
<radialGradient id="coals"><stop stop-color="#ffd895"/><stop offset=".43" stop-color="#ef8b47"/><stop offset="1" stop-color="#7b4d38"/></radialGradient>
<radialGradient id="fire_air"><stop stop-color="#ffac55" stop-opacity=".26"/><stop offset=".51" stop-color="#fd9759" stop-opacity=".11"/><stop offset="1" stop-color="#fe874a" stop-opacity="0"/></radialGradient>
</defs>"""
behind="""<g stroke-linejoin="round">
<path d="M43 172Q42 165 49 161L56 160 58 155 70 154 77 159Q88 160 89 168L86 174 75 178 53 178Z" fill="#485851" stroke="#43524a" stroke-width="1.8"/>
<path d="M44 170Q45 165 49 164L61 165Q60 173 54 175L49 174Z" fill="url(#slate)"/>
<path d="M65 162L76 161 84 164Q87 169 85 173L79 176 66 176Z" fill="url(#slate)"/>
<path d="M48 166L53 165 57 166M76 163L81 164 84 166M74 174L83 170" fill="none" stroke="#b2ba99" stroke-width="1.1" opacity=".61"/>
<path d="M47 164Q50 160 54 163Q59 160 60 164Q57 168 50 167Z" fill="#7c914f"/>
<path d="M74 168Q77 164 83 166Q86 166 86 169L80 171Z" fill="#839361"/>
<path d="M59 171Q58 167 58 159L53 92Q53 84 58 81L69 83 70 93 68 125 70 160Q70 166 67 174L61 174Z" fill="url(#wood)" stroke="#4d4237" stroke-width="1.8"/>
<path d="M59 95C62 104 59 114 62 126S60 147 63 164M66 98C66 110 64 119 66 130S66 150 67 154M55 92L58 113 57 124" fill="none" stroke="#48372e" opacity=".68" stroke-width="1.18"/>
<path d="M60 105Q63 114 62 121M63 142Q62 152 65 159M65 94L65 108" fill="none" stroke="#d4b082" opacity=".62" stroke-width="1.08"/>
<path d="M57 123Q62 124 69 121L69 125Q63 128 57 127ZM58 128Q65 129 69 127L69 131Q64 134 58 132Z" fill="#977858" stroke="#4d4135" stroke-width=".7"/>
<path d="M58 123R58 123M60 125L66 123M60 130L66 128" fill="none" stroke="#c5a57a" stroke-width=".65" opacity=".8"/>
<path d="M55 91Q63 93 71 88L70 95 56 97Z" fill="url(#band)" stroke="#584940" stroke-width="1"/>
<path d="M43 74Q45 67 52 68L76 68Q85 69 87 74Q84 81 79 84L74 92 57 94 49 85 44 81Z" fill="url(#metal)" stroke="#5e5045" stroke-width="1.5"/>
<ellipse cx="65" cy="76" rx="19.8" ry="7.3" fill="url(#rim)" stroke="#715543" stroke-width="1.17"/>
<ellipse cx="64.7" cy="74.1" rx="15.4" ry="4.95" fill="#453430"/>
<ellipse cx="64.7" cy="74.1" rx="11.5" ry="3.8" fill="url(#coals)"/>
<path d="M58 77L57 69 61 66 65 70 69 67 72 70 72 76Z" fill="#604336"/>
<path d="M58 77L61 74 62 70M68 73L70 70" stroke="#d4814e" stroke-width="1.2" opacity=".9"/>
</g>"""
front="""<g stroke-linejoin="round">
<path d="M45 77Q63 86 85 77L82 83Q67 92 49 84Z" fill="url(#rim)" stroke="#6d5646" stroke-width="1.2"/>
<path d="M49 79Q63 84 80 79" fill="none" stroke="#f2cb93" stroke-opacity=".78" stroke-width="1.1"/>
<path d="M49 82Q50 75 52 70M80 83Q78 76 77 69" fill="none" stroke="#8a6c50" stroke-width="2.6" stroke-linecap="round"/>
<path d="M56 89Q65 91 74 87L73 92Q63 96 57 93Z" fill="url(#band)" stroke="#625343" stroke-width=".7"/>
<circle cx="58" cy="86" r="1.38" fill="#ddbc83"/><circle cx="73" cy="86" r="1.45" fill="#d0a977"/>
<path d="M58 93Q64 94 70 92" fill="none" stroke="#dfa76f" stroke-width=".58" opacity=".8"/>
</g>""".replace('M58 123R58 123','')
def svg(i):
 t=math.tau*i/N
 s=math.sin
 dx=5.5*s(t+.25)+2.4*s(3*t+.6)
 dy=4.6*s(2*t+.32)+2.3*s(t+.6)
 a=4.2*s(t+.9); b=3.5*s(2*t-.15)
 outer=f"""<path d="M64 80 C49 78 43 {66+a:.2f} 47 {54+b:.2f} C49 48 52 43 51 {38+a:.2f} Q58 {43+b:.2f} 59 48 C61 40 {57+dx*.55:.2f} 36 {60+dx:.2f} {31+dy*.52:.2f} C{68+dx*.56:.2f} {23+dy:.2f} {66+dx:.2f} {16+dy*.7:.2f} {62+dx:.2f} {13+dy:.2f} C{79+dx:.2f} {21+dy:.2f} 83 34 {74+dx*.46:.2f} 45 C69 52 73 54 76 57 Q83 53 {82+b:.2f} {44+a:.2f} C{92+dx*.5:.2f} 60 84 77 64 80Z" fill="url(#outer)" stroke="#bb5d39" stroke-opacity=".55" stroke-width=".8"/>"""
 mid=f"""<path d="M63 78 C52 74 51 67 55 60Q56 56 56 {50+b:.2f} C60 54 61 59 63 59 C65 52 {64+dx*.57:.2f} 50 {67+dx*.60:.2f} 45 Q{72+dx*.56:.2f} {38+dy*.55:.2f} {68+dx*.45:.2f} {29+dy*.65:.2f} Q{80+dx*.52:.2f} {41+dy*.45:.2f} 74 50 Q70 56 74 63 Q79 61 80 55 Q87 74 63 78 Z" fill="url(#middle)"/>"""
 core=f"""<path d="M63 76 C55 73 59 64 62 62 L64 67 C66 62 66 55 {71+dx*.25:.2f} {53+dy*.3:.2f} C69 59 74 64 71 70 Q70 76 63 76 Z" fill="url(#core)"/>"""
 sparks=[]
 for j,(ph,ox) in enumerate([(.02,-7),(.43,10),(.7,-3)]):
  q=(i/N+ph)%1;opa=math.sin(math.pi*q)**1.4*.83
  xx=65+ox+8*s(3*q+ph*10)+q*dx*.7;yy=58-(28+j*5)*q
  rad=(1.35 if j==0 else 1.03)*(1-.57*q)
  sparks.append(f'<ellipse cx="{xx:.2f}" cy="{yy:.2f}" rx="{rad:.2f}" ry="{rad*1.23:.2f}" fill="#ffd388" opacity="{opa:.3f}"/>')
 # Only a tiny halo around flame; large playable light masks are independently tinted and placed in Godot.
 return f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">{defs}{behind.replace("M58 123R58 123","")}<ellipse cx="{67+dx*.29}" cy="{56+dy*.12}" rx="{32+1.2*a}" ry="34" fill="url(#fire_air)"/>{outer}{mid}{core}{"".join(sparks)}{front}</svg>'
def render(i):
 raw=subprocess.run(['inkscape','--pipe','--export-type=png','--export-filename=-','--export-width=512','--export-height=768'],input=svg(i).encode(),capture_output=True,check=True).stdout
 pic=Image.open(io.BytesIO(raw)).convert('RGBA').resize((W,H),Image.Resampling.LANCZOS)
 # Pillow clears RGB under fully transparent pixels in this render path without altering opacity.
 p=O/'frames'/f'torch_{i:02}.png';pic.save(p,'PNG',optimize=True)
 return pic
with ThreadPoolExecutor(max_workers=4) as pool:frames=list(pool.map(render,range(N)))
atlas=Image.new('RGBA',(W*4,H*4));meta=[]
for i,im in enumerate(frames):
 x=(i%4)*W;y=(i//4)*H;atlas.paste(im,(x,y))
 assert im.getchannel('A').getpixel((64,174))>180
 meta.append({'index':i,'file':f'assets/torch/frames/torch_{i:02}.png','atlas_rect_px':[x,y,W,H]})
atlas.save(O/'torch_atlas.png',optimize=True)
j={'schema_version':1,'name':'萤火幽林·青铜橡木路炬','atlas_path':'assets/torch/torch_atlas.png','atlas_size_px':[512,768],
 'frame_size_px':[128,192],'columns':4,'rows':4,'frame_count':16,'playback_fps':12,'loop':True,'foot_anchor_px':[64,174],
 'light_anchor_px':[64,65],'reduced_motion_frame_index':6,'initial_board_height_px':48,'frames':meta,
 'notes':'建议实例错开起始帧；角色、血条和光照不随 GIF。大范围光源使用独立 alpha mask；导入纹理不可把黑色当透明。'}
(O/'torch_sheet.json').write_text(json.dumps(j,ensure_ascii=False,indent=2)+'\n')
# Presentation GIF: one fixed ground contact, draw a soft spill only in the preview.
fnt_path=list(Path('/usr/share/fonts/opentype/noto').glob('*CJK*Regular*'))
font=lambda n:ImageFont.truetype(str(fnt_path[0]),n) if fnt_path else ImageFont.load_default()
background=Image.new('RGB',(288,340),'#1e332c')
d=ImageDraw.Draw(background)
d.rounded_rectangle((14,14,274,326),radius=16,fill='#263c33',outline='#4e6956')
d.text((28,26),'幽林路炬',font=font(24),fill='#f2e4c5')
d.text((29,57),'16 帧  ·  12 fps 循环',font=font(14),fill='#cdd8bc')
p=Image.new('RGBA',background.size);q=ImageDraw.Draw(p);q.ellipse((57,249,231,319),fill='#46513b');p=p.filter(ImageFilter.GaussianBlur(13))
background.paste(p,(0,0),p)
seq=[]
for i,im in enumerate(frames):
 b=background.copy();fx=Image.new('RGBA',b.size);d=ImageDraw.Draw(fx)
 t=math.tau*i/N;d.ellipse((88,148,201,279),fill=(219,144,69,int(65+13*math.sin(t))))
 fx=fx.filter(ImageFilter.GaussianBlur(27));b.paste(fx,(0,0),fx)
 obj=im.resize((174,261),Image.Resampling.LANCZOS)
 b.paste(obj,(57,73),obj)
 seq.append(b)
# Shared palette keeps minor lighting variations from pumping independently on every frame.
sample=Image.new('RGB',(288*4,340*4))
for i,fr in enumerate(seq):sample.paste(fr,(288*(i%4),340*(i//4)))
pal=sample.quantize(colors=256)
arr=[im.quantize(palette=pal,dither=Image.Dither.NONE) for im in seq]
(P/'reference').mkdir(exist_ok=True)
arr[0].save(P/'reference/幽林火把_循环预览.gif',save_all=True,append_images=arr[1:],loop=0,duration=[80+(10 if i%3==1 else 0) for i in range(N)],disposal=2,optimize=False)
print('16 RGBA frames, atlas, GIF finished')
