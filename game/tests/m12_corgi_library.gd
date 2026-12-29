extends "res://scripts/garden_guard/art_library.gd"
## Isolated M12 library; no changes to wardrobe ownership, receipts, save keys or user profile.
const Identity13 = preload("res://scripts/garden_guard/m13_identity.gd")
const Life16 = preload("res://tests/m16_corgi_life.gd")
# Display capability stays on this isolated art instance, never on shared save/config data.
var _m13_arcade_names := Identity13.active() and "--m12-art-v1" not in OS.get_cmdline_user_args()

func arcade_partner_name(actor_id: String, legacy_name: String) -> String:
 return Identity13.name_for(actor_id, legacy_name, _m13_arcade_names)

const BASE:="res://tests/m12_corgi/"
const DISPLAY:="菜叶柯基"
const SLOT_COVER := "s7_lobby_play_slots"

# The frozen lobby photograph contains three old guard symbols. Draw the
# current reel tile and F1 on top, in cover coordinates, including focus crop.
class ReelCover extends Texture2D:
 const Cabinet = preload("res://scripts/garden_guard/s5_reel_cabinet.gd")
 const CELLS := [Rect2(113,102,221,111), Rect2(553,235,197,100), Rect2(542,345,195,99)]
 var source: Texture2D
 var dog: Texture2D
 func _get_width() -> int: return source.get_width()
 func _get_height() -> int: return source.get_height()
 func _draw_rect_region(canvas:RID,rect:Rect2,src:Rect2,shade:Color,flip:bool,clip_uv:bool) -> void:
  source.draw_rect_region(canvas,rect,src,shade,flip,clip_uv)
  if not src.has_area():return
  var tile:Texture2D=Cabinet.tile_texture(0)
  for cell:Rect2 in CELLS:
   _layer(canvas,rect,src,shade,cell,tile)
   var extent:=dog.get_size()*(cell.size.y*.9/dog.get_height())
   _layer(canvas,rect,src,shade,Rect2(cell.get_center()-extent*.5,extent),dog)
 func _layer(canvas:RID,rect:Rect2,src:Rect2,shade:Color,area:Rect2,tex:Texture2D) -> void:
  var shown:=area.intersection(src)
  if not shown.has_area():return
  var scale_out:=rect.size/src.size
  var scale_in:=tex.get_size()/area.size
  var dest:=Rect2(rect.position+(shown.position-src.position)*scale_out,shown.size*scale_out)
  var part:=Rect2((shown.position-area.position)*scale_in,shown.size*scale_in)
  tex.draw_rect_region(canvas,dest,part,shade)

func _init() -> void:
 super()
 # Reserve this instance's alias before the threaded lobby preloader runs.
 # V1 and the ordinary ArtLibrary retain their own immutable art.
 if "--m12-art-v1" in OS.get_cmdline_user_args():return
 var cover:=ReelCover.new()
 cover.source=super.texture(SLOT_COVER)
 cover.dog=portrait("bigmouth")
 textures[SLOT_COVER]=cover

const SEQS:={
 "idle":[0,0,0,7,0], "move":[0,16,18,17], "attack":[1,1,2,3,3,0], "skill":[9,8,8,6,1,0],
 "hurt":[10,11,12,13,14], "death":[10,11,12,13,14], "retreat":[1,10,11,12,14],
 "celebrate":[0,17,24,25,24,0], "brace":[1,19,6,1], "land":[25,24,17,1,0],
 "walk":[0,16,18,17,0,16], "eat":[0,1,2,3,7,0], "held":[20,21,20,18],
 "drowsy":[0,7,21,22], "sleep_start":[7,21,22,11,12], "sleep_loop":[12,12,11,12],
 "wake":[12,11,22,7,0], "pet_start":[0,20,7],"pet_loop":[7,21,7,26],
 "pet_end":[21,7,0],"play":[17,24,25,5,19,0],
 "m12_bite":[1,2,3,0], "m12_paw":[4,5,6,0], "m12_bump":[9,8,6,1,0],
 "m12_hurt":[10,11,1,0], "m12_down":[10,11,12,13,14],"m12_restore":[14,13,12,11,1,0],
 "heal":[7,4,0], "aura":[7,0]
}
# Crop-relative head positions measured on the ten approved HTML drawings. 128-unit
# local pose coordinates, rotated about the same foot as the atlas bake.
const HEAD_X:=[-.13,-.18,-.19,-.18,-.12,-.2,-.17,-.13,-.17,-.19]
const HEAD_Y:=[.71,.67,.62,.64,.72,.69,.59,.72,.69,.66]
const W:=[365,374,413,379,362,415,391,368,355,306]
const H:=[366,288,318,303,360,346,291,355,238,228]
const SAMPLES:=[[0,0,0,0],[1,-1,0,0],[2,-4,0,-2],[3,-2,0,-1],[4,0,0,0],[5,-4,0,2],[6,-3,0,1],[7,0,0,0],[8,-8,-5,-4],[9,1,0,0],[1,2,0,6],[7,2,0,12],[7,4,0,25],[7,5,0,48],[7,6,0,72],[7,0,0,0],[0,0,-2,-2],[4,-1,-3,1],[0,1,0,2],[6,-1,0,3],[0,0,0,-3],[7,0,0,3],[1,0,0,6],[9,0,0,13],[0,0,-5,1],[4,0,-7,-2],[7,0,-1,2],[6,0,0,0]]
const LIFE_SEQS:={"idle":[0,7,0,18],"walk":[0,16,18,17,0,16],"pet_start":[0,20],"pet_loop":[7,21,7,26],"pet_end":[21,0],"eat":[0,1,2,3,7,0],"play":[17,24,25,5,19,0],"held":[20,21],"land":[17,0],"drowsy":[0,7,21,22],"sleep_start":[22,12],"sleep_loop":[12,12,11,12],"wake":[12,11,1,0],"celebrate":[0,25,17,0]}
const LIFE_FPS:={"idle":4.,"walk":8.,"pet_start":8.,"pet_loop":6.,"pet_end":8.,"eat":8.,"play":8.,"held":4.,"land":8.,"drowsy":4.,"sleep_start":6.,"sleep_loop":4.,"wake":8.,"celebrate":8.}
static func seq(context:String,clip:String)->Array:
 if context=="life" and Life16.active():return Life16.SEQUENCES[clip]
 if context=="life" and LIFE_SEQS.has(clip):return LIFE_SEQS[clip]
 return SEQS[clip]
