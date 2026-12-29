extends Node2D

## F1 body presentation only. This file never writes simulation data or calls attack/heal/push.
const Art=preload("res://scripts/garden_guard/m14/generated/core/m12_corgi_library.gd")
const KEY:="M12F1Motion"
const NORMAL_SECONDS:=.32
const PIVOT:=54.
static var voices:Dictionary={}
static var sfx_last:Dictionary={}
var body
var model
var guard_id:=-1
var stage:=0
var app_ref
var skin:="default"
var animation:=""
var age:=0.
var span:=0.
var strike_draw:=-1 # Engine render serial at first submitted contact pose (not physics/sim frames).
var parity:=0
# Filled only by an explicitly attached native QA observer; absent during ordinary play.
var observe_actions:=false
var trace:Array=[]
var pending_cast:=""
var pending_hit:=false
var last_cast:=""
var last_receipt:=-1
var prior_hp:=-1
var last_face:=1.
var episode:Dictionary={}
var charged:=false
var medicinal:=false
var effects:Array[Dictionary]=[]
var pending_push:Dictionary={}
var body_anchor:=Vector2.ZERO
var last_shift:=Vector2.ZERO
var audio_player:AudioStreamPlayer
var stats:Dictionary={"bite":0,"paw":0,"bump":0,"actual_push":0,"charge":0,"hurt":0,"restore":0,"sfx_bite":0,"sfx_paw":0}
static func sync(view,m,g:Dictionary,tier:int)->void:
 if g.get("actor","")!="bigmouth" or not m.has_method("m12_active") or not m.m12_active():return
 var node=view.get_node_or_null(KEY)
 if node==null:
  node=new();node.name=KEY;node.body=view;node.model=m;node.guard_id=int(g.id);node.process_priority=12;node.z_index=3
  view.add_child(node)
 node.stage=tier
 if not is_same(node.episode,m.state.battle):
  view.sprite.offset-=node.last_shift
  node.episode=m.state.battle;node.parity=0;node.last_cast="";node.last_receipt=-1;node.pending_cast="";node.pending_hit=false
  node.effects.clear();node.pending_push.clear();node.animation="";node.last_shift=Vector2.ZERO;node.prior_hp=-1;node.charged=false
 var outfit:Dictionary=view.applied_outfit
 node.skin=str(outfit.get("skin","default"))
 if tier==0:
  var f:=Art.frame_set("battle",node.skin)
  if f!=null and view.sprite.sprite_frames!=f:
   view.sprite.sprite_frames=f;view.current_pose="";view.idle_head_offset=INF;view.render_guard()
  view.foot_offset=PIVOT
  if view.sprite.material is ShaderMaterial and view.sprite.material.shader!=null and view.sprite.material.shader.resource_path.ends_with("s7_character_finish.gdshader"):
   view.sprite.material=null
 if view.guard_animation!=null:
  view.guard_animation.profile.windup=.14
  view.guard_animation.profile.release_hold=.05
  view.guard_animation.profile.recovery=.13
 if int(g.hp)<=0 and node.prior_hp>0:
  node.pending_cast="";node.pending_hit=false;node.play_pose("down",.32)
 elif node.prior_hp==0 and int(g.hp)>0:
  node.stats.restore+=1;node.play_pose("restore",.33)
 elif int(g.hp)>0 and node.prior_hp>int(g.hp) and node.animation not in ["bump","bite","paw"]:
  node.stats.hurt+=1;node.play_pose("hurt",.17)
 node.prior_hp=int(g.hp)
 if m.state.battle.phase!="battle":
  if node.charged:node.charged=false;node.queue_redraw()
  node.pending_push.clear()
 # Windup follows the actual target/cooldown above (including bell/ailments); no hard-coded 21-tick clock.
 if g.hp>0 and view.guard_animation!=null and view.guard_animation.state==&"attack_windup" and node.animation=="":
  node.set_process(true)

static func find_node(app,id:int):
 if id<0 or not is_instance_valid(app.main_view):return null
 var actor=app.main_view.nodes.get(id)
 if not is_instance_valid(actor) or not actor.has_method("render_guard") or str(actor.actor)!="bigmouth":return null
 var n=actor.get_node_or_null(KEY)
 if n==null:
  var g:Dictionary=app.model.unit(id)
  if not g.is_empty():sync(actor,app.model,g,int(app.model.tier(id)));n=actor.get_node_or_null(KEY)
 if n!=null:n.app_ref=app
 return n

