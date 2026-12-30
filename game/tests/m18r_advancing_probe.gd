extends "res://tests/m18r_field_probe.gd"
## Inherit only the already validated test helpers, not its frozen-time run.
## Drive the production app _process at exactly 1/60 s while measuring actual
## wall-clock frames (including draw). No synthetic post-damage entity rows.
const Motion18=preload("res://scripts/garden_guard/m18_accessory_motion.gd")
const TICKS_FRAMES:=120
const GRID_STYLES:=["gold","roast","tube","chair"]
var receipt_state:Dictionary={}
var tick_baseline:Array=[]
var perf_arms:=["baseline","normal-optimized-A","normal-grid12-A","compact-optimized","normal-grid12-B","normal-optimized-B"]

func _initialize()->void:
	var a:=OS.get_cmdline_user_args()
	if DisplayServer.get_name()=="headless" or a.size()!=2 or a[1]!="--test-user":
		quit(2);return
	var base:=""
	for key:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var d:=OS.get_environment(key).replace("\\","/").simplify_path().to_lower()
		if d.get_file()!=key.to_lower() or not d.get_base_dir().get_file().begins_with("s5_m18r_advancing_probe_") or (base!="" and d.get_base_dir()!=base):
			quit(2);return
		base=d.get_base_dir()
	file=a[0];folder=file.get_base_dir().path_join("advancing-native")
	DirAccess.make_dir_recursive_absolute(folder)
	Engine.set_meta("garden_guard_player",true)
	call_deferred("run")

func run()->void:
	app=Scene.instantiate();app.boss_key=NoKeys.new();app.typing_input=NoTyping.new();app.preview=true
	root.add_child(app);await frames(14)
	app.set_process(false)
	root.size=Vector2i(2680,1508);await frames(3)
	yes(root.size==Vector2i(2680,1508),"original QA physical 2680x1508")
	var m=app.model
	m.state.settings.tutorial=false;app.guide_flags.clear()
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
		var desc:Dictionary=outfits[Guards[i]].duplicate();desc.erase("skin")
		outfits[Enemies[i]]=desc
	for who:String in outfits:
		for sku:String in outfits[who].values():
			if sku not in m.state.profile.cosmetics.owned:m.buy_cosmetic(sku)
			yes(sku in m.state.profile.cosmetics.owned,"same isolated equipped SKU "+sku)
	m.state.battle.food=500
	for i in Guards.size():yes(m.place(Guards[i],i),"same eight placed guards "+Guards[i])
	yes(m.start_wave(),"start real G050 wave")
	app.close_modal();app.paused=false;app.clear_notice()
	for i in 20:m.combat.spawn({"enemy":Enemies[i%Enemies.size()],"lane":0,"distance":m.path_length(0)*(.08+.72*i/20.0)})
	yes(m.state.battle.guardians.size()==8 and m.state.battle.enemies.size()==20,"20 genuine combat spawn dictionaries, 8 guards")
	# Preserve original wave queue. Any genuine additional arrivals/deaths stay in
	# simulation. Per-tick state digests require the same outcome in every arm.
	var initial:Dictionary=m.state.duplicate(true)
	var combat_script:Script=m.combat.get_script()
	receipt_state={"seed":m.state.battle.seed,"initial_tick":m.state.battle.tick,"digest":battle_sha(),"engine":Engine.get_version_info(),"client":str(root.size),"initial_actors":28}
	for arm:String in perf_arms:
		if not faults.is_empty():break
		app.close_modal()
		m.state=initial.duplicate(true)
		m.combat=combat_script.new(m);m.events=[]
		app.paused=false;app.preview=true;app.accumulator=0.0;app.battle_clock.reset()
		app.refresh_timer=0.0;app.save_timer=0.0;app.clear_notice()
		var gear:="baseline" if arm=="baseline" else ("compact" if arm.begins_with("compact") else "normal")
		var grid:=arm.contains("grid12")
		warm_geometry(grid)
		apply_arm(gear);await frames(15)
		var before:=battle_sha()
		yes(before==receipt_state.digest,"same full battle dict before "+arm)
		yes(app.main_view.battle_presentation_awake() and not app.modal_open and root.size==Vector2i(2680,1508),"awake native size "+arm)
		var rigs:=0
		for node in app.main_view.nodes.values():
			if node.sprite.has_meta("cosmetic_rig"):
				var rig=node.sprite.get_meta("cosmetic_rig")
				if is_instance_valid(rig) and rig.m18_fx!=null and rig.m18_fx.has_any():rigs+=1
		yes(rigs==(0 if gear=="baseline" else 28),"effective initial M18 actors "+arm)
		await shot(arm+"-begin")
		var all_frame:Array[float]=[]
		var adv_frame:Array[float]=[]
		var step_cost:Array[float]=[]
		var digests:Array=[]
		var births:Array=[]
		var draws:=0.0;var tris:=0.0
		for i in TICKS_FRAMES:
			var old_tick:int=m.state.battle.tick
			var start:=Time.get_ticks_usec()
			# Model advancement, receipts, control, audio, UI and actor sync use the
			# actual production method, but its delta is controlled. Children
			# and GPU continue using actual real wall-clock frames.
			app._process(1.0/60.0)
			var cost:=(Time.get_ticks_usec()-start)/1000.0
			var new_tick:int=m.state.battle.tick
			var advanced:=old_tick!=new_tick
			await process_frame
			var elapsed:=(Time.get_ticks_usec()-start)/1000.0
			all_frame.append(elapsed)
			draws+=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			tris+=Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			if advanced:
				adv_frame.append(elapsed);step_cost.append(cost)
				digests.append([new_tick,battle_sha()])
				births.append([new_tick,m.state.battle.guardians.size(),m.state.battle.enemies.size()])
		await shot(arm+"-end")
		if arm=="baseline":tick_baseline=digests.duplicate(true)
		yes(digests==tick_baseline,"full state SHA equal on each advancing tick "+arm)
		yes(adv_frame.size()>=38 and adv_frame.size()<=40 and m.state.battle.phase=="battle" and not app.modal_open and not app.paused,"actual 20Hz advancement "+arm+" advanced "+str(adv_frame.size()))
		var size_ct:={}
		for style:String in GRID_STYLES:
			size_ct[style]=Motion18._meshes[style+"4"].surface_get_array_index_len(0)/3
		results[arm]={"start_sha":before,"tick_sha_rows":digests,"actor_counts":births,"end_tick":m.state.battle.tick,"end_sha":battle_sha(),"frames":summary(all_frame),"advancing_frames":summary(adv_frame),"app_step_cost_advancing":summary(step_cost),"mean_draw_calls":draws/TICKS_FRAMES,"mean_primitives":tris/TICKS_FRAMES,"actual_four_mesh_triangles":size_ct,"gear":gear,"grid12":grid,"client":str(root.size)}
		write_advance(false)
	Motion18._meshes.clear()
	write_advance(true)
	Engine.remove_meta("garden_guard_player")
	quit(0 if faults.is_empty() else 1)
