extends RefCounted
## M16 retail projection. Old catalogue files, save schema, receipts and artwork
## stay immutable. Historical standalone scenes (including M13/M14) keep old stock.
const HAT_WEARERS := ["fog", "longneck"]
# Registered as accessories by the enemy extension; these four are genuine hats.
const SUPPORT_HATS := ["shell_thrower_acorn_hat", "shell_thrower_sun_hat", "shell_thrower_court_cap", "shell_thrower_night_cap"]
const ASSETS := "res://assets/garden_guard_m16_wardrobe/"
const CUFF := "m16_folded_leaf_cuff"
const MOTH := "m16_paper_moth"
const MOTH_TARGETS := ["bigmouth","claude","healer","longneck","fog","mushroom","bell","deepseek","slime","armadillo","shell_slime","roller","sprout_slime","herb_snail","burrow_mole","slimelet","shell_thrower"]
# Actual 7x4 F1 battle sheet, local 128px cells. The pin lands on the lower
# *outer* ear where ochre meets cheek, never on the forehead. The two costumes
# share the silhouette; the battle body faces right before horizontal flip.
const BATTLE_EAR := [
 Vector2(57,77),Vector2(67,88),Vector2(70,80),Vector2(69,87),Vector2(57,76),Vector2(61,78),Vector2(71,90),
 Vector2(57,78),Vector2(70,78),Vector2(59,85),Vector2(61,84),Vector2(55,70),Vector2(52,68),Vector2(46,68),
 Vector2(45,77),Vector2(56,79),Vector2(59,73),Vector2(59,72),Vector2(57,77),Vector2(68,92),Vector2(58,74),
 Vector2(55,79),Vector2(60,90),Vector2(57,87),Vector2(59,71),Vector2(57,69),Vector2(57,77),Vector2(71,90)]
static func active() -> bool:
 return Engine.get_meta("garden_guard_player", false) == true or ("--test-user" in OS.get_cmdline_user_args() and "--m16-wardrobe" in OS.get_cmdline_user_args())

static func is_hat(item:Dictionary)->bool:
 return item.get("kind","")=="hat" or item.get("id","") in SUPPORT_HATS

static func storefront(row:Dictionary)->Dictionary:
 if not is_hat(row):return row
 var copy:=row.duplicate(true)
 copy.targets=row.targets.filter(func(id):return id in HAT_WEARERS)
 return copy

static func items()->Array:
 # Reuse the existing hair/accessory price schedule. No changes to base prices
 # of legacy products and no conversion of old ownership into spendable money.
 return [
  {"id":CUFF,"name":"折叶琥珀耳扣","kind":"hair","slot":"head","price":14,"targets":["bigmouth","claude"]},
  {"id":MOTH,"name":"纸鸢夜蛾","kind":"aura","slot":"aura","price":24,"targets":MOTH_TARGETS.duplicate()}]

static func visuals()->Dictionary:
 return {
  CUFF:{"texture":ASSETS+"folded_leaf_cuff.svg","fit":{"bigmouth":{"scale":.28,"offset":[0,0]},"claude":{"scale":.23,"offset":[-13,12]}}},
  MOTH:{"texture":ASSETS+"paper_moth.svg"}}

static func battle_ear_tracks(frames:SpriteFrames)->Dictionary:
 var result:={}
 if frames==null:return result
 for clip in frames.get_animation_names():
  var points:=[]
  for i in frames.get_frame_count(clip):
   var cell:=frames.get_frame_texture(clip,i) as AtlasTexture
   # Never map a portrait or another evolution sheet by coincidental frame number.
   if cell==null or cell.atlas==null or cell.atlas.get_size()!=Vector2(896,512) or cell.region.size!=Vector2(128,128):
    points.clear();break
   var n:=int(cell.region.position.y/128.0)*7+int(cell.region.position.x/128.0)
   if n<0 or n>=BATTLE_EAR.size():
    points.clear();break
   var pos:Vector2=BATTLE_EAR[n]-Vector2(64,64)
   points.append([pos.x,pos.y])
  if not points.is_empty():result[str(clip)]=points
 return result
