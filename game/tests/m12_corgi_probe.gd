extends RefCounted
## Opt-in native integration inspection. Controls a real trial roster and real wardrobe service.
## The event replay section tests presentation and idempotence only; not an organic combat win.
const Art=preload("res://tests/m12_corgi_library.gd")
const Body=preload("res://tests/m12_corgi_view.gd")
const Cells=preload("res://tests/m3_play_gallery.gd")
static func run(t)->void:
 var app=t.app;var m=app.model;var b:Dictionary=m.state.battle
 if not m.m12_active() or not app.art is Art or b.phase!="prep":
  t.verify(false,"F1 requires fresh isolated M12 prep with art projection");return
 var report:Dictionary={"scope":"M12 native asset + controlled committed event replay; no victory or live balance assertion","skins":{},"actions":{}}
 for cx:String in ["battle","life"]:
  for skin:String in ["default","bigmouth_garden"]:
   var frames:SpriteFrames=app.cosmetic_visuals.frames("bigmouth",cx,{"skin":skin})
   var key:=cx+"/"+skin
   var expected:=Art.frame_set(cx,skin)
   t.verify(expected!=null and frames==expected,"wardrobe uses F1 clips "+key)
   if expected==null:return
   var tex:AtlasTexture=expected.get_frame_texture("idle",0) as AtlasTexture
   if tex==null:t.verify(false,"atlas frame missing "+key);return
   report.skins[key]={"frames":expected.get_animation_names().size(),"atlas":str(tex.atlas.get_size())}
   var poses:Dictionary=app.cosmetic_visuals.extra_poses.get("bigmouth/"+skin+"/"+cx,{})
   for clip in expected.get_animation_names():
    t.verify(poses.get(str(clip),{}).size()==expected.get_frame_count(clip),"all "+key+" "+str(clip)+" head positions")
 var made:Dictionary={}
 var cells:Array=Cells.free_ids(m)
 var middle:Vector2=app.main_view.board.size*Vector2(.48,.57)
 cells.sort_custom(func(a:int,z:int)->bool:
  return m.pad_position(m.m1_layout().cell_to_pad[a]).distance_squared_to(middle)<m.pad_position(m.m1_layout().cell_to_pad[z]).distance_squared_to(middle))
 for cell:int in cells:
  if m.place("bigmouth",m.m1_layout().cell_to_pad[cell]):
   made=b.guardians.back();break
 if made.is_empty():t.verify(false,"normally bought F1 E0");return
 app.refresh_active_views();await t.frames(5)
 var actor=app.main_view.nodes.get(made.id)
 if not is_instance_valid(actor):t.verify(false,"native roster made body");return
 var node=actor.get_node_or_null(Body.KEY)
 if not is_instance_valid(node):t.verify(false,"native synced living F1");return
 t.verify(actor.sprite.sprite_frames==Art.frame_set("battle"),"native E0 genuine F1 body")
 t.verify(app.art.card_portrait("bigmouth")==app.art.portrait("bigmouth"),"recruit/guard card direct F1 master")
 await t.shot("M12-F1-E0-prep")
 var hp:int=made.hp;var food:int=b.food;var foot:Vector2=actor.position
 # Explicit artificial timestamps, not an attack simulation. Capture posture at real display scale.
 app.paused=false;actor.presentation_awake=true;actor.combat_speed=1.
 for n in 2:
  var ev:Dictionary={"kind":"s5_guard_action","action":"attack","from":made.id,"to":-1,"wave":0,"tick":100+n*21}
  app.paused=false;actor.presentation_awake=true;actor.combat_speed=1.
  Body.native(app,ev);Body.native(app,ev)
  Body.native(app,{"kind":"hit","from":made.id,"to":-1,"t10_receipt":{"hp":1,"shield":0,"leg":"","guardian_target":false}})
  node._process(.016)
  var k:="bite" if n==0 else "paw"
  t.verify(node.stats[k]==1 and node.animation==k,"committed "+k+" only once")
  t.verify(actor.sprite.animation==StringName("m12_"+k),"different F1 physical pose "+k)
  app.paused=true
  await t.shot("M12-F1-"+k)
  app.paused=false;actor.presentation_awake=true;actor.combat_speed=1.
  node._process(.34)
 var stamp:=str(b.get("tick",0))+":"+str(made.hp)+":"+str(b.food)
 Body.route(app,{"kind":"charge","route":"bigmouth_bump","id":made.id,"target":101,"point":foot,"amount":1,"seq":1})
 t.verify(node.charged and node.stats.bump==0,"charge retained without back target")
 Body.route(app,{"kind":"bump","route":"bigmouth_bump","id":made.id,"target":101,"point":foot+Vector2(40,0),"amount":6,"seq":2})
 t.verify(not node.charged and node.stats.bump==1 and node.stats.actual_push==0,"only confirmed extra damage consumes charge; no push claimed")
 node._process(.06);app.paused=true;await t.shot("M12-F1-bump");app.paused=false
 node._process(.40)
 # Existing SKU, actual shop dressing code. Preview only; no purchase or wallet change.
 var work:=AnimatedSprite2D.new();work.name="M12WardrobeProbe";actor.add_child(work);work.position=Vector2(60,-50);work.z_index=10;work.scale=Vector2.ONE*.75
 for skin in ["default","bigmouth_garden"]:
  for cx in ["life","battle"]:
   work.sprite_frames=Art.frame_set(cx,skin);work.play("idle")
   app.cosmetic_visuals.apply(work,"bigmouth",cx,{"skin":skin,"head":"night_cap","color":"bigmouth_palette"},false)
   var rig=work.get_meta("cosmetic_rig",null)
   t.verify(is_instance_valid(rig) and rig.head!=null and rig.head.visible and rig.head.texture!=null,"real night cap fitted "+skin+"/"+cx)
   t.verify(work.material!=null and is_instance_valid(rig) and rig.missing.is_empty(),"real tint and pose "+skin+"/"+cx)
   if skin=="bigmouth_garden" and cx=="life":await t.shot("M12-F1-patrol-cap")
 work.queue_free()
 t.verify(made.hp==hp and int(b.food)==food and actor.position==foot and stamp==str(b.get("tick",0))+":"+str(made.hp)+":"+str(b.food),"no presentation replay changed HP/grain/tick/foot")
 var sample:Dictionary=made.duplicate(true)
 sample.buff_until=0;sample.attack_slow_until=0
 var normal:int=m.effective_interval(sample)
 sample.buff_until=int(b.tick)+60;sample.buff_multiplier=.80
 var tempo:int=m.effective_interval(sample)
 sample.buff_until=0;sample.attack_slow_until=int(b.tick)+60
 var slow:int=m.effective_interval(sample)
 t.verify(tempo<=normal and normal<=slow and normal>0,"native model interval uses buff/slow; display never schedules it")
 if normal==21:t.verify(tempo==17,"actual 21-tick arm with bell 17")
 var timing:Dictionary={}
 for pace:int in [1,2,3]:
  timing[str(pace)]={"normal_wall_s":normal*float(m.STEP)/pace,"bell_wall_s":tempo*float(m.STEP)/pace,"clip_wall_s":Body.NORMAL_SECONDS/pace}
 report.actions=node.stats.duplicate(true);report.interval={"actual_model_base_ticks":normal,"actual_model_bell_ticks":tempo,"actual_model_slow_ticks":slow,"speed_views":timing}
 report.original_cadence="Values above run through real effective_interval, with status inputs on a read-only copy. Not evidence of a natural bell proc."
 report.cross_mode=await check_modes(t,app)
 t.observations.append(report)