static func native(app,e:Dictionary)->void:
 if not app.model.has_method("m12_active") or not app.model.m12_active():return
 var k:String=str(e.get("kind",""))
 if k!="s5_guard_action" and k!="hit":return
 var n=find_node(app,int(e.get("from",-1)))
 if n==null:return
 var b:Dictionary=app.model.state.battle
 if k=="s5_guard_action" and e.get("action","")=="attack" and not bool(e.get("m11_follow_action",false)):
  var key:="%s:%s:%s"%[b.level,e.get("wave",b.wave),e.get("tick",b.tick)]
  if n.last_cast==key:return
  n.last_cast=key;n.pending_cast=key;n.set_process(true)
  if n.observe_actions and n.trace.size()<180:
   var g:Dictionary=app.model.unit(int(e.get("from",-1)))
   n.trace.append({"kind":"declaration","wave":int(e.get("wave",b.wave)),"tick":int(e.get("tick",b.tick)),
    "at_us":Time.get_ticks_usec(),"to":int(e.get("to",-1)),"rate":float(app.speed),"interval":int(app.model.effective_interval(g)),
    "hp":int(g.hp),"food":int(b.food),"buff":int(g.get("buff_until",0))>int(b.tick),"key":key})
 elif k=="hit":
  var r:Dictionary=e.get("t10_receipt",{})
  if r.is_empty() or r.get("guardian_target",false) or str(r.get("leg",""))!="" or maxf(float(r.get("hp",0)),float(r.get("shield",0)))<=0:return
  n.pending_hit=true;n.set_process(true)
  if n.observe_actions and n.trace.size()<180:
   n.trace.append({"kind":"contact","tick":int(e.get("tick",b.tick)),"at_us":Time.get_ticks_usec(),"to":int(e.get("to",-1)),
    "loss":int(r.get("hp",0)),"shield_loss":int(r.get("shield",0)),"rate":float(app.speed)})

static func route(app,e:Dictionary)->void:
 if not app.model.has_method("m12_active") or not app.model.m12_active() or str(e.get("route",""))!="bigmouth_bump":return
 var k:String=str(e.get("kind",""))
 if k not in ["bump","push","charge"]:return
 var n=find_node(app,int(e.get("id",-1)))
 if n==null or float(e.get("amount",0.))<=0:return
 var seq:int=int(e.get("seq",-1))
 if seq>=0 and seq<=n.last_receipt:return
 n.last_receipt=seq
 var pos:Vector2=e.get("point",n.body.position)
 var p:=pos-Vector2(n.body.position)-Vector2(0,12)
 if k=="charge":
  n.charged=true;n.stats.charge+=1
  n.medicinal=int(e.get("target",-1))!=int(e.id)
  n.ink("heal_charge" if n.medicinal else "charge",Vector2(0,-28),.37);return
 if k=="bump":
  n.pending_cast="";n.pending_hit=false;n.charged=false;n.stats.bump+=1
  n.play_pose("bump",.34);n.ink("bump",p,.28);return
 # A scheduled push is not yet movement. Validate enemy identity, due tick and real reduction.
 var b:Dictionary=app.model.state.battle
 for enemy:Dictionary in b.enemies:
  if int(enemy.id)!=int(e.get("target",-1)) or int(enemy.get("push_at",-1))<0:continue
  n.pending_push={"target":enemy,"due":int(enemy.push_at),"before":float(enemy.distance),"pixels":float(enemy.push_distance),"wave":int(b.wave)}
  n.set_process(true);break

func ink(k:String,where:Vector2,seconds:float)->void:
 effects.append({"k":k,"p":where,"t":0.,"d":seconds,"draw":-1})
 set_process(true);queue_redraw()
func play_pose(k:String,seconds:float)->void:
 animation=k;span=seconds;age=0.;strike_draw=-1;last_face=1. if body.guard_faces_right else -1.
 set_process(true)
func set_frame(clip:String,index:int)->void:
 var sprite:AnimatedSprite2D=body.sprite
 var f:=sprite.sprite_frames
 if f==null or not f.has_animation(clip):return
 if sprite.animation!=StringName(clip):
  sprite.animation=StringName(clip)
  if body.has_meta("m12_v2_body"):body.apply_guard_facing()
 if sprite.is_playing():sprite.pause()
 var idx:=clampi(index,0,f.get_frame_count(clip)-1)
 if sprite.frame!=idx:sprite.set_frame_and_progress(idx,0.)
