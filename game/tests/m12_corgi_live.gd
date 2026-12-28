extends RefCounted
## Real mouse input, real C budget, release/contact events, clock and renderer. Not a scripted win.
const Guide=preload("res://tests/m10_guide_probe.gd")
const Crowd=preload("res://tests/m10_spacing_probe.gd")
const Gallery=preload("res://tests/m3_play_gallery.gd")
const Body=preload("res://tests/m12_corgi_view.gd")
static func live_shot(t,actor,name_:String)->Dictionary:
 var image:Image=t.root.get_texture().get_image()
 if image==null or image.is_empty():return {}
 var path:String=t.report_path.get_base_dir().path_join(name_+".png")
 var saved:bool=image.save_png(path)==OK
 return {"file":name_+".png","saved":saved,"tick":int(t.app.model.state.battle.tick),"sprite_anim":str(actor.sprite.animation),"sprite_frame":actor.sprite.frame}
static func run(t)->void:
 var app=t.app;var m=app.model
 if not m.m12_active() or DisplayServer.get_name()=="headless":
  t.verify(false,"needs native M12 normal C launch");return
 if m.state.settings.tutorial and not await Guide.toggle(t,false):return
 var b:Dictionary=m.state.battle;var v=app.main_view;var initial:int=b.food
 for i in b.plots.size():
  if m.mature(i):await t.click_control(v.plot_buttons[i])
 var paid:Array=[];var layout:Dictionary=m.m1_layout()
 # Select by actual wave's first scheduled lane, not by list order of map entrances.
 var queue:Array=m.level().waves[int(b.wave)].spawns
 var lane:int=int(queue.front().get("lane",0)) if not queue.is_empty() else 0
 var aim:Vector2=m.centerline({"lane":lane,"distance":minf(110.,m.path_length(lane)*.20)})
 var cells:Array=Gallery.free_ids(m)
 cells.sort_custom(func(a:int,z:int)->bool:
  return m.pad_position(layout.cell_to_pad[a]).distance_squared_to(aim)<m.pad_position(layout.cell_to_pad[z]).distance_squared_to(aim))
 var actor_id:=-1;var foot:=Vector2.ZERO
 for c:int in cells:
  if not m.placement_error("bigmouth",layout.cell_to_pad[c]).is_empty():continue
  actor_id=await Gallery.buy(t,"bigmouth",c)
  if actor_id<0:return
  foot=m.pad_position(layout.cell_to_pad[c]);paid.append(["bigmouth",c]);break
 if actor_id<0:t.verify(false,"normal-budget legal F1 recruit");return
 for kind:String in ["bell","healer"]:
  var free:Array=Gallery.free_ids(m)
  free.sort_custom(func(a:int,z:int)->bool:
   return m.pad_position(layout.cell_to_pad[a]).distance_squared_to(foot)<m.pad_position(layout.cell_to_pad[z]).distance_squared_to(foot))
  for c:int in free:
   if not m.placement_error(kind,layout.cell_to_pad[c]).is_empty():continue
   if await Gallery.buy(t,kind,c)<0:return
   paid.append([kind,c]);break
 var hero=v.nodes.get(actor_id)
 if not is_instance_valid(hero):t.verify(false,"F1 bought but no actor");return
 var n=hero.get_node_or_null(Body.KEY)
 if not is_instance_valid(n):t.verify(false,"native F1 listener installed");return
 n.observe_actions=true;n.trace.clear()
 var runs:Array=[];var shots:Array=[];var played:bool=false
 for rate:float in [1.,2.,3.]:
  if b.phase!="battle" and played:break
  if not await Crowd.speed(t,rate):return
  var at:int=n.trace.size();var start:=Time.get_ticks_msec();var first:int=b.tick;var food:int=b.food
  if not played:
   app.paused=false;await t.click_control(v.start);played=true
   t.verify(b.phase=="battle","real first wave started")
  var screenshot_for:Dictionary={};var samples:Array=[];var last:=""
  while b.phase=="battle" and Time.get_ticks_msec()-start<28500 and int(b.tick)-first<440:
   await t.process_frame
   if not is_instance_valid(hero) or not is_instance_valid(n):break
   var declarations:=0;var contacts:=0
   for idx in range(at,n.trace.size()):
    if n.trace[idx].kind=="declaration":declarations+=1
    if n.trace[idx].kind=="contact":contacts+=1
   var key:="%s:%d"%[hero.sprite.animation,hero.sprite.frame]
   var k:String=n.animation
   if key!=last and k in ["paw","bite"] and samples.size()<28:
    last=key;samples.append({"pose":k,"frame":key,"tick":b.tick,"at_us":Time.get_ticks_usec()})
    if not screenshot_for.has(k) and hero.sprite.animation in [&"m12_paw",&"m12_bite"] and hero.sprite.frame in [1,2]:
     screenshot_for[k]=true
     var rec:=live_shot(t,hero,"M12-F1-live-%dx-%s-t%d"%[int(rate),k,int(b.tick)])
     if not rec.is_empty():shots.append(rec)
   if declarations>=3 and contacts>=2 and screenshot_for.has("paw") and screenshot_for.has("bite"):break
  var declarations_now:Array=[];var contacts_now:Array=[]
  for row:Dictionary in n.trace.slice(at):
   if row.kind=="declaration":declarations_now.append(row)
   elif row.kind=="contact":contacts_now.append(row)
  var gaps:Array=[]
  for j in range(1,declarations_now.size()):
   gaps.append({"ticks":int(declarations_now[j].tick)-int(declarations_now[j-1].tick),"wall_ms":(int(declarations_now[j].at_us)-int(declarations_now[j-1].at_us))/1000.0})
  runs.append({"rate":rate,"start_tick":first,"end_tick":b.tick,"grain_start":food,"grain_end":b.food,"casts":declarations_now,"hits":contacts_now,"consecutive_gaps":gaps,"raster_samples":samples,"observed_actions":screenshot_for})
  t.verify(declarations_now.size()>=2 and contacts_now.size()>=1,"genuine C casts and damage at %.1fx"%rate)
  t.verify(screenshot_for.has("paw") and screenshot_for.has("bite"),"both F1 physical clips at actual %.1fx"%rate)
 n.observe_actions=false
 var keys:Dictionary={};var ok:=true;var hit_hp:=0
 for r:Dictionary in n.trace:
  if r.kind=="declaration":
   if keys.has(r.key):ok=false
   keys[r.key]=true
  elif r.kind=="contact":hit_hp+=int(r.loss)
 t.verify(ok and hit_hp>0 and runs.size()==3,"deduplicated actual hits across three player-operated speeds")
 t.opening.m12_corgi_live={"candidate":b.level,"scope":"normal C roster, no injected food or enemy, actual start/speed buttons, first wave window; not a final victory or balance check","opening_grain":initial,"formation":paid,"selected_lane":lane,"guard_id":actor_id,"end_hp":b.hp,"damage_hp_observed":hit_hp,"runs":runs,"event_tape":n.trace,"effect_counts":n.stats.duplicate(true),"shots":shots,"phase":b.phase}
 app.paused=true
