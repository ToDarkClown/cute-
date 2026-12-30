extends SceneTree
## Same real S5 G050 subscene as the independent benchmark. Frozen model state
## (not a simulated win); the actual actor animations, effects and world continue drawing.
const Scene=preload("res://scenes/garden_guard/app.tscn")
const Slots:=["skin","companion_fx","wing_fx","overhead_fx","backdrop_fx","weather_fx"]
const Guards:=["bigmouth","claude","healer","fog","mushroom","bell","longneck","deepseek"]
const Enemies:=["slime","armadillo","shell_slime","roller","herb_snail"]
const Props:=[
	["corgi_stickdog","guard","gold","champion","stool","stars"],
	["cat_liquid","copy","bags","typing","carpet","hearts"],
	["healer_neon","brain","tube","certified","chair","storm"],
	["fog_neon","scallion","tube","certified","cloud","matrix"],
	["mushroom_neon","egg","roast","champion","sushi","stars"],
	["bell_neon","toilet","gold","power","disco","money"],
	["longneck_laser","sausage","tube","power","carpet","hearts"],
	["chicken_stick","camera","gold","champion","carpet","storm"]]
const Prefix:=["m18_skin_","m18_comp_","m18_wing_","m18_over_","m18_back_","m18_weather_"]
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding:Array,_window:Window)->void:pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported()->bool:return false
var app
var folder:String
var file:String
var faults:Array[String]=[]
var rows:Dictionary={}
var results:Dictionary={}
var events:Dictionary={}
var actors:Dictionary={}
var outfits:Dictionary={}
var count:=0
func _initialize()->void:
	var a:=OS.get_cmdline_user_args()
	if DisplayServer.get_name()=="headless" or a.size()!=2 or a[1]!="--test-user":
		quit(2);return
	var base:=""
	for key:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var d:=OS.get_environment(key).replace("\\","/").simplify_path().to_lower()
		if d.get_file()!=key.to_lower() or not d.get_base_dir().get_file().begins_with("s5_m18r_field_probe_") or (base!="" and d.get_base_dir()!=base):
			quit(2);return
		base=d.get_base_dir()
	file=a[0];folder=file.get_base_dir().path_join("field-native")
	DirAccess.make_dir_recursive_absolute(folder)
	Engine.set_meta("garden_guard_player",true)
	call_deferred("run")
func yes(ok:bool,label:String)->void:
	count+=1
	if not ok:faults.append(label);print("M18R FAIL ",label)
func frames(n:int)->void:
	for _i in n:await process_frame
