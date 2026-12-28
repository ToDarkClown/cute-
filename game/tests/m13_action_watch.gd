extends RefCounted
## Test-only native raster observer and small public-model-input policy. Does not
## set grain, cards, HP, enemies, ticks, target, cooldown, chosen_routes or pose.
const MOTION_CHILD:="M12F1Motion" # Stable adapter name on the actual rendered guardian; do not load a second actor class.
const Form=preload("res://tests/m8_form_view.gd")
const V2=preload("res://tests/m12_form_view.gd")
const Farm=preload("res://tests/m32_test_policy.gd")
const Policy=preload("res://tests/m45_roster_trial.gd")
const Raid=preload("res://scripts/garden_guard/s7_counterraid.gd")
const ROLES={"bigmouth_bump":"bigmouth","bigmouth_cover":"bigmouth","fog_corridor":"fog","fog_runner":"fog","mushroom_burst":"mushroom","mushroom_mat":"mushroom"}
var recent:Dictionary={}
var last_hp:Dictionary={}
var last_bump:Dictionary={}
var known:Dictionary={}
var opportunities:Dictionary={}
var seen:Dictionary={}
var saved:int=0

func hit_event(uid:int,k:String,w:int,tick:int)->void:
 var id:="%d/%s"%[uid,k]
 recent[id]=[w,tick]
 opportunities[k]=int(opportunities.get(k,0))+1

func valid_recent(uid:int,k:String,w:int,tick:int)->bool:
 var a:Array=recent.get("%d/%s"%[uid,k],[])
 return a.size()==2 and int(a[0])==w and tick>=int(a[1]) and tick-int(a[1])<=14

func observe(t)->void:
 var m=t.app.model;var b:Dictionary=m.state.battle;var v=t.app.main_view
 for g:Dictionary in b.guardians:
  var uid:int=g.id;var route:String=str(m.chosen_routes.get(g.actor,""))
  var stage:int=m.tier(uid);var key:="%s:%d"%[route,stage]
  if stage<=0 or not ROLES.has(route) or not V2.is_v2_key(key):continue
  var prior:int=last_hp.get(uid,-1);var hp:int=int(g.hp)
  if prior>0 and hp==0:hit_event(uid,"down",int(b.wave),int(b.tick))
  elif prior==0 and hp>0:hit_event(uid,"recover",int(b.wave),int(b.tick))
  elif prior>hp and hp>0:hit_event(uid,"hurt",int(b.wave),int(b.tick))
  last_hp[uid]=hp
  var actor=v.nodes.get(uid)
  if not is_instance_valid(actor) or not actor.is_visible_in_tree():continue
  var sprite=actor.sprite
  var frame_set:SpriteFrames=Form.actual_clips(m,key)
  if frame_set==null or sprite.sprite_frames!=frame_set:continue
  var pose:String=str(sprite.animation)
  var node=actor.get_node_or_null(MOTION_CHILD) if g.actor=="bigmouth" else null
  if node!=null:
   var bump:int=int(node.stats.get("bump",0))
   if bump>int(last_bump.get(uid,0)):hit_event(uid,"counter",int(b.wave),int(b.tick))
   last_bump[uid]=bump
  known[key]=true
  var matches={"hurt":"hurt","death":"down","recover":"recover","m12_bump":"counter"}
  if not matches.has(pose):continue
  var intent:String=matches[pose]
  var sig:String=key+"/"+intent
  if seen.has(sig) or not valid_recent(uid,intent,int(b.wave),int(b.tick)):continue
  if not frame_set.has_animation(pose) or sprite.frame<0 or frame_set.get_frame_texture(pose,sprite.frame)==null:continue
  # Called directly after frame_post_draw; match the actual raster, not an aspirational event.
  var im:Image=t.root.get_texture().get_image()
  if im==null or im.is_empty():continue
  var fn:String="natural-%s-%s-u%d-w%d-t%d.png"%[key.replace(":","-"),intent,uid,int(b.wave)+1,int(b.tick)]
  if im.save_png(t.report_path.get_base_dir().path_join(fn))!=OK:continue
  seen[sig]={"file":fn,"unit_id":uid,"route":route,"stage":stage,"wave":int(b.wave)+1,"tick":int(b.tick),"hp":hp,"before_hp":prior,"event":intent,"clip":pose,"frame":sprite.frame,"model_event_at":recent["%d/%s"%[uid,intent]].duplicate()}
  saved+=1