func battle_sha()->String:
	return JSON.stringify(app.model.state.battle,"",true,true).sha256_text()
func summary(vec:Array[float])->Dictionary:
	if vec.is_empty():return {"n":0}
	vec.sort()
	var total:=0.0
	for t:float in vec:total+=t
	return {"n":vec.size(),"p50_ms":vec[ceili(vec.size()*.5)-1],"p95_ms":vec[ceili(vec.size()*.95)-1],"max_ms":vec[-1],"mean_ms":total/vec.size()}

# For the four retopologized styles only, reproduce the pre-fix 12x12
# tessellation of the exact SAME deformations. No mesh changes in production.
# All 17 quantized strengths are prewarmed for each arm, incl optimized ones.
# The other styles keep the actual current implementation in both arms.
func warm_geometry(grid:bool)->void:
	Motion18._meshes.clear()
	for style:String in Motion18.SIZES:
		for q:int in range(-8,9):
			if grid and style in GRID_STYLES:
				Motion18._meshes[style+str(q)]=grid12(style,q)
			else:
				Motion18._flex(style,q/8.0)
func grid12(style:String,q:int)->ArrayMesh:
	var verts:=PackedVector2Array();var uv:=PackedVector2Array();var indices:=PackedInt32Array()
	for y:int in 13:
		for x:int in 13:
			var point:=Vector2(x/12.0,y/12.0)
			var v:=point-Vector2(.5,.5)
			var lift:=q/8.0*smoothstep(.12,1.0,absf(v.x)*2)
			match style:
				"roast":
					v.y-=lift*(.2 if v.x<0 else -.18);v.x*=1.0-.13*absf(lift)
				"gold","tube":
					v.y-=lift*(.12 if style=="gold" else .21);v.x*=1.0-.14*absf(lift)
				"chair":
					v.x+=q/8.0*.09*(1.0-smoothstep(.34,.85,point.y))
			verts.append(v);uv.append(point)
			if x<12 and y<12:
				var k:=y*13+x
				indices.append_array(PackedInt32Array([k,k+1,k+13,k+1,k+14,k+13]))
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh
func write_advance(done:bool)->void:
	var f:=FileAccess.open(file,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"schema":"m18r.advancing/1","complete":done,"scope":"G050 S5 real app fixed 1/60 process delta, real combat state advances at target 20Hz, wall-clock timing incl render; normal-grid12 only re-tessellates same 4 deformations, repeated in ABBA order, not old full source, independent QA or natural player battle","fixed":receipt_state,"assertions":count,"failures":faults,"arms":results},"  "))