func shot(label:String)->void:
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	yes(img!=null and not img.is_empty() and img.save_png(folder.path_join(label+".png"))==OK,"rendered "+label)
func run()->void:
	app=Scene.instantiate();app.boss_key=NoKeys.new();app.typing_input=NoTyping.new();app.preview=true
	root.add_child(app);await frames(14)
	# Match historical S5 harness; explicitly lock client size across arms for a fair contrast.
	var native_qa_size:=OS.get_environment("M18R_FIELD_SIZE")=="2680x1508"
	root.size=Vector2i(2680,1508) if native_qa_size else Vector2i(1280,720)
	await frames(3)
	yes(root.size==(Vector2i(2680,1508) if native_qa_size else Vector2i(1280,720)),"actual requested client size")
	var m=app.model
	m.state.profile.coins=9999999;m.state.profile.unlocked.assign(m.cosmetic_shop.guardians)
	for i in 300:
		var gid:="G%03d"%(i+1)
		if gid not in m.state.profile.cleared:m.state.profile.cleared.append(gid)
	m.start_mission(false,"G050")
	for i in Guards.size():
		var desc:={}
		for j in Slots.size():desc[Slots[j]]=Prefix[j]+Props[i][j]
		outfits[Guards[i]]=desc
	for i in Enemies.size():
		var desc:Dictionary=outfits[Guards[i]].duplicate()
		desc.erase("skin")
		outfits[Enemies[i]]=desc
	for who:String in outfits:
		for sku:String in outfits[who].values():
			if sku not in m.state.profile.cosmetics.owned:m.buy_cosmetic(sku)
			yes(sku in m.state.profile.cosmetics.owned,"purchase fixture owns "+sku)
	m.state.battle.food=500
	for i in Guards.size():yes(m.place(Guards[i],i),"real placement "+Guards[i])
	m.start_wave();app.close_modal();app.paused=false
	# Stop only the model-driving parent. Children stay awake with their normal _process.
	app.set_process(false)
	var b:Dictionary=m.state.battle
	yes(b.level=="G050" and b.phase=="battle" and b.guardians.size()==8,"G050 battle with 8 guards")
	for i in 20:m.combat.spawn({"enemy":Enemies[i%Enemies.size()],"lane":0,"distance":m.path_length(0)*(.08+.72*i/20.0)})
	for g:Dictionary in b.guardians:actors[g.actor]=g
	yes(b.enemies.size()==20,"20 real spawned combat-model entities")
	if faults.size()>0:finish();return
	apply_arm("normal")
	await frames(10)
	await test_events()
	await frames(14)
	for key:String in ["baseline","normal","compact","reduced"]:
		apply_arm(key);await frames(15)
		var rig_count:=0
		for node in app.main_view.nodes.values():
			if node.sprite.has_meta("cosmetic_rig"):
				var rig=node.sprite.get_meta("cosmetic_rig")
				if is_instance_valid(rig) and rig.m18_fx!=null and rig.m18_fx.has_any():rig_count+=1
		yes(rig_count==(0 if key=="baseline" else 28),"visible effect rigs "+key+" "+str(rig_count))
		yes(app.main_view.battle_presentation_awake(),"battle awake "+key)
		await shot(key)
		var state_before:=fingerprint()
		var frame_ms:Array[float]=[]
		var draws:=0.0;var prim:=0.0;var stamp:=Time.get_ticks_usec()
		for i in 120:
			await process_frame
			var now:=Time.get_ticks_usec()
			frame_ms.append((now-stamp)/1000.0);stamp=now
			draws+=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			prim+=Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		frame_ms.sort()
		var wall:=0.0
		for v in frame_ms:wall+=v
		results[key]={"guardians":b.guardians.size(),"enemies":b.enemies.size(),"tick":b.tick,"root_size":str(root.size),"viewport_pixels":str(root.get_texture().get_size()),"actors_fingerprint":state_before,"effect_rigs":rig_count,"awake":app.main_view.battle_presentation_awake(),"frames":120,"mean_ms":wall/120,"p50_ms":frame_ms[59],"p95_ms":frame_ms[113],"max_ms":frame_ms[119],"mean_draws":draws/120,"mean_primitives":prim/120,"memory_mib":Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0}
		yes(state_before==fingerprint() and b.guardians.size()==8 and b.enemies.size()==20 and not app.modal_open and not app.paused,"fixed workload and full simulation identity "+key)
		save_receipt(false)
	yes(results.values().all(func(a):return a.actors_fingerprint==results.baseline.actors_fingerprint and a.viewport_pixels==results.baseline.viewport_pixels),"all four arms compare the identical actors, HP, positions and pixels")
	finish()
func apply_arm(key:String)->void:
	var m=app.model
	for who:String in outfits:
		var result:String=m.cosmetic_shop.apply_outfit(m.state.profile,who,{} if key=="baseline" else outfits[who])
		yes(result.is_empty(),"outfit "+key+" "+who+": "+result)
	m.state.settings.battle_cosmetic_fx_compact=key=="compact"
	m.state.settings.reduced_motion=key=="reduced"
	app.main_view.refresh();app.main_view.sync_actors()