static var atlas_cache:Dictionary={}
static var packed:Dictionary={}
static func texture_safely(path:String)->Texture2D:
 if atlas_cache.has(path):return atlas_cache[path]
 var tex:Texture2D
 if FileAccess.file_exists(path+".import") and ResourceLoader.exists(path):tex=load(path) as Texture2D
 if tex==null and FileAccess.file_exists(path):
  var im:=Image.new()
  var err:=im.load_png_from_buffer(FileAccess.get_file_as_bytes(path))
  if err==OK and not im.is_empty():
   tex=ImageTexture.create_from_image(im)
   # This real decoded texture must also satisfy the app's threaded warm-up queue,
   # which queries ResourceLoader.has_cached(path), not our visual dictionary.
   if (path.begins_with(BASE) or path.begins_with(Life16.BASE)) and not ResourceLoader.has_cached(path):tex.take_over_path(path)
  else:push_error("F1 PNG decode failed (%d): %s"%[err,path])
 if tex==null:return null
 atlas_cache[path]=tex
 return tex
static func frame_set(context:String="battle",skin:String="default")->SpriteFrames:
 var look:="bigmouth_garden" if skin=="bigmouth_garden" else "default"
 var k:=context+"_"+look
 var hd:=context=="life" and Life16.active()
 var cache_key:=k+"@m16" if hd else k
 if packed.has(cache_key):return packed[cache_key]
 var cell:int=Life16.CELL if hd else 128
 var cols:int=Life16.COLS if hd else 7
 var count:int=Life16.COUNT if hd else 28
 var dir:String=Life16.BASE if hd else BASE
 var tex:=texture_safely(dir+k+".png")
 if tex==null or tex.get_size()!=Vector2(cols*cell,4*cell):return null
 var frames_out:=SpriteFrames.new()
 frames_out.remove_animation(&"default")
 var cells:Array[AtlasTexture]=[]
 for i in count:
  var frame:=AtlasTexture.new()
  frame.atlas=tex;frame.region=Rect2((i%cols)*cell,(i/cols)*cell,cell,cell);frame.filter_clip=true;cells.append(frame)
 for name_:String in SEQS:
  var clip:StringName=StringName(name_)
  frames_out.add_animation(clip)
  frames_out.set_animation_loop(clip,name_ in ["idle","move","walk","held","pet_loop","sleep_loop"])
  frames_out.set_animation_speed(clip,4. if name_ in ["idle","pet_loop","sleep_loop"] else 12.)
  if context=="life" and LIFE_SEQS.has(name_):
   frames_out.set_animation_speed(clip,float(LIFE_FPS[name_]))
   frames_out.set_animation_loop(clip,name_ in ["idle","walk","pet_loop","play","held","drowsy","sleep_loop"])
  for id:int in seq(context,name_):frames_out.add_frame(clip,cells[id])
 packed[cache_key]=frames_out
 return frames_out
func actor_frames(id:String)->SpriteFrames:
 if id=="bigmouth":return frame_set("battle")
 return super.actor_frames(id)
func battle_frames(id:String)->SpriteFrames:
 if id=="bigmouth":return frame_set("battle")
 return super.battle_frames(id)
func life_frames(id:String)->SpriteFrames:
 if id=="bigmouth":return frame_set("life")
 return super.life_frames(id)
func life_render_scale(id:String)->float:
 if id=="bigmouth":return 128.0/float(Life16.CELL) if Life16.active() else 1.
 return super.life_render_scale(id)
func m16_life_active()->bool:
 return Life16.active()
