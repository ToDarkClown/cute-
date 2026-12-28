# Run inside repository with a private M12-V2 receipt directory; uses no Godot and reads no user saves.
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import numpy as np
import hashlib,json,shutil,sys,csv
from io import BytesIO
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def rawsha(im):return hashlib.sha256(im.tobytes()).hexdigest()
def rel(p):return p.relative_to(repo).as_posix()
def load(p):return Image.open(p).convert('RGBA')
def writej(p,d):p.write_text(json.dumps(d,indent=2,ensure_ascii=False)+'\n','utf8')
def font(n):
 for f in ['C:/Windows/Fonts/msyh.ttc','/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc','C:/Windows/Fonts/arial.ttf']:
  if Path(f).exists():return ImageFont.truetype(f,n)
 return ImageFont.load_default()
repo=Path(sys.argv[1]).resolve(); work=Path(sys.argv[2]).resolve()
approved=repo/'design/garden-guard/m12/evolution-v2'; original=approved/'originals/mushroom.png'; target=repo/'game/tests/m12_forms_v2'
out=approved/'production/mushroom';reg=work/'registered'
assert (repo/'AGENTS.md').is_file() and original.is_file() and reg.is_dir()
out.mkdir(parents=True,exist_ok=True);target.mkdir(exist_ok=True);(target/'contrib').mkdir(exist_ok=True)
names=['mushroom_burst_1','mushroom_burst_2','mushroom_mat_1','mushroom_mat_2'];forms={}
source_orig=sha(original)
# One reference-conditioned action sheet each, original project-authoritative portrait and sprite are never written.
for fn in ['register_mushroom_actions.py','install_mushroom_actions.py','mushroom_action_prompts.json']:
 shutil.copyfile(work/fn,out/fn)