func play(t)->void:
 var app=t.app;var m=app.model;var v=app.main_view
 var route:=OS.get_environment("M13_QA_ROUTE");var seconds:=80;var max_waves:=4
 if route=="":route="bigmouth_bump"
 if OS.get_environment("M13_QA_SECONDS").is_valid_int():seconds=clampi(OS.get_environment("M13_QA_SECONDS").to_int(),8,160)
 for a:String in OS.get_cmdline_user_args():
  if a.begins_with("--focus="):route=a.trim_prefix("--focus=")
  if a.begins_with("--observe-seconds="):seconds=clampi(a.trim_prefix("--observe-seconds=").to_int(),8,160)
 if not ROLES.has(route) or DisplayServer.get_name()=="headless":t.verify(false,"signed native visual application required");return
 var role:String=ROLES[route];var decisions:Array=[];var paid:Array=[];var b:Dictionary=m.state.battle
 var ctx={"scope":"natural normal C grant-free legal policy; rendered witnesses are not project-owner play","route":route,"target_actor":role,"opening_food":b.food,"known_evolved_sprites":known,"opportunities_by_render_sample":opportunities,"screenshots":seen,"decisions":decisions,"purchases":paid,"unobserved":[]}
 var started:=Time.get_ticks_msec()
 # Disarm tutorial tips via normal isolated test setting; the production save is untouched.
 m.state.settings.tutorial=false
 # Use the actual player control. Do not load the old M10 native QA scene.
 for i in range(5):
  if is_equal_approx(float(app.speed),3.0):break
  await t.click_control(v.speed_button)
  await t.frames(2)
 t.verify(is_equal_approx(float(app.speed),3.0),"player speed control selected 3x")
 while Time.get_ticks_msec()-started<seconds*1000:
  b=m.state.battle
  if int(b.wave)>=max_waves or str(b.phase) in ["defeat","victory"]:break
  if b.phase=="prep":
   if Raid.awaiting(b):Raid.choose(m,"north");Raid.arrive(m)
   if b.phase!="prep":continue
   var actions:Array=[];Farm.tend(m,int(b.wave),"forward",actions)
   for g:Dictionary in b.guardians:
    if g.actor!=role or g.hp<=0:continue
    var q:Array=m.quote(g.id);var before:int=b.food
    if q.size()>0 and m.train(q):
     paid.append({"wave":int(b.wave)+1,"uid":g.id,"route":str(m.chosen_routes.get(g.actor,"")),"tier":m.tier(g.id),"actual_cost":before-int(b.food)})
     t.verify(before-int(b.food)==4,"real per-instance evolution charge")
   var order:Array=[role,"bigmouth","longneck","healer"]
   if role=="bigmouth":order=["bigmouth","longneck","healer","bigmouth"]
   for i:int in order.size():
    var a:String=order[i]
    if not m.can_recruit(a) or int(m.definition(a).cost)>b.food:continue
    if b.guardians.size()>=1 and not b.guardians.filter(func(u):return u.actor==a and u.hp>0).is_empty():continue
    var pos:Dictionary=Policy._score_pad_v4(m,a,"forward",int(b.wave))
    var pad:int=int(pos.get("pid",-1))
    if pad>=0 and m.placement_error(a,pad)=="" and m.place(a,pad):actions.append(["place",a,pad])
   decisions.append({"wave":int(b.wave)+1,"prep_actions":actions,"food_after":int(b.food)})
   v.refresh();v.sync_actors();app.paused=false
   if not m.start_wave():break
   v.refresh()
  elif b.phase=="reward":
   var opts:Array=m.current_route_options().duplicate()
   var allowed:Array=[route]
   # Prefer the requested direction, then the other genuine direction of that
   # partner. Never force an offer or claim a fallback as the preferred route.
   for peer:String in ROLES:
    if peer!=route and ROLES[peer]==role:allowed.append(peer)
   decisions.append({"wave":int(b.wave)+1,"offered":opts,"cards":Policy._choose_cards_v4(t,m,allowed,[role],true)})
   v.refresh()
  elif b.phase=="goal":
   m.complete_goal()
   if b.phase=="goal":break
   v.refresh()
  await RenderingServer.frame_post_draw
  observe(t)
 var wanted:Array=["counter","down","recover"] if role=="bigmouth" else ["hurt","down"]
 if route=="bigmouth_cover":
  wanted=["down","recover"];ctx.counter_note="替身路线不授反撞；不为凑截图注入反撞"
 for stage in [1,2]:
  for event:String in wanted:
   var label:="%s:%d/%s"%[route,stage,event]
   if not seen.has(label):ctx.unobserved.append(label)
 ctx.final_phase=m.state.battle.phase;ctx.final_wave=int(m.state.battle.wave)+1
 ctx.end_food=m.state.battle.food;ctx.warehouse=m.state.battle.hp;ctx.elapsed_ms=Time.get_ticks_msec()-started;ctx.raster_count=saved
 ctx.end_screenshot="m13-natural-context-"+route+"-"+str(ctx.final_phase)+".png"
 await t.shot(str(ctx.end_screenshot).trim_suffix(".png")) # Context only, not pose evidence.
 t.opening.m13_natural_actions=ctx
static func run(t)->void:
 var watcher=new();await watcher.play(t)