func fingerprint()->String:
	var b:Dictionary=app.model.state.battle
	var a:=[b.tick,b.wave]
	for e:Dictionary in b.guardians+b.enemies:
		a.append([e.id,e.actor,e.hp,e.get("pad",-1),e.get("distance",-1),e.get("lane",-1)])
	return JSON.stringify(a).sha256_text()
func motion_for(name_:String):
	var node=app.main_view.nodes.get(actors[name_].id)
	if not is_instance_valid(node) or not node.sprite.has_meta("cosmetic_rig"):return null
	var rig=node.sprite.get_meta("cosmetic_rig")
	return rig.m18_fx.motion if is_instance_valid(rig) and rig.m18_fx!=null else null
func flush_receipts()->Array:
	var batch:Array=app.model.events.duplicate(true)
	app.model.events.clear()
	for e:Dictionary in batch:app.main_view.present_guard_event(e)
	return batch
func test_events()->void:
	var m=app.model
	var b:Dictionary=m.state.battle
	# Positive hits come from the real combat resolver, never a forced sprite clip.
	for who:String in ["bigmouth","claude"]:
		var g:Dictionary=actors[who];var motion=motion_for(who)
		if motion==null:yes(false,"needs equipped real sprite: "+who);return
		m.events.clear()
		var hp:int=g.hp
		m.combat.hit_throw(b.enemies[0].id,"shell_thrower",4,g,{})
		var batch:=flush_receipts()
		events[who]={"hp_loss":hp-g.hp,"receipts":batch,"hurt":motion.hurt}
		yes(g.hp<hp and motion.hurt>0.0 and batch.filter(func(e):return e.kind=="hit" and e.amount>0).size()==1,"real hp loss / one canonical impact / actual accessory pulse "+who)
	# Medical cast is a real non-overheal resolution; inspect the actual actor's motion.
	var hl:Dictionary=actors.healer;var target:Dictionary=actors.bigmouth
	var hp:int=target.hp
	m.events.clear();m.combat.settle_heals([{"snail":false,"from":hl.id,"to":target.id,"amount":4}])
	var heals:=flush_receipts()
	var healmotion=motion_for("healer")
	if healmotion==null:yes(false,"missing healer effect rig");return
	var seen:Array=[];var attack_max:=0.0
	for i in 10:
		await process_frame
		attack_max=maxf(attack_max,healmotion.attack)
		var clip:String=str(app.main_view.nodes[hl.id].sprite.animation)
		if clip not in seen:seen.append(clip)
	events.healer={"hp_gain":target.hp-hp,"receipts":heals,"clips":seen,"motion_max":attack_max}
	yes(target.hp>hp and heals.any(func(e):return e.kind=="heal" and e.amount>0) and attack_max>0,"positive actual healing lands and shows on healer")
	# s5_skill/brace is the same visual receipt as after the guard AI's brace release.
	app.main_view.present_guard_event({"kind":"s5_skill","from":target.id,"skill":"brace","tick":b.tick+1,"wave":b.wave})
	var brace_max:=0.0;var clips:Array=[]
	for i in 10:
		await process_frame
		brace_max=maxf(brace_max,motion_for("bigmouth").attack)
		var clip:=str(app.main_view.nodes[target.id].sprite.animation)
		if clip not in clips:clips.append(clip)
	events.brace={"clips":clips,"motion_max":brace_max,"scope":"presentation receipt, not a second AI decision"}
	yes(brace_max>0,"brace release reacts without assigning animation")
	await shot("real-event-bound-actors")
func save_receipt(done:bool)->void:
	var f:=FileAccess.open(file,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"schema":"m18r.qa/1","complete":done,"assertions":count,"failures":faults,"events":events,"performance":results,"scope":"G050 S5 actual scene, controlled 8+20 / fixed combat state / active animations / serial 120-frame windows; not player victory, cross-GPU or a natural-wave sim P95."},"  "))
func finish()->void:
	save_receipt(true)
	Engine.remove_meta("garden_guard_player")
	quit(0 if faults.is_empty() else 1)
