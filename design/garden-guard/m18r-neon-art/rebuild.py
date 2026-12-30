"""Offline M18 targeted atlas rebuild; no Godot, installs, network, profile or save access.
Default: audit/preview into tmp/checks; --apply installs the reviewed PNGs only.
The original 2026-12-30 developer Canvas artwork remains unchanged in git.
"""
import argparse, base64, hashlib, json, math, os, re, shutil, struct, subprocess, tempfile, uuid, zlib
from pathlib import Path
F=Path(__file__).resolve().parent
ROOT=F.parents[2]; ASSET=ROOT/'game/assets/garden_guard_m18_shop'
IDS='cat healer fog mushroom bell longneck chicken'.split()
MASK={
 'cat:battle':[6,9,10,11,15], 'cat:life':[6],
 'healer:battle':[6], 'healer:life':[6,14],
 'mushroom:battle':[6,9,10,11,15], 'mushroom:life':[6],
 'bell:battle':[6,9,10,11,15], 'bell:life':[6],
 'longneck:battle':[6,9,10,11,15], 'longneck:life':[6],
 'chicken:battle':list(range(4,16)), 'chicken:life':list(range(4,16)),
}
BASE='c828708d'
def sha(b): return hashlib.sha256(b).hexdigest()
def dec(png):
 assert png.startswith(b'\x89PNG\r\n\x1a\n')
 w,h,depth,ct,c0,f0,inter=struct.unpack('>IIBBBBB',png[16:29]); assert (depth,ct,c0,f0,inter)==(8,6,0,0,0)
 i=8; comp=bytearray()
 while i<len(png):
  n,tag=struct.unpack('>I4s',png[i:i+8]); b=png[i+8:i+8+n]; i+=12+n
  if tag==b'IDAT':comp.extend(b)
 d=zlib.decompress(comp); stride=w*4; assert len(d)==(stride+1)*h
 dst=bytearray(w*h*4); prev=bytearray(stride)
 for y in range(h):
  j=y*(stride+1); ft=d[j]; line=bytearray(d[j+1:j+stride+1])
  if ft==1:
   for x in range(4,stride):line[x]=(line[x]+line[x-4])&255
  elif ft==2:line=bytearray((a+b)&255 for a,b in zip(line,prev))
  elif ft in (3,4):
   for x in range(stride):
    a=line[x-4] if x>=4 else 0; b=prev[x]; c=prev[x-4] if x>=4 else 0
    if ft==3: v=(a+b)//2
    else:
     pa=abs(b-c);pb=abs(a-c);pc=abs(a+b-2*c);v=a if pa<=pb and pa<=pc else b if pb<=pc else c
    line[x]=(line[x]+v)&255
  else:assert ft==0
  dst[y*stride:(y+1)*stride]=line;prev=line
 return w,h,dst
def enc(w,h,pix):
 def chunk(t,d):return struct.pack('>I',len(d))+t+d+struct.pack('>I',zlib.crc32(t+d)&0xffffffff)
 # Sub filtering retains exact straight-alpha RGB in unchanged cells.
 stride=w*4; raw=bytearray()
 for j in range(0,len(pix),stride):
  line=pix[j:j+stride]; raw+=b'\x01'+line[:4]+bytes((a-b)&255 for a,b in zip(line[4:],line[:-4]))
 return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(raw,9))+chunk(b'IEND',b'')
def blit(dst,W,x,y,w,h,b,srcW=None,srcX=0,srcY=0):
 for j in range(h):
  si=((j+srcY)*(srcW or w)+srcX)*4;di=((y+j)*W+x)*4
  dst[di:di+w*4]=b[si:si+w*4]
