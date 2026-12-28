"""Build a read-only review plate from the actually sealed runtime PNGs, not game footage."""
from pathlib import Path
import io,json
from PIL import Image, ImageDraw, ImageFont
import m12_v2_asset_guard as g

FOLDER="design/garden-guard/m12/evidence/v2-integration"
ORDER=[("反撞护田","bigmouth_bump"),("替身护卫","bigmouth_cover"),("爆破菇","mushroom_burst"),("森林菌灵","mushroom_mat"),("云中雨龙","fog_corridor"),("御风白虎","fog_runner")]
def main():
 gate=g.verify(deep=True);manifest=json.loads(g.read(g.ROOT,g.DIR+'manifest.json'));out=g.ROOT/FOLDER
 out.mkdir(parents=True,exist_ok=True)
 font=g.ROOT/'game/assets/fonts/noto_sans_cjk_sc_regular.otf'
 def face(n):return ImageFont.truetype(str(font),n)
 page=Image.new('RGBA',(1440,1410),'#f5efe2');d=ImageDraw.Draw(page)
 def lab(pos,msg,n,fill='#46372b'):d.text(pos,msg,font=face(n),fill=fill)
 lab((28,13),'守住萝卜田   /   十二套进化形态 · 定稿与动作',32)
 lab((29,64),'逐格读取 M12 V2 已签名运行图集。左为定稿高清立绘；最右为倒地末帧。离线动作索引，不是实战截图。',17,'#655e50')
 cols=[(178,122),(314,206),(538,283),(840,181),(1043,323)]
 for (left,w),title in zip(cols,['高清定稿','待机  原姿 / 呼吸','出手  准备 → 释放 → 收势','受击  撞击 → 回稳','倒地  起始 → 中段 → 落地']):lab((left,101),title,16)
 rec=[]
 for ix,(label,route) in enumerate(ORDER):
  for tier in (1,2):
   k=route+':'+str(tier);f=manifest['forms'][k];row=ix*2+tier-1;y=132+row*102
   tint=(('#e8dac4','#f0e5d3') if ix<2 else ('#e4dcbf','#efe7cf') if ix<4 else ('#d3e4dd','#e2efe8'))[tier-1]
   d.rounded_rectangle((19,y,1420,y+96),radius=12,fill=tint)
   lab((34,y+15),label,20);lab((35,y+53),('E1  进化' if tier==1 else 'E2  超级进化'),14,'#5d6556')
   def drawimage(im,left,right,dim):
    im=im.convert('RGBA');im.thumbnail((dim,83),Image.Resampling.LANCZOS);page.alpha_composite(im,((left+right-im.width)//2,y+(96-im.height)//2))
   hd=Image.open(io.BytesIO(g.read(g.ROOT,f["approved_portrait"])))
   drawimage(hd,166,305,106)
   selected={}
   for (left,w),pose,count in zip(cols[1:],['idle','attack','hurt','death'],[2,3,2,3]):
    c=f['clips'][pose];n=c['frames'];src=Image.open(io.BytesIO(g.read(g.ROOT,'game/'+c['path'][6:])))
    ids=[round(j*(n-1)/(count-1)) for j in range(count)]
    if pose=='idle':ids=[0,1]  # loop end can deliberately repeat frame zero
    if pose=='attack' and f['actor']=='bigmouth':ids=[0,1,n-1]  # real bite impact index
    selected[pose]=ids
    for j,num in enumerate(ids):
     cell=src.crop((num*128,0,(num+1)*128,128))
     # Keep the full 128x128 cell and the common foot; don't recenter moving limbs.
     drawimage(cell,left+w*j//count,left+w*(j+1)//count,88)
   rec.append({'form':k,'pose_frames':selected})
 lab((27,1373),'每格保持原图比例。三位伙伴的完整动作、柯基的咬击/挥爪/反撞/恢复请进原生图鉴或查各专项来源联系图。',15,'#655e50')
 output=out/'M12-V2-十二形态定稿与动作索引.png';page.convert('RGB').save(output)
 receipt={'kind':'offline compiled sprite atlas contact only','manifest_sha256':gate['manifest_sha256'],'image_sha256':g.digest(output.read_bytes()),'rows':rec}
 (out/'M12-V2-contact-proof.json').write_text(json.dumps(receipt,ensure_ascii=False,indent=2),encoding='utf8')
 print(output,receipt['image_sha256'])
if __name__=='__main__':main()
