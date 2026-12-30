extends "res://tests/m16r_corgi_combat_probe.gd"
## Native, controlled attack study. Real paid model transactions on a straight
## lane and shipping actor/frames/receipt renderer. NOT an organic campaign win.
const F1=preload("res://scripts/garden_guard/m14/generated/core/m12_corgi_library.gd")
const Body=preload("res://scripts/garden_guard/m14/generated/core/m12_corgi_view.gd")
const Forms=preload("res://scripts/garden_guard/m14/generated/core/m8_form_view.gd")
const Archive=preload("res://scripts/garden_guard/m14/generated/core/m12_form_view.gd")
const Actor=preload("res://scripts/garden_guard/actor_view.gd")
const Ink=preload("res://scripts/garden_guard/m16r_corgi_impact.gd")
const FORMS=[["bigmouth_bump",0,"基础 · 撕咬与挥爪"],["bigmouth_bump",1,"反撞 · 肩撞"],["bigmouth_bump",2,"反撞 · 蓄力冲撞"],["bigmouth_cover",1,"护卫 · 盾击"],["bigmouth_cover",2,"护卫 · 重盾猛击"]]
class Board extends Node2D:
	var nodes:Dictionary={}
	func presentation_hidden()->bool:return false
class SoundBus extends Node:
	var arcade_active:=false
	var desktop:=false
	var volume:=.65
	func active_bus()->StringName:return &"Master"
	func playback_muted()->bool:return false
class Rig extends RefCounted:
	var model
	var main_view
	var audio
	var paused:=false
	var speed:=1.
var shell:Control
var title:Label
var detail:Label
var status:Label
var audio:SoundBus
var audio_checks:Dictionary={}
var screenshots:Array=[]
var rows:Array=[]
var output:=""
var art=F1.new()

func heading(parent:Node,content:String,pos:Vector2,size_:int,color:Color)->Label:
	var text_=Label.new();parent.add_child(text_);text_.position=pos;text_.text=content
	text_.add_theme_color_override("font_color",color);text_.add_theme_font_size_override("font_size",size_)
	var font:=SystemFont.new();font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Segoe UI"])
	text_.add_theme_font_override("font",font)
	return text_

func setup_screen()->void:
	root.title="守住萝卜田 · 柯基动作试映（隔离，不存档）"
	root.content_scale_size=Vector2i(980,540);root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	shell=Control.new();root.add_child(shell)
	var paper:=ColorRect.new();paper.color=Color("eee6d4");paper.size=Vector2(980,540);shell.add_child(paper)
	var lane:=ColorRect.new();lane.color=Color("d4c29e");lane.position=Vector2(25,295);lane.size=Vector2(930,43);shell.add_child(lane)
	heading(shell,"守住萝卜田   /   守卫动作室",Vector2(36,20),17,Color("777451"))
	title=heading(shell,"",Vector2(36,52),30,Color("473a2d"))
	detail=heading(shell,"",Vector2(36,105),16,Color("745f44"))
	status=heading(shell,"",Vector2(36,455),17,Color("554737"))
	heading(shell,"受控直线靶场：真实伤害与护盾结算，非自然关卡或胜率证据。五个形态依次展示。",Vector2(36,496),15,Color("706a52"))
	audio=SoundBus.new();root.add_child(audio)
	for i in FORMS.size():
		var row:Array=FORMS[i];var key:String=row[0]+":"+str(row[1])
		var f:SpriteFrames=F1.frame_set("battle","default") if i==0 else Archive.clips(key,true)
		if f==null:check(false,"shipping atlas missing "+key);continue
		var card:=TextureRect.new();shell.add_child(card);card.position=Vector2(236+i*105,345);card.size=Vector2(86,86)
		card.texture=f.get_frame_texture("idle",0);card.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;card.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		heading(shell,["基础","反撞 E1","反撞 E2","护卫 E1","护卫 E2"][i],Vector2(248+i*105,430),13,Color("5f6146"))

func frame()->void:
	await process_frame
	await RenderingServer.frame_post_draw

