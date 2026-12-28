extends RefCounted
## Explicit V2 controlled roster/route availability; actual live native battle
## with the signed queue and genuine recruit, paid stages, hits and motion.
## No fabricated attacks, enemies, winning claims, or HP edits.
const Grid=preload("res://tests/m1_g134_gallery.gd")
const Shop=preload("res://tests/m3_play_gallery.gd")
const Form=preload("res://tests/m8_form_view.gd")
const Camera=preload("res://tests/rework_r2_frame_clock.gd")
const KINDS=["bigmouth","fog","mushroom"]
const ROUTES=[["bigmouth_bump","bigmouth_cover"],["fog_corridor","fog_runner"],["mushroom_burst","mushroom_mat"]]
static func save(t,name_:String)->bool:
 var im:Image=t.root.get_texture().get_image()
 return im!=null and not im.is_empty() and im.save_png(t.report_path.get_base_dir().path_join(name_+".png"))==OK
static func best_cell(m,kind:String,which:int)->int:
 var free:Array=Shop.free_ids(m);var layout:Dictionary=m.m1_layout()
 var lane:int=which%2 if m.state.battle.route.paths.size()>1 else 0
 var best:=INF;var selected:=-1
 # Prefer the actual nearest centerline in the first 240 pixels. Middle
 # positions remain available for other units; no extra hidden free slots.
 for cell:int in free:
  var pad:int=layout.cell_to_pad[cell]
  if not m.placement_error(kind,pad).is_empty():continue
  var foot:Vector2=m.pad_position(pad)
  for off:int in range(48,241,8):
   var p:Vector2=m.enemy_position({"lane":lane,"distance":float(off)})
   var score:float=foot.distance_to(p)+float(off)*.06
   if score<best:best=score;selected=cell
 return selected
static func run(t)->void:
 var m=t.app.model;var app=t.app;var v=app.main_view;var b:Dictionary=m.state.battle
 if DisplayServer.get_name()=="headless" or not m.m12_active() or b.phase!="prep":t.verify(false,"V2 route live native prep required");return
 var side:int=1 if "--check=m12-v2-live-b" in OS.get_cmdline_user_args() else 0
 var ids:Dictionary={};var receipts:Array=[];var initial:=int(b.food)
 b.food=200 # Explicit artificial visual-pressure budget, not normal grain.
 for i in KINDS.size():
  var kind:String=KINDS[i];var route:String=ROUTES[i][side]
  m.chosen_routes[kind]=route
  for tier in [1,2]:
   var cell:=best_cell(m,kind,tier-1)
   if cell<0:t.verify(false,"legal road-adjacent pad "+kind);return
   var uid:int=await Shop.buy(t,kind,cell)
   if uid<0:t.verify(false,"real recruit "+kind);return
   var before:int=b.food
   for j in range(tier):
    var ticket:Array=m.quote(uid)
    if ticket.is_empty() or not m.train(ticket):t.verify(false,"actual quote payment "+kind);return
   var key:=route+":"+str(tier)
   var frames:SpriteFrames=Form.actual_clips(m,key)
   var vs=load("res://tests/m12_form_view.gd")
   var spec:Dictionary=Form.actual_spec(m,key)
   t.verify(vs.is_v2_key(key) and frames!=null and m.tier(uid)==tier and before-b.food==tier*4,key+" approved V2 and paid")
   if frames==null:return
   t.verify(frames.has_animation("idle") and frames.has_animation("attack") and frames.has_animation("hurt") and frames.has_animation("death"),key+" four real animation clips")
   t.verify(not str(spec.get("approved_portrait_sha256","")).is_empty() and FileAccess.get_sha256(str(spec.get("portrait_texture","")))==str(spec.get("approved_portrait_sha256","")),key+" native portrait source SHA")
   ids[uid]={"key":key,"actor":kind,"frames":frames,"tier":tier,"pad":cell}
   receipts.append({"key":key,"uid":uid,"paid":tier*4,"approved_portrait_sha":spec.get("approved_portrait_sha256",""),"pad":cell})
 v.refresh();v.sync_actors();await t.frames(10)
 for uid:int in ids:
  t.verify(is_instance_valid(v.nodes.get(uid)) and v.nodes[uid].sprite.sprite_frames==ids[uid].frames,ids[uid].key+" actual sprite uses new source")
 await RenderingServer.frame_post_draw
 t.verify(save(t,"m12-v2-live-"+str(side)+"-prep"),"native full formation")
 app.paused=false
 await t.click_control(v.start)
 t.verify(b.phase=="battle","start via native button")
 var observed:Dictionary={};var photo:Dictionary={};var first:int=b.tick;var start:=Time.get_ticks_msec()
 while b.phase=="battle" and Time.get_ticks_msec()-start<30000 and b.tick-first<620:
  await t.process_frame
  for uid:int in ids:
   var node=v.nodes.get(uid)
   if not is_instance_valid(node):continue
   if node.sprite.sprite_frames!=ids[uid].frames:
    t.verify(false,ids[uid].key+" changed to other source during battle");return
   var clip:String=str(node.sprite.animation)
   var actual_action:bool=clip in ["attack","aura","skill","m12_bite","m12_paw","m12_bump"]
   if actual_action and node.sprite.frame>=0:
    var row:Dictionary=observed.get(uid,{"clips":{},"samples":[]})
    if row.samples.size()<36:
     var value={"clip":clip,"frame":node.sprite.frame,"tick":int(b.tick)}
     if row.samples.is_empty() or value!=row.samples.back():row.samples.append(value)
    row.clips[clip]=1+int(row.clips.get(clip,0));observed[uid]=row
    if not photo.has(uid):
     await RenderingServer.frame_post_draw
     if not is_instance_valid(node):continue
     var native_clip:String=str(node.sprite.animation)
     if native_clip in ["attack","aura","skill","m12_bite","m12_paw","m12_bump"]:
      var file:String="m12-v2-live-"+ids[uid].key.replace(":","-")+"-t"+str(b.tick)
      if save(t,file):photo[uid]={"key":ids[uid].key,"file":file+".png","clip":native_clip,"frame":node.sprite.frame,"tick":int(b.tick)}
  if photo.size()==ids.size():break
 app.paused=true
 t.verify(not photo.is_empty(),"live native actual action observed (not a static gallery)")
 # In absent natural opportunity don't present an unobserved pose as a hit:
 # actual per-shape action coverage is reported and independently reinspected.
 var absent:Array=[]
 for uid:int in ids:
  if not photo.has(uid):absent.append(ids[uid].key)
 await RenderingServer.frame_post_draw
 t.verify(save(t,"m12-v2-live-"+str(side)+"-end"),"native live battle full image")
 t.opening.m12_v2_live={"scope":"controlled grain+route availability; genuine signed live wave, no injected enemies or damage, not natural win","side":side,"initial_real_grain":initial,"fixture_grain":200,"paid":receipts,"observed":observed,"photos":photo,"unobserved_live_pose":absent,"tick_begin":first,"tick_end":b.tick,"phase":b.phase}