columns=['定稿立绘','定稿待机','眨眼','警觉','准备','出手','收势','受击','回稳','踉跄','倒地']
sheet=Image.new('RGB',(1735,875),(245,239,218));draw=ImageDraw.Draw(sheet)
draw.text((28,15),'蘑菇投手   |   定稿立绘与战斗动作',font=font(31),fill=(54,46,35))
draw.text((28,64),'爆破菇以手抛弹，森林菌灵用种果与灯杖播孢。站立与伏地共用脚底基准，画册立绘直接取项目方定稿。',font=font(17),fill=(90,78,62))
for j,title in enumerate(columns):draw.text((160+j*143,105),title,font=font(16),fill=(87,72,53))
for index,n in enumerate(names):
 route,tier=n.rsplit('_',1);tier=int(tier);key=route+':'+str(tier); title=('爆破菇' if route.endswith('burst') else '森林菌灵')
 source=work/(n+'.png'); master=out/(n+'_sheet.png');shutil.copyfile(source,master)
 m=json.loads((reg/(n+'-poses.json')).read_text('utf8')); assert sha(master)==m['source_sha256']
 portrait=approved/'portraits'/(n+'.png');sprite=approved/'sprites'/(n+'.png')
 tex=target/(n+'_portrait.png');shutil.copyfile(portrait,tex);assert sha(tex)==sha(portrait)
 frames=[load(reg/(n+'-pose-'+str(i)+'.png')) for i in range(1,10)]
 generated_neutral=frames[0]; frames[0]=load(sprite)
 assert len({rawsha(im) for im in frames})==9
 poses=m['poses'];poses[0]=dict(source_sha256=sha(sprite),source_frame=1,source_core_bbox=list(frames[0].getchannel('A').getbbox()),source_crop=[0,0,128,128],source_foot=[64,116],frame_bbox=list(frames[0].getchannel('A').getbbox()),scale=1.0,frame_sha256=rawsha(frames[0]),approved_sprite=rel(sprite))
 idle_a=frames[0].getchannel('A'); amount=int(np.sum(np.array(idle_a)>=128))
 form=dict(actor='mushroom',route=route,tier=tier,name=title,native_right=False,cell=[128,128],foot=52,foot_anchor=[64,116],hit_anchor=[64,83],attack_origin=m['attack_origin'],approved_original=rel(original),approved_original_sha256=source_orig,approved_portrait=rel(portrait),approved_portrait_sha256=sha(portrait),approved_sprite=rel(sprite),approved_sprite_sha256=sha(sprite),portrait_texture='res://'+tex.relative_to(repo/'game').as_posix(),portrait_texture_sha256=sha(tex),source_file=rel(master),source_sha256=sha(master),source_size=m['source_size'],source_method=m['source_method'],idle_opaque_pixels=amount,idle_alpha_bounds=list(idle_a.getbbox()),all_frames_independent=True,scale_per_row=[poses[1]['scale']]*3,pose_audit='Authored poses; frame 1 is the exact owner-approved project sprite. Hurt uses the authored face-shielding flinch and the distinct open-eyed recovery posture also used as attack follow-through; the first pose starts the death sequence. No duplicate frames within any clip.',clips={})
 blueprint={'idle':([1,2,3],4,['approved_idle','blink','alert']), 'attack':([4,5,6],8,['windup','release' if route.endswith('burst') else 'sow','follow_through']),'hurt':([7,6],12,['recoil','return_to_guard']),'death':([7,8,9],6,['impact','kneel','fallen'])}
 for k,(indices,fps,names2) in blueprint.items():
  strip=Image.new('RGBA',(128*len(indices),128))
  for j,i in enumerate(indices):strip.paste(frames[i-1],(128*j,0))
  file=target/(n+'_'+k+'.png');strip.save(file)
  check=load(file)
  for j,i in enumerate(indices): assert rawsha(check.crop((128*j,0,128*(j+1),128)))==rawsha(frames[i-1])==poses[i-1]['frame_sha256']
  form['clips'][k]=dict(path='res://'+file.relative_to(repo/'game').as_posix(),frames=len(indices),fps=fps,authored_poses=names2,sha256=sha(file),source_indices=indices,native_right=False,origin=[poses[i-1] for i in indices])
 forms[key]=form
 y=153+index*170
 draw.rounded_rectangle((13,y-8,1717,y+149),radius=14,fill=((236,225,201) if index%2==0 else (241,232,211)),outline=(209,194,162))
 draw.text((26,y+32),title,font=font(22),fill=(58,51,40));draw.text((27,y+69),'第 '+str(tier)+' 阶',font=font(17),fill=(122,93,54))
 scenes=[load(portrait)]+frames[:7]+[frames[5]]+frames[7:]
 for j,v in enumerate(scenes):
  if j==0:
   v.thumbnail((118,132),Image.Resampling.LANCZOS);x=147+(128-v.width)//2;yy=y+(135-v.height)
  else:
   x=147+143*j;yy=y+4
  sheet.paste(v,(x,yy),v)
 draw.line((143,y+143,1704,y+143),fill=(199,184,155))
 sheetname=out/'mushroom_v2_contact.png'
sheet.save(sheetname)
writej(target/'contrib/mushroom.json',{'forms':forms})
writej(out/'mushroom_contribution.json',{'forms':forms})
note=['# 蘑菇 · 十二月二十八日定稿动作交接','','项目方已指定的 originals/mushroom.png、四张 portraits 和四张 sprites 原封未动。高清立绘逐字节运行副本、战斗 idle[0] 全 RGBA 逐像素匹配定稿。其余姿势使用内置 ImageGen 逐套引用指定高清立绘绘制，批次提示及完整动作母图保留于本目录；透明裁切脚本仅登记源帧，不重画角色。无第三方素材。','', '爆破菇：短引线红帽→火焰护目镜；后撤蓄力、对左脱手、双手收势。森林菌灵：小苗橡果→花园灯杖；向左播撒，种果及木杖传递与投弹区分。所有动作朝左，实际命中由原游戏处理。','', '核验：4×(3待机+3攻击+2受击+3倒地)=44 个动作槽，36 个不同姿势（受击第一拍为实际绘制的缩身防护与倒地第一拍共用，第二拍为实际绘制的睁眼回稳姿势与攻击收势共用）。两帧以12 fps登记，合计约0.167秒。脚底以 (64,116) 登记，倒地没有被单帧放大；原画像素、透明边、帧定位、立绘及条带 SHA 见 mushroom_contribution.json。离线联系图不是实战截图。Godot接入、实窗证据与整体验收由根集成记录单列；本专项未启动 Godot。']
(out/'README.md').write_text('\n'.join(note)+'\n','utf8')
print('mushroom_assets_ok',len(forms),sum(len(f['clips']) for f in forms.values()),sha(target/'contrib/mushroom.json'),sha(sheetname))