func picture(tag:String,actor:Node,extra:Dictionary={})->void:
	await frame()
	var image:=root.get_texture().get_image()
	var ok:=image!=null and not image.is_empty() and image.save_png(output.path_join(tag+".png"))==OK
	check(ok,"actual window capture "+tag)
	var row:Dictionary={"name":tag+".png","clip":str(actor.sprite.animation),"frame":int(actor.sprite.frame),"scale":float(actor.sprite_factor),"flip":bool(actor.sprite.flip_h),"resolution":str(root.size)}
	row.merge(extra);screenshots.append(row)

func hold(sec:float)->void:await create_timer(sec).timeout

func pair(f:Dictionary,g:Dictionary,b:Board,loose:bool=false):
	var a=Actor.new();b.add_child(a);a.position=f.c.pad(g);a.setup(art,"bigmouth",.68*.906347,true);a.enable_guard_animation()
	a.guard_faces_right=not loose;a.set_meta("m45_v5_tier",f.m.tier(g.id))
	var tier:int=f.m.tier(g.id);var scale_factor:float=[1.15,1.08,1.15][tier]
	a.sprite_factor*=scale_factor;a.set_meta("m45_v5_stage",scale_factor)
	Body.sync(a,f.m,g,tier);Forms.sync(a,f.m,g,tier,-1);a.render_guard();b.nodes[g.id]=a
	return a

func action(f:Dictionary,h:Rig,hero:Node,motion:Node,front:Dictionary,rate:float,want_shot:bool,tag:String)->void:
	var g:Dictionary=f.g;h.speed=rate;hero.combat_speed=rate
	f.b.tick+=int(f.m.effective_interval(g));g.target=front.id
	hero.guard_animation.enter(&"idle",&"idle",0.)
	hero.guard_animation.windup(&"attack",.11);Body.sync(hero,f.m,g,f.m.tier(g.id))
	if want_shot:await picture(tag+"-prepare",hero)
	await hold(.108/rate)
	var nat:int=f.m.events.size();var old_seq:int=f.m.route_events.back().seq if not f.m.route_events.is_empty() else -1
	f.m.pose(g,"attack",3)
	var before:int=front.hp
	var lost:=shot(f,g,front,int(f.c.values(g).damage))
	var specials:Array=[];var audio_before:int=0
	for k:String in Ink.ATTACKS:audio_before+=int(motion.stats.get("sfx_"+k,0))
	for event:Dictionary in f.m.route_events:
		if int(event.seq)>old_seq and Ink.owns(str(event.kind)):specials.append(event)
	var hp:int=front.hp;var tick:int=f.b.tick;var food:int=f.b.food
	check(lost>0 and before-hp==lost,"actual post-mitigation hit "+tag)
	hero.guard_animation.release(&"attack",f.b.wave,f.b.tick);hero.render_guard()
	var regular:=specials.is_empty()
	if regular:
		for e:Dictionary in f.m.events.slice(nat):
			if e.get("from")==g.id:Body.native(h,e)
	for e:Dictionary in specials:
		Body.settled(h,e);Body.settled(h,e) # verify idempotence; screen is not the resolver
	Body.sync(hero,f.m,g,f.m.tier(g.id))
	var target_sprite:Node=h.main_view.nodes.get(front.id)
	if is_instance_valid(target_sprite):
		target_sprite.hp=float(hp)/maxf(1.,float(front.max_hp));target_sprite.reduced_motion=hero.reduced_motion;target_sprite.queue_redraw()
		if lost>0:target_sprite.trigger_skill_hit(target_sprite.position-hero.position,1. if regular else 1.3)
	status.text="目标生命 %s → %s　　%s　　自身护盾 %s"%( [before,hp,"实收强化命中" if not regular else "普通攻击",g.shield] )
	if want_shot:await picture(tag+"-contact",hero,{"real_hp_loss":lost})
	elif regular:await frame()
	if want_shot:
		await hold(.115/rate);await picture(tag+"-recover",hero)
	await hold(.42/rate)
	check(hp==int(front.hp) and tick==int(f.b.tick) and food==int(f.b.food),"visual replay did not mutate combat "+tag)
	var audio_after:=0
	for k:String in Ink.ATTACKS:audio_after+=int(motion.stats.get("sfx_"+k,0))
	rows.append({"case":tag,"tick":tick,"rate":rate,"before":before,"lost":lost,"remaining":hp,"shield":g.shield,"events":specials.duplicate(true),"sounds":audio_after-audio_before,"state":str(hero.sprite.animation)})
	if not regular:check(audio_after-audio_before==1,"deduped impact foley "+tag)