func _ready()->void:set_process(false)
func _process(dt:float)->void:
 if not is_instance_valid(body) or model==null:return
 var b:Dictionary=model.state.battle
 if not is_same(episode,b):effects.clear();pending_push.clear();set_process(false);queue_redraw();return
 if not body.presentation_awake or body.combat_speed<=0. or (is_instance_valid(app_ref) and (app_ref.paused or app_ref.main_view.presentation_hidden())):return
 if not pending_push.is_empty():
  var e:Dictionary=pending_push.target
  if int(b.wave)!=int(pending_push.wave) or int(b.tick)>int(pending_push.due)+1:pending_push.clear()
  elif int(b.tick)>=int(pending_push.due) and int(e.get("push_at",-1))<0:
   if float(e.distance)<float(pending_push.before)-.001 and e.get("hp",0)>0:
    stats.actual_push+=1;ink("pushed",model.enemy_position(e)-body.position-Vector2(0,12),.30)
   pending_push.clear()
 if pending_cast!="":
  pending_cast=""
  var k:="bite" if parity%2==0 else "paw"
  parity+=1;stats[k]+=1;play_pose(k,.18)
  if observe_actions and trace.size()<180:
   trace.append({"kind":"body","pose":k,"key":last_cast,"at_us":Time.get_ticks_usec(),"tick":int(b.tick),"rate":float(app_ref.speed)})
  if pending_hit:
   ink(k,Vector2(25*last_face,-21 if k=="bite" else -13),.17);foley(k)
  pending_hit=false
 elif pending_hit:
  # A contact can arrive before or after a cast in the same settled batch.
  if animation in ["bite","paw"]:
   ink(animation,Vector2(25*last_face,-19),.17);foley(animation)
  pending_hit=false
 var step:float=maxf(dt,0.)*float(body.combat_speed)
 var render_serial:int=Engine.get_frames_drawn()
 var native_drawing:bool=DisplayServer.get_name()!="headless"
 if not effects.is_empty():
  for i in range(effects.size()-1,-1,-1):
   var fx:Dictionary=effects[i]
   if native_drawing and int(fx.draw)<0:fx.draw=render_serial;continue
   if native_drawing and int(fx.draw)==render_serial:continue
   fx.t+=step
   if fx.t>=fx.d:effects.remove_at(i)
  queue_redraw()
 if animation.is_empty():
  if body.guard_animation!=null and body.guard_animation.state==&"attack_windup":
   if stage==0 or body.has_meta("m12_v2_body"):
    var wind_frame:=1 if body.has_meta("m12_v2_body") and body.guard_animation.progress()>=.25 else 0
    set_frame("m12_bite" if parity%2==0 else "m12_paw",wind_frame)
  elif effects.is_empty() and pending_push.is_empty():set_process(false)
  return
 # Do not postpone the model impact in order to finish a cosmetic action.
 age+=step
 # An 18fps engine at 3x can advance >.15 simulated seconds per redraw. Reserve
 # exactly one actual submitted raster for the contact silhouette, never a model tick.
 # Do not extend a cooldown: elapsed recovery catches up as soon as this raster was seen.
 var first_raster:bool=native_drawing and animation in ["bite","paw","bump"] and (strike_draw<0 or strike_draw==render_serial)
 if first_raster and strike_draw<0:strike_draw=render_serial
 var sample_age:float=minf(age,.035) if first_raster else age
 if age>=span and not first_raster:
  body.sprite.offset-=last_shift;last_shift=Vector2.ZERO
  animation="";body.current_pose="";body.render_guard();return
 var u:=clampf(sample_age/span,0.,1.)
 var reduced:bool=body.reduced_motion
 var pixel:=Vector2.ZERO
 if animation=="bump":pixel=Vector2(last_face*7.*sin(u*PI),-3.*sin(u*PI))
 elif animation=="paw":pixel=Vector2(last_face*1.5*sin(u*PI),-.6*sin(u*PI))
 elif animation=="bite":pixel=Vector2(last_face*2.*sin(u*PI),0)
 var off:Vector2=Vector2.ZERO if reduced else pixel
 body.sprite.offset+=off-last_shift;last_shift=off
 var f:SpriteFrames=body.sprite.sprite_frames
 if f==null:return
 var clip:="m12_"+animation
 var replacement:bool=stage>0 and body.has_meta("m12_v2_body")
 if replacement:
  clip=str({"hurt":"hurt","down":"death","restore":"recover"}.get(animation,clip))
 if f.has_animation(clip):
  var count:=f.get_frame_count(clip)
  var frame_idx:=mini(count-1,int(u*count))
  if replacement and animation in ["bite","paw","bump"]:
   # V2 authored order is grounded -> windup -> contact -> recovery. A real
   # release starts at contact, never a delayed repeated windup at high speed.
   frame_idx=mini(2,count-1) if first_raster else clampi(roundi(lerpf(2.,float(count-1),u)),0,count-1)
  elif animation in ["bite","paw"]:
   frame_idx=1 if sample_age<=.05 else 2 if sample_age<=.13 else 3
  set_frame(clip,frame_idx)
 elif replacement:
  push_error("M12 V2 corgi is missing an authored action: "+clip)
 elif stage>0:
  # Keep the evolved actor's actual body and art. Each recoil uses the matching new clips.
  var fallback:="death" if animation in ["down","hurt","restore"] else "attack"
  if f.has_animation(fallback):
   var cnt:=f.get_frame_count(fallback)
   var frac:=1.-u if animation=="restore" else minf(1.,.46+u*.54) if animation in ["bite","paw","bump"] else u
   set_frame(fallback,mini(cnt-1,int(frac*cnt)))