static func check_modes(t,app)->Dictionary:
 var project:Dictionary={"scope":"real isolated shop/pet/garden native mode visit; draft try-on only","screens":{}}
 var m=app.model
 var initial_coins:int=m.state.profile.coins
 var old_selected:String=str(m.state.camp.selected_companion_id)
 var original_outfit:Dictionary=m.cosmetic_shop.outfit(m.state.profile,"bigmouth").duplicate(true)
 m.camp_goals.select_actor("bigmouth")
 await app.open_shop()
 await t.frames(4)
 var shop=app.shop_view
 if is_instance_valid(shop) and app.shop_open():
  var outfit:Dictionary=shop.draft()
  outfit.skin="bigmouth_garden";outfit.head="night_cap";outfit.color="bigmouth_palette"
  shop.refresh();shop.show_action("walk")
  await t.frames(3)
  var sprite:AnimatedSprite2D=shop.preview_actor_sprite()
  var rig=sprite.get_meta("cosmetic_rig",null) if is_instance_valid(sprite) else null
  var match_skin:bool=is_instance_valid(sprite) and sprite.sprite_frames==Art.frame_set("life","bigmouth_garden")
  t.verify(shop.target=="bigmouth" and match_skin,"actual shop window fits isolated F1 patrol")
  var owner_name:String=shop.targets.get_item_text(shop.targets.selected)
  t.verify(owner_name==Art.DISPLAY,"real selected shop target names F1, not historical bigmouth")
  t.verify(is_instance_valid(rig) and rig.head.visible and sprite.material!=null,"actual shop tint and night cap without purchase")
  project.screens.shop={"target_label":owner_name,"frame":str(sprite.animation) if is_instance_valid(sprite) else "","skin_ok":match_skin}
  await t.shot("M12-F1-cross-shop")
 else:t.verify(false,"actual isolated main wardrobe opened")
 app.close_modal();await t.frames(4)
 for mode:String in ["garden","pet"]:
  app.switch_mode(mode)
  await t.frames(8)
  var sprite:AnimatedSprite2D=app.desktop_view.sprite
  var same:bool=is_instance_valid(sprite) and sprite.sprite_frames==Art.frame_set("life",str(original_outfit.get("skin","default")))
  t.verify(m.state.mode==mode and m.state.camp.selected_companion_id=="bigmouth" and same,"real "+mode+" window draws F1 body")
  var img:Image=app.companion_window.get_texture().get_image()
  var file_name:String="M12-F1-cross-"+mode+".png"
  var saved:bool=img!=null and not img.is_empty() and img.save_png(t.report_path.get_base_dir().path_join(file_name))==OK
  t.verify(saved,"native "+mode+" viewport screenshot")
  project.screens[mode]={"same_art":same,"size":[img.get_width(),img.get_height()] if img!=null else [],"file":file_name,"pose":str(sprite.animation) if is_instance_valid(sprite) else ""}
 app.switch_mode("main");await t.frames(4)
 if old_selected!="bigmouth":m.camp_goals.select_actor(old_selected)
 t.verify(int(m.state.profile.coins)==initial_coins and m.cosmetic_shop.outfit(m.state.profile,"bigmouth")==original_outfit,"try-on and mode visit did not purchase/equip")
 return project