func play_arm(idx:int)->void:
	var choice:Array=FORMS[idx];var branch:String=choice[0];var rank:int=choice[1]
	title.text=choice[2];detail.text="第 %d / 5 档   ·   速度 1× / 2× / 3×   ·   第三击可单目标触发"%[idx+1]
	var f:=support_fixture(branch,rank if rank>0 else -1)
	f.m.m12_enabled=true;f.b.tick=100
	var h:=Rig.new();var board:=Board.new();shell.add_child(board);board.scale=Vector2.ONE*2.25
	board.position=Vector2(460,315)-f.c.pad(f.g)*board.scale;h.main_view=board;h.model=f.m;h.audio=audio
	var hero=pair(f,f.g,board);var n=hero.get_node_or_null(Body.KEY)
	if n==null or (rank>0 and not hero.sprite.sprite_frames.has_animation("m16_strike")):
		check(false,"missing shipping M16r body "+branch+str(rank));board.queue_free();await frame();return
	n.app_ref=h;n.observe_actions=true
	# Frame the two genuine targets like a board row. Give the defender its
	# correct front sorting plane, rather than drawing a later-added dummy
	# over its face. Distance remains inside the measured combat radius.
	hero.z_index=2
	var half_gap:=clampf(sqrt(maxf(0.,float(f.c.values(f.g).radius)**2-64.))*.82,25.,64.)
	var front:Dictionary=foe(f,330+half_gap)
	var enemy=Actor.new();board.add_child(enemy);enemy.z_index=1;enemy.setup(art,"slime",.70,true);enemy.position=f.m.enemy_position(front);enemy.show_bar=true;board.nodes[front.id]=enemy
	var key:="%02d"%idx
	if rank==0:
		var now:float=hero.sprite_factor;hero.reduced_motion=true
		hero.sprite_factor=now/Ink.E0_BATTLE_SCALE;hero.render_guard();await picture("00-E0-before",hero)
		hero.sprite_factor=now;hero.render_guard();await picture("00-E0-after",hero)
		check(absf(now/(now/Ink.E0_BATTLE_SCALE)-1.15)<.001,"E0 battle-only exact uniform 15 percent")
		hero.reduced_motion=false
	await picture(key+"-idle",hero)
	for speed_idx in 3:
		var rate:float=float(speed_idx+1)
		hero.guard_faces_right=speed_idx!=1;hero.reduced_motion=speed_idx==2
		# Maintain real lane coordinates and flip the target, not just the texture.
		front.distance=330+half_gap if hero.guard_faces_right else 330-half_gap;enemy.position=f.m.enemy_position(front)
		if speed_idx==1:
			var tail:Dictionary=foe(f,front.distance-34)
			var tail_actor=Actor.new();board.add_child(tail_actor);tail_actor.setup(art,"slime",.62,true);tail_actor.position=f.m.enemy_position(tail);tail_actor.z_index=0;tail_actor.show_bar=false
		front.hp=front.max_hp # deliberate fresh target between the three speed arms
		for turn in 3:
			var tag:="%s-%dx-%d"%[key,int(rate),turn+1]
			await action(f,h,hero,n,front,rate,(turn==2 or (rank==0 and speed_idx==0)),tag)
			enemy.hp=float(front.hp)/maxf(1.,float(front.max_hp))
		if rank>0 and branch=="bigmouth_cover":
			var scene_before:int=n.stats.get("m16_guard_absorb",0)
			var start_seq:int=f.m.route_events.back().seq
			damage(f,f.g,5)
			for e:Dictionary in f.m.route_events:
				if e.seq>start_seq and e.kind=="m16_guard_absorb":Body.settled(h,e)
			check(int(n.stats.get("m16_guard_absorb",0))>scene_before,"real shield absorption "+key)
		if rank>0:
			var name_:String=(["m16_shoulder","m16_charge_wave"] if branch=="bigmouth_bump" else ["m16_shield_bash","m16_heavy_bash"])[rank-1]
			check(int(n.stats.get(name_,0))==speed_idx+1,"one committed "+name_+" at "+str(rate)+"x")
	if rank>0 and branch=="bigmouth_cover":
		var friend:Dictionary=f.u[1]
		var shooter:Dictionary=foe(f,225,"shell_thrower");foe(f,330)
		f.m.coordinates[friend.pad]=f.c.pad(f.g)+Vector2(42,-18)
		var friend_model=Actor.new();board.add_child(friend_model);friend_model.setup(art,"healer",.62,true);friend_model.position=f.c.pad(friend)
		f.b.tick+=85;f.c.block_enemies()
		var first:int=f.m.route_events.back().seq
		var was:int=friend.hp
		f.c.hit_throw(shooter.id,shooter.actor,8,friend,{})
		var protected:=false
		for receipt:Dictionary in f.m.route_events:
			if int(receipt.seq)<=first or receipt.kind!="cover" or receipt.target!=friend.id:continue
			var snapshot:=receipt.duplicate(false);snapshot.kind="m16_ally_cover";Body.settled(h,snapshot)
			protected=friend.hp==was and float(receipt.amount)>0.
		if protected:
			status.text="成功代挡：沿原本目标到真实承伤者的路径显影"
			await picture(key+"-ally-cover",hero,{"saved_ally_hp":was,"actual_event":true})
		else:rows[-1]["ally_cover_scope"]="This optional throw was not redirected; not counted as positive evidence."
	check(hero.position==f.c.pad(f.g),"actor foot pad unchanged "+key)
	# Verify real down/hurt/recover clips from the unmodified original atlas, not a hidden E0.
	if rank>0:
		gd_down_and_restore(f,h,hero,n)
		await picture(key+"-down",hero)
		n.play_pose("restore",.33);await picture(key+"-restore",hero,{"scope":"restoration strip playback, not a model resurrection"})
	board.queue_free();await frame()