func foley(k:String)->void:
 if not is_instance_valid(app_ref) or not is_instance_valid(app_ref.audio):return
 var srv=app_ref.audio
 if not srv.has_method("playback_muted") or srv.playback_muted() or srv.arcade_active or srv.desktop:return
 var now:=Time.get_ticks_msec()
 if now-int(sfx_last.get(k,-9999))<55:return
 if not voices.has(k):
  var path:=Art.BASE+k+".bin"
  var stream:=AudioStreamWAV.load_from_buffer(FileAccess.get_file_as_bytes(path))
  if stream==null or stream.mix_rate!=24000 or stream.stereo or stream.format!=AudioStreamWAV.FORMAT_16_BITS:
   push_error("M14 F1 foley: invalid PCM "+k);return
  voices[k]=stream
 if audio_player==null:
  audio_player=AudioStreamPlayer.new();audio_player.max_polyphony=1;add_child(audio_player)
 audio_player.bus=srv.active_bus()
 audio_player.volume_db=linear_to_db(maxf(.0001,minf(1.,float(srv.volume))*.22))
 audio_player.stream=voices[k];audio_player.play();sfx_last[k]=now
 stats["sfx_"+k]=int(stats.get("sfx_"+k,0))+1
func _draw()->void:
 if charged and is_instance_valid(body):
  var q:=Vector2(11. if body.guard_faces_right else -11.,-21.)
  draw_colored_polygon(PackedVector2Array([q+Vector2(-2,1),q+Vector2(0,-3),q+Vector2(3,-4),q+Vector2(2,0),q+Vector2(0,2)]),Color("afd660"))
  draw_line(q+Vector2(-2,2),q+Vector2(2,-2),Color("f5f4c4"),1.)
 for fx:Dictionary in effects:
  var u:=clampf(float(fx.t)/float(fx.d),0.,1.)
  var p:Vector2=fx.p
  var alpha:=1.-u
  if fx.k=="bump":
   var a:=Vector2(12.*last_face,-24.)
   var ps:=PackedVector2Array()
   for i in 9:
    var t:=i/8.;ps.append(a.lerp(p,t)+Vector2(0,-8.*sin(PI*t)))
   draw_polyline(ps,Color(.41,.68,.28,alpha*.86),3.,true)
   draw_polyline(ps,Color(.95,1.,.72,alpha),1.,true)
  if fx.k=="heal_charge":
   draw_line(p+Vector2(-4,0),p+Vector2(4,0),Color(.58,.9,.49,alpha),2.)
   draw_line(p+Vector2(0,-4),p+Vector2(0,4),Color(.58,.9,.49,alpha),2.)
  if fx.k in ["pushed","charge","heal_charge"]:
   draw_arc(p,3.+u*(12. if fx.k=="pushed" else 5.),0.,TAU,20,Color(.67,.85,.37,alpha),1.5,true)
  elif fx.k in ["bite","paw"]:
   var rot:=PI if last_face<0. else 0.
   draw_arc(p,3.+5.*u,rot-1.05,rot+1.05,8,Color(1.,.91,.57,alpha),1.4,true)
  for i in (3 if body.reduced_motion else 5):
   var d:=Vector2.from_angle(i*TAU/5.-.4);var q:=p+d*(3.+u*8.)
   if i%2==0:
    draw_colored_polygon(PackedVector2Array([q+d*2.6,q+d.orthogonal(),q-d*2.6,q-d.orthogonal()]),Color(.54,.72,.32,alpha))
   elif u<.7:
    draw_line(q-d*1.7,q+d*1.7,Color(1.,.88,.47,alpha),1.2)
    draw_line(q-d.orthogonal()*1.7,q+d.orthogonal()*1.7,Color(1.,.96,.64,alpha),1.2)