func m16_life_anchor(actor:String,clip:String,frame:int,what:String)->Vector2:
 if actor!="bigmouth" or not Life16.active():return Vector2.INF
 return Life16.anchor(clip,frame,what)
func texture(alias:String)->Texture2D:
 if alias=="s4_photo_bigmouth":return texture_safely(BASE+"f1_album.png")
 var cx:="";var clip:=""
 if alias.begins_with("gg_bigmouth_"):
  cx="battle";clip=alias.trim_prefix("gg_bigmouth_")
 elif alias=="s5_battle_attack_bigmouth":cx="battle";clip="attack"
 elif alias.begins_with("s5_life_bigmouth_"):
  cx="life";clip=alias.trim_prefix("s5_life_bigmouth_")
 if cx!="" and SEQS.has(clip):
  var hd:=cx=="life" and Life16.active()
  var cache_key:=alias+"@m16" if hd else alias
  if textures.has(cache_key):return textures[cache_key]
  var cell:int=Life16.CELL if hd else 128
  var cols:int=Life16.COLS if hd else 7
  var dir:String=Life16.BASE if hd else BASE
  var src:=texture_safely(dir+cx+"_default.png")
  if src==null:return null
  var im:=src.get_image()
  if im==null:return null
  var ids:Array=seq(cx,clip)
  var strip:=Image.create(ids.size()*cell,cell,false,Image.FORMAT_RGBA8)
  if im.is_compressed():im.decompress()
  if im.get_format()!=Image.FORMAT_RGBA8:im.convert(Image.FORMAT_RGBA8)
  for i in ids.size():
   var f:int=int(ids[i]);strip.blit_rect(im,Rect2i((f%cols)*cell,(f/cols)*cell,cell,cell),Vector2i(i*cell,0))
  var out:=ImageTexture.create_from_image(strip);textures[cache_key]=out;return out
 return super.texture(alias)
func portrait(id:String)->Texture2D:
 if id=="bigmouth":return texture_safely(BASE+"f1_idle_source.png")
 return super.portrait(id)
func card_portrait(id:String)->Texture2D:
 if id=="bigmouth":return portrait(id)
 return super.card_portrait(id)
func life_paths(id:String)->Array:
 if id=="bigmouth":
  frame_set("life")
  return [Life16.BASE+"life_default.png"] if Life16.active() else [BASE+"life_default.png"]
 return super.life_paths(id)
func battle_paths(id:String)->Array:
 if id=="bigmouth":
  frame_set("battle")
  return [BASE+"battle_default.png"]
 return super.battle_paths(id)
static func pose_points(context:String)->Dictionary:
 if context=="life" and Life16.active():return Life16.wardrobe_points()
 var out:Dictionary={}
 for clip:String in SEQS:
  var indexed:Dictionary={}
  var ids:Array=seq(context,clip)
  for i in ids.size():
   var n:int=ids[i];var v:Array=SAMPLES[n];var index:int=v[0]
   var unit:float=(.242 if index>=8 else .203)*(1.15 if context=="life" else 1.)
   var p:=Vector2(float(HEAD_X[index])*float(W[index])*unit,-float(HEAD_Y[index])*float(H[index])*unit).rotated(deg_to_rad(float(v[3])))
   p+=Vector2(float(v[1]),float(v[2])+(51. if context=="life" else 54.))
   if n>=11 and n<=14:p+=Vector2(-7,-8)*(n-10)
   if context=="battle":p.x=-p.x
   indexed[str(i)]={"head":{"position":[p.x,p.y],"rotation_deg":float(v[3])*(1. if context=="life" else -1.),"scale":[1.,1.],"layer":"front"},"aura":{"position":[0,8]}}
  out[clip]=indexed
 return out
func install_wardrobe(v)->void:
 if v==null:return
 if v.get_meta(&"m12_f1_installed",false) and v.get_meta(&"m16_life_installed",false)==Life16.active():return
 for context:String in ["life","battle"]:
  var poses:=pose_points(context)
  var mask_path:=(Life16.BASE if context=="life" and Life16.active() else BASE)+context+"_leaf_mask.png"
  var mask:=texture_safely(mask_path)
  if mask!=null:v.cache[mask_path]=mask
  for skin:String in ["default","bigmouth_garden"]:
   var k:="bigmouth/"+skin+"/"+context
   v.frames_cache[k]=frame_set(context,skin)
   v.config.poses[k]=poses;v.extra_poses[k]=poses
   var masks:Dictionary={}
   for clip:String in SEQS:masks[clip]=mask_path
   v.config.masks[k]=masks
   v.hat_fit.crowns[k]={}
   v.hat_reference_scales[k]=1.
  v.head_fits["bigmouth/*/"+context]={"hats":{"width":43.,"rotation_deg":-2.,"offset":[0,-2],"crowns":{}},"pins":{"base_offset":[-2,4]}}
 v.set_meta(&"m12_f1_installed",true)
 v.set_meta(&"m16_life_installed",Life16.active())
