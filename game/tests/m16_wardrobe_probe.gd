extends SceneTree
## Standalone isolated M16 model+real pose probe. No profile read/write, no main scene.
const Stock = preload("res://scripts/garden_guard/s5_cosmetics.gd")
const View = preload("res://scripts/garden_guard/s5_cosmetic_visuals.gd")
const BodyArt = preload("res://tests/m12_corgi_library.gd")
var fails:Array=[]
var checks:=0
func ck(value:bool,label:String)->void:
 checks+=1
 if not value:fails.append(label)
func _initialize()->void:
 call_deferred("_verify")
func _verify()->void:
 if not ("--test-user" in OS.get_cmdline_user_args()) or not Stock.Wardrobe16.active():
  push_error("Isolated --test-user and --m16-wardrobe are required");quit(2);return
 var shop:=Stock.new()
 var before:={"coins":0,"unlocked":shop.guardians.duplicate()}
 Stock.install(before);Stock.Wallet.initialize(before,true)
 var hat_ids:Dictionary={}
 for id:String in shop.archive_targets:
  hat_ids[id]=true
  var row:Dictionary=shop.by_id[id]
  var archived:Array=shop.archive_targets[id]
  for who:String in archived:
   var p:Dictionary=before.duplicate(true)
   p.cosmetics.owned.append(id);p.cosmetics.equipped[who]={"head":id}
   var same:bool=who in Stock.Wardrobe16.HAT_WEARERS
   ck(shop.validate(p)=="",id+"/"+who+":legacy-profile")
   ck((who in row.targets)==same,id+"/"+who+":offered")
   ck((shop.outfit(p,who).get("head","")==id)==same,id+"/"+who+":shown")
   var coins:int=p.coins
   shop.migrate_fieldwear(p)
   ck(p.cosmetics.owned==[id] and p.cosmetics.equipped[who].head==id,id+"/"+who+":preserved")
   ck(shop.apply_outfit(p,who,{"head":id}).is_empty()==same,id+"/"+who+":wearable")
   ck(coins==p.coins,id+"/"+who+":wallet-intact")
  if row.targets.is_empty():
   ck(not row in shop.items,id+":withdrawn-not-stock")
   var p:Dictionary=before.duplicate(true);var snap:Dictionary=p.duplicate(true)
   ck(not shop.purchase(p,id).is_empty() and p==snap,id+":withdrawn-no-charge")
  else:ck(row in shop.items,id+":retained-stock")
 ck(hat_ids.size()==29,"29 real hat SKUs incl four mislabelled support hats")
 var fixture:Dictionary=before.duplicate(true)
 # One opening budget cannot buy every item; fund and compare only this synthetic ledger.
 Stock.Wallet.credit(fixture,100000,"legacy","m16-fixture-funds")
 for id:String in [Stock.Wardrobe16.CUFF,Stock.Wardrobe16.MOTH]:
  var row:Dictionary=shop.by_id[id];var prev:int=fixture.coins
  ck(shop.purchase(fixture,id)=="",id+":purchase")
  ck(fixture.coins==prev-int(row.price),id+":price")
  for who:String in row.targets:
   ck(shop.apply_outfit(fixture,who,{row.slot:id})=="",id+"/"+who+":equip")
  var after:int=fixture.coins;ck(not shop.purchase(fixture,id).is_empty() and after==fixture.coins,id+":duplicate")
 var art:=BodyArt.new();var vis:=View.new(art);art.install_wardrobe(vis)
 var bucket:=Node2D.new();root.add_child(bucket)
 var sprite:=AnimatedSprite2D.new();bucket.add_child(sprite)
 var matrix:Array=[]
 for who:String in shop.targets:
  var line:={"actor":who,"hats":[],"pins":[],"auras":[]}
  for row:Dictionary in shop.items:
   if who not in row.targets:continue
   if Stock.Wardrobe16.is_hat(row):line.hats.append(row.id)
   elif row.slot=="head":line.pins.append(row.id)
   elif row.slot=="aura":line.auras.append(row.id)
  matrix.append(line);ck(line.hats.is_empty()==(who not in ["longneck","fog"]),who+":matrix")
 # Use the installed artwork and actual frame events, not just a dictionary of anchors.
 for context:String in ["battle","life"]:
  for skin:String in ["default","bigmouth_garden"]:
   var fit:Dictionary={"head":Stock.Wardrobe16.CUFF}
   if skin!="default":fit.skin=skin
   sprite.sprite_frames=vis.frames("bigmouth",context,fit)
   sprite.flip_h=false;vis.apply(sprite,"bigmouth",context,fit,true)
   var rig:Node2D=sprite.get_meta("cosmetic_rig")
   var key:="bigmouth/"+skin+"/"+context
   var pos:Dictionary=vis.extra_poses[key]
   for clip:String in (["idle","attack","hurt","death"] if context=="battle" else ["idle","walk","eat","held","sleep_loop","wake","play"]):
    ck(sprite.sprite_frames.has_animation(clip),context+"/"+clip+":clip")
    if not sprite.sprite_frames.has_animation(clip):continue
    sprite.play(clip);sprite.pause()
    for i in sprite.sprite_frames.get_frame_count(clip):
     sprite.frame=i
     var tex:=sprite.sprite_frames.get_frame_texture(clip,i) as AtlasTexture
     if tex==null:ck(false,"missing real frame");continue
     var point:=Vector2.ZERO
     if context=="battle":
      var index:=int(tex.region.position.y/128.)*7+int(tex.region.position.x/128.)
      point=Stock.Wardrobe16.BATTLE_EAR[index]-Vector2(64,64)
     else:
      var sample:Dictionary=pos.get(clip,{}).get(str(i),{})
      var a:Variant=sample.get("ear_root",sample.get("head",{}).get("position",null))
      if a is Dictionary:a=a.get("position",null)
      if a is Vector2:point=a
      elif a is Array and a.size()==2:point=Vector2(a[0],a[1])
      else:ck(false,context+"/"+clip+":no ear");continue
     point*=tex.get_width()/128.
     for flip in [false,true]:
      sprite.flip_h=flip;rig.sync_pose()
      var want:=point*Vector2(-1. if flip else 1.,1.)
      ck(rig.head.texture!=null and rig.head.visible and rig.head.position.distance_to(want)<.26,"%s/%s/%s/%d/%s"%[context,skin,clip,i,flip])
   # An old raw fitting draft must not bypass the transaction/receipt policy.
   vis.apply(sprite,"bigmouth",context,{"head":"straw_hat"},true)
   ck(rig.head.texture==null,"direct retired preview")
 bucket.free()
 var filename:="user://m16_wardrobe_probe.json"
 var f:=FileAccess.open(filename,FileAccess.WRITE)
 if f!=null:f.store_string(JSON.stringify({"checks":checks,"failures":fails,"matrix":matrix},"  "));f.close()
 print("M16_WARDROBE checks=",checks," failures=",fails," actors=",matrix.size()," receipt=",filename)
 quit(1 if not fails.is_empty() else 0)