def tile(buf,W,i):
 o=bytearray(256*256*4);blit(o,256,0,0,256,256,buf,W,(i%4)*256,(i//4)*256);return o
def bounds(buf,w,th):
 alpha=buf[3::4]; loX=w;hiX=loY=hiY=None
 for k in range(0,len(alpha),w):
  row=alpha[k:k+w];m=bytes(v>th for v in row); l=m.find(b'\x01')
  if l<0:continue
  y=k//w;loY=y if loY is None else loY;hiY=y;loX=min(loX,l);hiX=max(hiX or 0,m.rfind(b'\x01'))
 return None if loY is None else [loX,loY,hiX,hiY]
def relskin(id,m):return 'skins/m18_skin_'+id+'_neon/'+m+'.png'
def base(rel):
 gp=(ASSET/rel).relative_to(ROOT).as_posix()
 return subprocess.check_output(['git','show',BASE+':'+gp],cwd=ROOT)
def browser(html,work,name):
 p=work/(name+'.html');p.write_text(html,encoding='utf8')
 edge=Path(os.environ['ProgramFiles(x86)'])/'Microsoft/Edge/Application/msedge.exe'
 with tempfile.TemporaryDirectory(prefix='edge-',dir=work,ignore_cleanup_errors=True) as profile:
  cmd=[str(edge),'--headless=new','--disable-gpu','--disable-extensions','--disable-background-networking','--disable-sync','--no-first-run','--no-default-browser-check','--disable-component-update','--user-data-dir='+profile,'--dump-dom',p.as_uri()]
  proc=subprocess.run(cmd,cwd=work,capture_output=True,timeout=110)
  if proc.returncode:raise RuntimeError('Edge exited '+str(proc.returncode)+': '+proc.stderr[-300:].decode(errors='replace'))
  matches=re.findall(br'<body[^>]*>BEGINPNG([^<]*)ENDPNG(?:[^<]*)(?:</body>)',proc.stdout,re.I)
  if len(matches)!=1:raise RuntimeError('Canvas renderer did not return results: '+repr(proc.stdout[-350:]))
  return {k.decode():base64.b64decode(v,validate=True) for k,v in (raw.split(b'|',1) for raw in matches[0].split(b'~'))}
def dataurl(png):return 'data:image/png;base64,'+base64.b64encode(png).decode()
def preview(rows,work):
 # 32 cells per role, alternating battle and life, labelled. Images decoded synchronously by Edge's load event.
 ss={}
 for id,vals in rows.items():
  if len(vals)!=2:continue
  ss[id]=[dataurl(v) for v in vals]
 html="""<!doctype html><meta charset=utf-8><body>PRELOAD<script>
let rows=DATA, out=[], colors=['#15222b','#eee5d2','#7a966e','#15222b'];function cv(w,h){let c=document.createElement('canvas');c.width=w;c.height=h;return c}
function draw(){for(let [id,urls] of Object.entries(rows)){
 let a=cv(8*132,34+4*147),g=a.getContext('2d');g.fillStyle='#18232d';g.fillRect(0,0,a.width,a.height);
 g.fillStyle='#fff9dd';g.font='bold 18px sans-serif';g.fillText(id+'  |  full sheet audit  |  B=Battle   L=Life',10,23);
 for(let [m,url] of urls.entries()){let im=document.getElementById(id+'-'+m);if(!im.complete||!im.naturalWidth)throw Error('image not ready');for(let i=0;i<16;i++){
 let x=i%8*132,y=34+147*((i>>3)+m*2);g.fillStyle=colors[(i+m)%4];g.fillRect(x,y,132,129);
 g.drawImage(im,i%4*256,(i>>2)*256,256,256,x+1,y,130,129);g.font='12px monospace';g.fillStyle='#fff9dd';g.fillText((m?'L':'B')+('0'+i).slice(-2),x+6,y+142)}}out.push(id+'|'+a.toDataURL().split(',')[1])}
 document.body.textContent='BEGINPNG'+out.join('~')+'ENDPNG'}window.addEventListener('load',()=>{try{draw()}catch(e){document.body.textContent=String(e)}})</script>"""
 tags=''.join('<img hidden id="'+id+'-'+str(i)+'" src="'+url+'">' for id,urls in ss.items() for i,url in enumerate(urls))
 return browser(html.replace('DATA',json.dumps({id:[0,1] for id in ss}),1).replace('PRELOAD',tags,1),work,'contact')
def main():
 ap=argparse.ArgumentParser();ap.add_argument('--apply',action='store_true'); ns=ap.parse_args()
 work=ROOT/'tmp/checks'/('m18r-neon-'+uuid.uuid4().hex[:10]);work.mkdir(parents=True)
 print('evidence',work,flush=True)
 outdir=work/'candidate';outdir.mkdir();info={};outputs={};stats=[];rows={}
 source=(F/'neon_actions_v2.html').read_text('utf8')
 draws=browser(source.replace('__M18R_REQUEST__',json.dumps(list(MASK.items())+[['home',[]]])),work,'render')
 print('rendered cells + warehouse',len(draws),flush=True)
 for id in IDS:
  rows[id]=[]
  for mode in ['battle','life']:
   key=id+':'+mode;rel=relskin(id,mode);orig=base(rel);w,h,start=dec(orig);assert (w,h)==(1024,1024)
   dest=start[:];changed=[]
   for i in range(16):
    before=tile(start,w,i); after=before
    if i in MASK.get(key,[]):
     W,H,after=dec(draws[key+':'+str(i)]);assert (W,H)==(256,256);blit(dest,w,i%4*256,(i//4)*256,W,H,after)
    bb=bounds(after,256,70);foot=bounds(after,256,190);assert bb[0]>=4 and bb[1]>=4 and bb[2]<=251 and bb[3]<=248,(key,i,bb)
    assert mode!='battle' or abs(foot[3]-bounds(before,256,190)[3])<=1,(key,i,foot,'before',bounds(before,256,190))
    if before!=after:changed.append(i)
    stats.append(dict(role=id,mode=mode,frame=i,alpha70=bb,alpha190=foot,changed=before!=after,
        before_rgba_sha256=sha(before),after_rgba_sha256=sha(after)))
   assert set(changed)<=set(MASK.get(key,[]))
   b=enc(w,h,dest) if changed else orig
   if changed:outputs[rel]=(orig,b)
   rows[id].append(b)
 print('audited',len(stats),'frames',flush=True)
 for nm in ['default','thumb']:
  rel='scenes/m18_home_neon/'+nm+'.png';orig=base(rel);w,h,d=dec(orig);ww,hh,new=dec(draws['home:'+nm]);assert (w,h)==(ww,hh)
  if nm=='default': rect=(445,38,165,142)
  else:rect=(0,0,w,h)
  x,y,sw,sh=rect;blit(d,w,x,y,sw,sh,new,w,x,y)
  outputs[rel]=(orig,enc(w,h,d))
 for key in ['m18_over_power','m18_wing_bags']:
  rel='icons/'+key+'.png';orig=base(rel);w,h,d=dec(orig)
  # A few opaque pixels sit just 2px from the rim: never erase or taper the solid drawing.
  # Inset the original complete artwork by 3px using area sampling in *premultiplied*
  # RGBA. At 250/256 this restores a genuine transparent gutter without flat cut edges.
  pad=3;size=w-2*pad;assert w==h==256
  alpha=d[3::4]; emax=max(max(alpha[:w]),max(alpha[-w:]),max(alpha[0::w]),max(alpha[w-1::w]))
  assert emax<=32,(key,emax)
  dst=bytearray(w*h*4);ratio=w/size
  for y in range(size):
   y0=y*ratio;y1=(y+1)*ratio
   for x in range(size):
    x0=x*ratio;x1=(x+1)*ratio;at=0.;cs=[0.,0.,0.]
    for sy in range(int(y0),min(h,math.ceil(y1))):
     wy=min(y1,sy+1)-max(y0,sy)
     for sx in range(int(x0),min(w,math.ceil(x1))):
      ix=(sy*w+sx)*4;amt=wy*(min(x1,sx+1)-max(x0,sx))*d[ix+3]
      at+=amt
      for c in range(3):cs[c]+=d[ix+c]*amt
    j=((y+pad)*w+x+pad)*4;aa=round(at/(ratio*ratio))
    if aa:
     dst[j:j+4]=bytes([min(255,round(v/at)) for v in cs]+[min(255,aa)])
  assert bounds(dst,w,0)[0]>=pad and bounds(dst,w,0)[2]<w-pad
  info[key]=dict(original_edge_max=emax,inset_pixels=pad,new_edge_max=0)
  outputs[rel]=(orig,enc(w,h,dst))
 for rel,(orig,b) in outputs.items():
  target=ASSET/rel;current=target.read_bytes();assert sha(current) in (sha(orig),sha(b)),('unexpected local edit; refused',rel)
  p=outdir/rel;p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(b)
 print('creating contact sheets',flush=True)
 for name,b in preview(rows,work).items():(work/(name+'-32.png')).write_bytes(b)
 result=dict(source=BASE,renderer_sha256=sha((F/'neon_actions_v2.html').read_bytes()),filter='same-phase RGBA; all 224 cells independently inspected for bounds; no Godot launched',icons=info,
  assets={rel:dict(before=sha(a),after=sha(b)) for rel,(a,b) in outputs.items()},cells=stats)
 (work/'frame-audit.json').write_text(json.dumps(result,ensure_ascii=False,indent=2),encoding='utf8')
 if ns.apply:
  for rel,(orig,b) in outputs.items():
   target=ASSET/rel
   if target.read_bytes()!=b:
    assert sha(target.read_bytes())==sha(orig),('changed during render',rel)
    alt=target.with_name(target.name+'.m18r-tmp')
    assert not alt.exists();alt.write_bytes(b);os.replace(alt,target)
 print(json.dumps(dict(changed_files=len(outputs),modified_frames=sum(s['changed'] for s in stats),reviewed=len(stats),applied=ns.apply,icons=info,evidence=str(work))))
if __name__=='__main__':main()