func gd_down_and_restore(f:Dictionary,_h:Rig,hero:Node,n:Node)->void:
	damage(f,f.g,10000);hero.hp=0.;hero.queue_redraw();Body.sync(hero,f.m,f.g,f.m.tier(f.g.id));n.play_pose("down",.32)
	check(f.g.hp<=0,"actual terminal impact")

func run()->void:
	var args=OS.get_cmdline_user_args()
	if DisplayServer.get_name()=="headless" or "--test-user" not in args or "--m16r-visual" not in args or args.size()<3:quit(3);return
	var dir:=""
	for k in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var p:=OS.get_environment(k).replace("\\","/").simplify_path()
		if not DirAccess.dir_exists_absolute(p) or p.get_file().to_upper()!=k or (dir!="" and p.get_base_dir()!=dir):quit(2);return
		dir=p.get_base_dir()
	output=OS.get_environment("GG_M16R_ARENA").replace("\\","/").simplify_path()
	var allowed:=ProjectSettings.globalize_path("res://").replace("\\","/").trim_suffix("/").get_base_dir()+"/tmp/checks/"
	if output!=dir or not output.to_lower().begins_with(allowed.to_lower()):quit(2);return
	Engine.set_meta("garden_guard_player",true)
	for k:String in Ink.ATTACKS+["m16_guard_absorb","m16_ally_cover"]:
		var stream:AudioStreamWAV=Ink.sound(k);var pcm:=stream.data;var peak:=0.;var energy:=0.
		for j in range(0,pcm.size(),2):
			var v:float=pcm.decode_s16(j)/32768.;peak=maxf(peak,absf(v));energy+=v*v
		var n:=pcm.size()>>1
		audio_checks[k]={"rate":stream.mix_rate,"frames":n,"peak":peak,"rms":sqrt(energy/maxi(n,1))}
		check(n>=1800 and n<=6000 and stream.mix_rate==24000 and not stream.stereo and peak>.16 and peak<.90,k+" original short single non-clipping PCM")
	setup_screen();await frame()
	for i in FORMS.size():
		await play_arm(i)
	var f:=FileAccess.open(output.path_join("arena.json"),FileAccess.WRITE)
	if f==null:quit(3);return
	f.store_string(JSON.stringify({"scope":"isolated native shipping actor/renderer and real controlled HP transactions; paid straight-lane fixtures, not natural economy/continuous player run","assertions":assertions,"failures":failures,"screens":screenshots,"foley":audio_checks,"hits":rows},"\t"));f.close()
	quit(int(not failures.is_empty()))
