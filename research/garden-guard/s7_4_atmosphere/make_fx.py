"""Original S7-4 atmosphere textures; no inputs other than this source."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
import math, json
import numpy as np

OUT=Path(__file__).resolve().parent/'pack'/'assets'/'fx'
OUT.mkdir(parents=True,exist_ok=True)
FX=[]
def save(im,name,usage,opacity=None,**meta):
 im=im.convert('RGBA')
 im.save(OUT/name,optimize=True)
 FX.append(dict(id='s74_atmo_'+name[:-4],path='assets/fx/'+name,size_px=list(im.size),pixel_format='RGBA8',pivot_uv=[.5,.5],usage=usage,**({'suggested_opacity':opacity} if opacity is not None else {}),**meta))

def rgba(rgb,alpha):
 a=np.floor(np.clip(alpha,0,1)*255+.5).astype(np.uint8)
 d=np.empty((*a.shape,4),dtype=np.uint8);d[:,:,:3]=rgb;d[:,:,3]=a
 return Image.fromarray(d,'RGBA')
def ss(arr):return arr*arr*(3-2*arr)
def grid(w,h):
 x=(np.arange(w)+.5-w/2)/(w/2)
 y=(np.arange(h)+.5-h/2)/(h/2)
 return np.meshgrid(x,y)
def dnoise(x,y,s):
 return (.56+.17*np.sin(x*13+y*6.8+s)+.105*np.sin(y*17-x*3.7+s*2.0)+.066*np.cos(x*23.2+y*23.6+s*.80)+.055*np.sin(x*35.6-y*14.2+1.7*s))
def fog(i):
 X,Y=grid(512,256)
 choices=[
 [(-.51,.12,.27,.18,.83),(-.18,.01,.35,.22,1),(.20,-.028,.33,.14,.86),(.53,-.125,.29,.16,.59)],
 [(-.57,-.06,.28,.16,.51),(-.29,-.17,.33,.16,.71),(.11,.024,.38,.25,1),(.51,.086,.27,.15,.75)],
 [(-.67,.11,.21,.13,.70),(-.34,.15,.32,.160,.67),(-.04,-.04,.33,.19,.79),(.24,-.12,.31,.155,.89),(.56,.085,.26,.16,.62)]]
 DX=X+.019*np.sin(X*9+Y*5+1.4*i)
 DY=Y+.021*np.sin(X*8.4+Y*4.1+2*i)+.018*np.sin(X*14+3*i)
 R=np.zeros(X.shape)
 for x,y,sx,sy,a in choices[i]:
  t=(DX-x)/sx
  R+=a*np.exp(-1.54*(t*t+((DY-y)/sy)**2))
 S=np.clip(1-abs(X),0,1)
 H=np.clip(1-abs(Y)*1.69,0,1)
 alpha=(1-np.exp(-.87*R))*(.51+.24*dnoise(X,Y,i*2.74))*ss(np.clip(S/.27,0,1))*ss(np.clip(H/.55,0,1))
 alpha[abs(X)>.96]=0
 return rgba([(226,234,238),(223,234,235),(229,234,235)][i],alpha)
for i,style in enumerate(['细长顺风云带','中间聚拢的矮云纹','高低交叠的短云纹']):
 save(fog(i),f'low_fog_ribbon_{i+1:02}.png','低雾：'+style,0.28,blend='normal',scroll='screen or board-local, no tile',alpha_note='边缘渐隐，雾层与战斗警示分开绘制')

X,Y=grid(256,256);D=np.sqrt(X*X+Y*Y)
save(rgba((255,255,255),np.square(np.clip(1-np.square(D/.91),0,1))), 'radial_light_mask.png','灯笼范围光：白色遮罩，运行时着色',0.35,blend='add_or_screen',alpha_note='径向单调衰减；不烘焙琥珀色')

S=5
def bezier(points,n=17):
 t=[]
 for a,b,c,d in points:
  for i in range(n):
   k=i/n;u=1-k
   t.append((u**3*a[0]+3*u*u*k*b[0]+3*u*k*k*c[0]+k**3*d[0],u**3*a[1]+3*u*u*k*b[1]+3*u*k*k*c[1]+k**3*d[1]))
 t.append(points[-1][-1]);return t
def paint(n,outline,shade,veins=()):
 h=n*S
 P=lambda pts:[(round(x*S),round(y*S)) for x,y in pts]
 mask=Image.new('L',(h,h));md=ImageDraw.Draw(mask)
 md.polygon(P(bezier(outline)),fill=255)
 mask=mask.filter(ImageFilter.GaussianBlur(S*.24))
 U,V=np.meshgrid(np.arange(h)/S,np.arange(h)/S)
 rgb=shade(U,V)
 a=np.asarray(mask)
 d=np.dstack((np.clip(rgb,0,255).astype(np.uint8),a))
 img=Image.fromarray(d,'RGBA')
 lines=Image.new('RGBA',(h,h));ld=ImageDraw.Draw(lines)
 for p,wide,col in veins:
  ld.line(P(bezier(p)),fill=col,width=max(1,round(wide*S)),joint='curve')
 lines=lines.filter(ImageFilter.GaussianBlur(.28*S))
 img=Image.alpha_composite(img,lines)
 # Keep normalized alpha from the painted silhouette after strokes.
 img.putalpha(mask)
 return img.resize((n,n),Image.Resampling.LANCZOS)
def body(u,v,dark,pale,cx,cy,spread,wobble=4):
 I=np.clip(.3+.61*np.exp(-((u-cx)**2+(v-cy)**2)/spread)+.13*(.45-v/64)+.07*np.sin(u*.23+v*.16),0,1)
 col=np.asarray(dark)[None,None,:]+I[...,None]*(np.asarray(pale)-np.asarray(dark))[None,None,:]
 tone=wobble*(.62*np.sin(u*1.81+v*.97)*np.cos(v*.67)+.23*np.sin(u*.43+v*1.12))
 return col+tone[...,None]
a=[
 ((22,45),(15,37),(15,31),(20,23)),
 ((20,23),(24,18),(31,13),(39,16)),
 ((39,16),(45,19),(42,22),(46,23)),
 ((46,23),(54,22),(53,28),(49,36)),
 ((49,36),(44,46),(31,49),(22,45))]
v0=[
 ([((24,44),(26,34),(33,24),(41,23))],1.4,(249,201,194,101)),
 ([((23,43),(27,36),(26,30),(29,28))],.9,(142,66,86,77)),
 ([((27,45),(34,41),(42,38),(46,32))],.9,(255,209,198,76))]
save(paint(64,a,lambda u,v:body(u,v,(163,67,92),(255,225,218),35,24,740),v0),'spring_petal_cup.png','春：小而弯曲的花瓣',0.74,color_note='暖粉本色；变暗优先调 modulate')
b=[
 ((17,41),(17,29),(27,20),(35,19)),
 ((35,19),(39,19),(45,20),(45,26)),
 ((45,26),(47,27),(50,28),(48,32)),
 ((48,32),(41,44),(29,43),(22,45)),
 ((22,45),(19,46),(17,44),(17,41))]
v1=[
 ([((18,43),(24,37),(36,33),(45,29))],1.2,(254,218,212,98)),
 ([((19,43),(24,40),(32,38),(38,37))],.85,(163,75,100,74))]
save(paint(64,b,lambda u,v:body(u,v,(169,78,109),(253,226,216),38,26,454),v1),'spring_petal_side.png','春：薄边侧向花瓣',0.68)
lo=[
 ((15,49),(16,43),(20,37),(19,29)),
 ((19,29),(23,29),(25,32),(29,29)),
 ((29,29),(29,26),(31,22),(31,17)),
 ((31,17),(35,18),(37,20),(39,18)),
 ((39,18),(43,17),(48,14),(51,11)),
 ((51,11),(49,15),(51,22),(50,26)),
 ((50,26),(50,29),(53,30),(55,31)),
 ((55,31),(51,34),(49,38),(46,39)),
 ((46,39),(50,41),(50,43),(49,45)),
 ((49,45),(42,45),(39,49),(33,48)),
 ((33,48),(26,49),(21,49),(15,49))]
lv=[
 ([((15,49),(25,45),(38,33),(50,14))],1.5,(249,188,97,130)),
 ([((27,42),(26,38),(28,35),(29,31))],.85,(255,192,116,83)),
 ([((37,34),(43,36),(50,33),(52,32))],.9,(255,189,92,91)),
 ([((38,33),(38,29),(35,26),(34,23))],.8,(125,57,33,76)),
 ([((25,45),(32,45),(38,44),(43,43))],.8,(125,57,33,73))]
save(paint(64,lo,lambda u,v:body(u,v,(141,65,35),(246,169,83),39,28,496),lv),'autumn_leaf_bronze.png','秋：折弯的赤铜落叶',0.74)
def snow_near():
 n=48;s=5;center=n*s/2;pix=lambda r,t:(round(center+r*s*math.cos(t)),round(center+r*s*math.sin(t)))
 mask=Image.new('L',(n*s,n*s));d=ImageDraw.Draw(mask)
 def stroke(a,b,w,opacity):
  w=round(w*s)
  d.line([a,b],width=w,fill=opacity)
  for x,y in (a,b):d.ellipse((x-w/2,y-w/2,x+w/2,y+w/2),fill=opacity)
 for i in range(6):
  ang=i*math.tau/6+.20
  top=11.5+(.65 if i%2==0 else -.28)
  stroke(pix(.25,ang),pix(top,ang),1.48,243)
  for j in (-1,1):
   d0=7.5; a=pix(d0,ang)
   t=ang+j*.84
   end=(a[0]+round(3.4*s*math.cos(t)),a[1]+round(3.4*s*math.sin(t)))
   stroke(a,end,1.22,229)
 d.ellipse((center-1.66*s,center-1.66*s,center+1.66*s,center+1.66*s),fill=251)
 mask=mask.filter(ImageFilter.GaussianBlur(.43*s)).resize((n,n),Image.Resampling.LANCZOS)
 im=Image.new('RGBA',(n,n),(248,245,234,0));im.putalpha(mask);return im
save(snow_near(),'snow_near_flake.png','冬：近景小雪晶，暖白',0.71,nominal_draw_diameter_px=10)
x,y=grid(48,48);dist=np.sqrt((x*1.10)**2+y*y);alpha=.68*np.exp(-39*dist**2)*ss(np.clip((.53-dist)/.13,0,1))
save(rgba((230,236,242),alpha),'snow_far_flake.png','冬：虚焦远雪，不抢路标',0.48,nominal_draw_diameter_px=8)
x,y=grid(32,32); R=np.sqrt(x*x+y*y)
alpha=(.89*np.exp(-60*R**2)+.175*np.exp(-11*R**2))*ss(np.clip((.76-R)/.31,0,1))
glow=np.clip(1-R*2.8,0,1)
c=np.stack([255*np.ones_like(R),176+57*glow,79+102*glow],axis=-1).astype(np.uint8)
save(rgba(c,alpha),'firefly_core.png','林：零星近景萤点，亮心带微晕',0.72,blend='normal_or_add')

for row in FX:
 im=Image.open(OUT/Path(row['path']).name)
 a=im.getchannel('A')
 b=a.getbbox()
 assert im.mode=='RGBA' and b and min(b[:2])>=2 and b[2]<=im.width-2 and b[3]<=im.height-2,(row,b)
 assert 0<a.getextrema()[1]<=255
 row['alpha_visible_rect_px']=list(b)
(OUT/'fx_manifest.json').write_text(json.dumps({'source':'make_fx.py (original procedural, no external images)','alpha':'straight', 'entries':FX},ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
print('Validated',len(FX),'textures and transparent borders')
