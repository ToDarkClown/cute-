extends RefCounted
## Opt-in M8 native pressure. Same legal roster/cells/frozen W2 as old G143;
## W4 additionally loads two paid route families. No combat-clock stepping.
const Shop=preload("res://tests/m3_play_gallery.gd")
const Grid=preload("res://tests/m1_g134_gallery.gd")
const Perf=preload("res://tests/m32_perf_clock.gd")
const Form=preload("res://tests/m8_form_view.gd")
const Q=preload("res://tests/m45_qualification.gd")
static func stats(rows:Array)->Dictionary:
	if rows.is_empty():return {"count":0,"p50":-1.,"p95":-1.,"mean":-1.,"max":-1.}
	var a:Array=rows.duplicate();a.sort()
	var sum:=0.
	for v in a:sum+=float(v)
	return {"count":a.size(),"p50":a[floori((a.size()-1)*.50)],"p95":a[ceili((a.size()-1)*.95)],"mean":sum/a.size(),"max":a[-1]}

static func load_assets(t)->bool:
	## Do not warm all unused sheets or hide missing art in a performance result.
	var d=JSON.parse_string(FileAccess.get_file_as_string(Form.INDEX)) if FileAccess.file_exists(Form.INDEX) else null
	if not d is Dictionary:
		t.verify(false,"complete M8 form manifest missing");return false
	var shapes:Dictionary=d.get("forms",{})
	var ok:=shapes.size()==32
	var seen:Dictionary={}
	for key in shapes.keys():
		var z:Dictionary=shapes[key].get("clips",{})
		for k in ["idle","attack","death"]:
			if not z.has(k):ok=false;continue
			var file:String=str(z[k].path)
			if not FileAccess.file_exists(file) or FileAccess.get_sha256(file)!=str(z[k].get("sha256","")) or seen.has(file):ok=false
			seen[file]=true
	t.opening["pressure_asset_manifest_sha"]=FileAccess.get_sha256(Form.INDEX)
	t.verify(ok and seen.size()==96,"all 32 evolved bodies/96 hashed independent pose sheets available before pressure, no placeholder")
	if t.app.model.has_method("m12_active") and t.app.model.m12_active():
		var path:String="res://tests/m12_forms/manifest.json"
		var m12=JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		if not m12 is Dictionary:
			t.verify(false,"M12 independent manifest missing before measurement");return false
		var new_forms:Dictionary=m12.get("forms",{})
		var new_ok:bool=new_forms.size()==16
		var new_seen:Dictionary={}
		for key in new_forms:
			for pose in ["idle","attack","hurt","death"]:
				var c:Dictionary=new_forms[key].get("clips",{}).get(pose,{})
				var f:String=str(c.get("path",""))
				if not f.begins_with("res://tests/m12_forms/") or not FileAccess.file_exists(f) or FileAccess.get_sha256(f)!=str(c.get("sha256","")) or new_seen.has(f):new_ok=false
				new_seen[f]=true
		t.opening["m12_pressure_asset_manifest_sha"]=FileAccess.get_sha256(path)
		t.verify(new_ok and new_seen.size()==64,"M12 all 16 new independent real forms plus 64 required pose hashes")
		ok=ok and new_ok and new_seen.size()==64
	return ok

static func scene_inventory(view,model)->Dictionary:
	var atlases:Dictionary={}
	var sheets:Dictionary={}
	var sprites:=0;var transparent_pixels:=0;var texture_pixels:=0
	var facades:=0;var expected_art:=0;var charged_art:=0;var prior_mantles:=0
	for g:Dictionary in model.state.battle.guardians:
		var v=view.nodes.get(g.id)
		if not is_instance_valid(v):continue
		sprites+=1;facades+=int(v.sprite.self_modulate.a<.99 or v.modulate.a<.99 or v.sprite.modulate.a<.99)
		prior_mantles+=int(v.get_node_or_null("EvolutionMantle")!=null)
		if model.tier(g.id)>0:
			expected_art+=1
			if v.get_meta("m8_art_ready",false):charged_art+=1
		var frames:SpriteFrames=v.sprite.sprite_frames
		if frames==null:continue
		sheets[frames.get_instance_id()]=true
		for clip in ["idle","attack","death"]:
			if not frames.has_animation(clip):continue
			for i in frames.get_frame_count(clip):
				var t:Texture2D=frames.get_frame_texture(clip,i)
				if t is AtlasTexture:t=t.atlas
				if t==null or atlases.has(t.get_instance_id()):continue
				atlases[t.get_instance_id()]=true
				# Diagnostic before measurement (never get_image/readback inside live sample).
				var pic:Image=t.get_image()
				if pic==null or pic.is_empty():continue
				texture_pixels+=pic.get_width()*pic.get_height()
				# Source area, not screen-space GPU overdraw. get_used_rect bounds
				# excludes fully transparent margins; inner holes are unknown.
				var occupied:Rect2i=pic.get_used_rect()
				transparent_pixels+=pic.get_width()*pic.get_height()-occupied.size.x*occupied.size.y
	return {"guardian_sprites":sprites,"unique_frames_objects":sheets.size(),"unique_atlas_textures":atlases.size(),"atlas_pixels":texture_pixels,
		"guaranteed_blank_outer_pixels":transparent_pixels,"actor_modulated_alpha_before_sample":facades,"paid_expected":expected_art,"paid_art_in_use":charged_art,"legacy_mantles":prior_mantles}

static func run(t,n:int,qa_projection:Dictionary={})->void:
	var app=t.app;var m=app.model;var b:Dictionary=m.state.battle;var v=app.main_view
	var legacy:bool=OS.get_environment("M8_PRESSURE_LEGACY_MATCH")=="1"
	if m.held_candidate.id!="G143" or (legacy and m.m8_trial) or (not legacy and (not m.m8_trial or not m.m8_enabled or not m.m8_fx)):
		t.verify(false,"matched watergate fixture requires either real old G143 or full M8 G143");return
	var assets:Callable=qa_projection.get("assets",load_assets)
	if not assets.call(t):return
	var dual:bool=OS.get_environment("M8_PRESSURE_DUAL")=="1"
	var switches:Array=[]
	for ix:int in b.balance_level.sluice_waves.size():
		var row:Dictionary=b.balance_level.sluice_waves[ix]
		if int(row.get("switch_tick",0))>0 and int(row.get("open",-1))!=int(row.get("then",-1)):switches.append(ix)
	t.verify(not switches.is_empty() and (switches.size()>=2 if dual else true),"actual signed switching wave")
	if switches.is_empty() or (dual and switches.size()<2):return
	var wi:int=int(switches[1 if dual else 0]);var opening:int=b.food
	var rows:Array=Shop.free_ids(m)
	rows.sort_custom(func(a,b_):return Grid.p(a).distance_squared_to(Vector2(460,292))<Grid.p(b_).distance_squared_to(Vector2(460,292)))
	var roster:Array=["bigmouth","longneck","healer","mushroom","bell","fog","deepseek","claude"].filter(func(actor):return m.can_recruit(actor))
	t.verify(rows.size()>=n and roster.size()==8,"original legal center-sorted pads and full roster; identical baseline pressure purchases")
	if rows.size()<n or roster.size()!=8:return
	# The historical center order never brought cat or cloud into contact in the
	# sampled window. Move roles, not cells: same complete legal footprint in both
	# arms and same queue. 49/79 have actual first-wave fire/rain witness.
	var centered:bool=OS.get_environment("M8_PRESSURE_CENTER")=="1"
	if not centered:
		for pair in [[7,49],[5,79]]:
			var i:int=int(pair[0]);var at:int=rows.find(int(pair[1]))
			t.verify(at>=0 and at<n,"targeted legal paid footprint "+str(pair[1]))
			if at<0 or at>=n:return
			var swap:int=int(rows[i]);rows[i]=rows[at];rows[at]=swap
	Q.selected_wave_boundary(m,wi)
	b.food=1000
	var transactions:Array=[]
	for i in n:
		var actor:String=roster[i%roster.size()]
		var foot:int=rows[i];var pad:int=m.m1_layout().cell_to_pad[foot];var before:int=b.food
		if not m.place(actor,pad):t.verify(false,"legal purchase "+str(i));return
		t.verify(before-int(b.food)==int(m.definition(actor).cost),"actual recruitment "+str(i))
		transactions.append([actor,foot,before-int(b.food)])
	# Controlled prior selections; never imply an organic draft. W2 has one
	# earlier choice; W4 can support two. Do not start with illegal dual W2.
	m.chosen_routes["claude"]="claude_fold"
	if dual:m.chosen_routes["fog"]="fog_corridor"
	t.verify(m.chosen_routes.size()<=m.capacity(),"controlled choices respect G route cap and prior boundary")
	var purchases:Array=[]
	var index:Dictionary={}
	for g:Dictionary in b.guardians:
		if not m.chosen_routes.has(g.actor):continue
		var at:int=int(index.get(g.actor,0));index[g.actor]=at+1
		var tier:int=2 if at%2==0 else 1
		for stage in range(1,tier+1):
			var before:int=b.food
			if not m.train(m.quote(g.id)):t.verify(false,"actual evolution payment");return
			t.verify(before-b.food==4 and m.tier(g.id)==stage,"independent real 4-grain stage")
			purchases.append([g.actor,g.id,stage,before-b.food])
	t.verify(not purchases.is_empty() and b.guardians.size()==n,"actual paid evolution and exact population")
	var queue:Array=m.wave_queue().duplicate(true)
	var queue_hash:String=JSON.stringify(queue).sha256_text()
	v.rebuild();v.sync_actors();await t.frames(6)
	if OS.get_environment("M67_FLOWER_BATCH")=="1":
		if m.has_method("m12_perf_enabled") and m.m12_perf_enabled():
			# Preserve the actual M12 painter installed by m67_play. Previously the
			# generic pressure fixture overwrote it with the M67 control painter
			# just before sampling. The original failing witness stays archived.
			var painter_path:="res://scripts/garden_guard/m13/generated/core/m12_perf_flowers.gd" if "--m13" in OS.get_cmdline_user_args() else "res://tests/m12_perf_flowers.gd"
			painter_path=str(qa_projection.get("painter",painter_path))
			var painter:=Callable(load(painter_path),"paint")
			for layer in [v.summer_breeze,v.atmosphere_summer_life]:
				layer.flower_sequence_painter=painter;layer.queue_redraw()
		else:
			load("res://tests/m67_flower_compare.gd").install(v,true)
		await t.frames(4)
	var inventory:=scene_inventory(v,m)
	var paid_art_ok:bool=inventory.paid_expected>0 and (inventory.paid_expected==inventory.legacy_mantles if legacy else (inventory.paid_expected==inventory.paid_art_in_use and int(inventory.legacy_mantles)==0))
	t.verify(paid_art_ok,"actual paid stages use corresponding original or M8 body, no masquerade")
	if not paid_art_ok:return
	await t.shot("pressure-%d-m8-prep"%n)
	var floor_view=v.board.get_node_or_null("M8LivingTerrain")
	var present=app.get_node_or_null("ReworkPresentation")
	var renderer_ok:bool=is_instance_valid(present) and (not present.guardian_fx.m8_ink if legacy else (is_instance_valid(floor_view) and present.guardian_fx.m8_ink))
	t.verify(renderer_ok,"the selected original or full living terrain/projectile renderer is actually installed")
	if not renderer_ok:return
	app.paused=false;app.set_process(true);await t.click_control(v.start)
	b=m.state.battle
	t.verify(b.phase=="battle" and JSON.stringify(m.wave_queue()).sha256_text()==queue_hash,"real start with unchanged frozen direct queue")
	if b.phase!="battle":return
	var signed_switch:int=int(m.Sluice.schedule(b).get("switch_tick",-1))
	var last:=Time.get_ticks_usec();var prev_tick:int=b.tick;var start:=Time.get_ticks_msec()
	var total:Array=[];var advance:Array=[];var cpu_frames:Array=[];var records:Array=[]
	var peak:=0;var alive_min:=n;var outlets:Dictionary={};var last_seq:int=int(m.route_events[-1].seq) if not m.route_events.is_empty() else -1
	var effects:Dictionary={};var paid_events:Dictionary={};var active_counts:Dictionary={"fire_ground_frames":0,"rain_frames":0,"spores_frames":0,"ember_frames":0,"projectiles_peak":0,"field_segments_peak":0,"same_frame_fire_rain":0}
	var budget_ms:=clampi(signed_switch*100+5000,22000,55000)
	var profile:bool=OS.get_environment("M45_PRESSURE_PROFILE")=="1"
	# Real M8 first-trigger glints rely on the branch evidence annotations.
	# Keep them on. Legacy historical probe disables extra telemetry; identify
	# that distinction instead of passing a different-feature pair as identical.
	var evidence_script=qa_projection.get("evidence",preload("res://tests/m67_evolution_evidence.gd"))
	# M14 production always emits the player cue annotations without the old QA flag.
	# In older runs preserve the historical telemetry flag as before.
	var telemetry:bool=bool(qa_projection["player_cue_annotations"]) if qa_projection.has("player_cue_annotations") else evidence_script.asked
	var perf_meter=qa_projection.get("meter",Perf)
	perf_meter.measured=profile;perf_meter.reset()
	while b.phase=="battle" and Time.get_ticks_msec()-start<budget_ms:
		await t.process_frame
		var now:=Time.get_ticks_usec();var dt:=float(now-last)/1000.;last=now
		var current:int=b.tick;var enemies:int=b.enemies.size()
		if enemies>0:
			total.append(dt);peak=maxi(peak,enemies)
			alive_min=mini(alive_min,b.guardians.filter(func(g):return g.hp>0).size())
			outlets[m.Sluice.destination(b)]=int(outlets.get(m.Sluice.destination(b),0))+1
			var advancing:bool=current>prev_tick
			if advancing:advance.append(dt)
			records.append([current,enemies,dt,advancing])
			if profile:cpu_frames.append([current,enemies,dt,advancing,perf_meter.bins.duplicate(),Performance.get_monitor(Performance.TIME_PROCESS)*1000.,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
			var tags:Dictionary={};var segments:=0
			if is_instance_valid(floor_view):
				for shape:Dictionary in floor_view.effects:
					tags[str(shape.tag)]=true
					# M9 projectile ground shadows carry from/to rather than path samples.
					# Keep them visible and count them separately, never drop ground effect frames.
					if shape.has("points"):segments+=shape.points.size()
					elif shape.get("tag","")=="shadow":active_counts["flight_shadow_frames"]=int(active_counts.get("flight_shadow_frames",0))+1
					else:t.verify(false,"unrecognized living terrain pressure shape "+str(shape.tag))
			for tag:String in tags:
				var field_key:String={"fire":"fire_ground_frames","rain":"rain_frames","spores":"spores_frames","ember":"ember_frames"}.get(tag,"")
				if field_key!="":active_counts[field_key]+=1
			if tags.has("fire") and tags.has("rain"):active_counts.same_frame_fire_rain+=1
			active_counts.field_segments_peak=maxi(int(active_counts.field_segments_peak),segments)
			active_counts.projectiles_peak=maxi(int(active_counts.projectiles_peak),present.guardian_fx.active.size())
			if advancing:
				for j in range(m.route_events.size()-1,-1,-1):
					var e:Dictionary=m.route_events[j]
					if int(e.seq)<=last_seq:break
					var k:String=str(e.kind)
					effects[k]=int(effects.get(k,0))+1
					var evidence:Dictionary=e.get("m67_evidence",{})
					if int(evidence.get("required_tier",0))>0 and float(evidence.get("value",0))>0 and evidence.get("proof","") in ["realized","state_grant","marker_applied"]:
						var label:=str(e.route)+"/E"+str(e.tier)+"/"+str(e.kind)
						paid_events[label]=int(paid_events.get(label,0))+1
				if not m.route_events.is_empty():last_seq=int(m.route_events[-1].seq)
		if profile:perf_meter.reset()
		prev_tick=current
		if outlets.size()==2 and current>=signed_switch+45 and advance.size()>=40:break
	perf_meter.measured=false;perf_meter.reset()
	var wall:=stats(total);var stepping:=stats(advance);var threshold:=33.3 if n==18 else 41.7
	var valid:bool=total.size()>=30 and advance.size()>=12 and peak>0 and outlets.size()==2 and alive_min==n
	var effect_valid:bool=(int(active_counts.projectiles_peak)>0 and paid_art_ok) if legacy else (int(effects.get("fire_throw",0))>0 and int(effects.get("fire_impact",0))>0 and int(effects.get("rain_start",0))>0 and int(active_counts.fire_ground_frames)>0 and int(active_counts.rain_frames)>0 and not paid_events.is_empty())
	t.verify(valid,"pressure kept all requested living guards and both gate-states under real advancing clock")
	t.verify(effect_valid,"actual original paid combat" if legacy else "full-load actual paid branch evidence + live fire launch/land/rain, not a static portrait benchmark")
	var report={"fixture":"rich legal selected-wave boundary/actual paid stages/complete gameplay and art; not natural victory; telemetry ON for both paired arms",
		"targeted_role_swap":not centered,"legacy_match":legacy,"qid":m.m3_sample,"candidate_id":m.held_candidate.candidate_id,"guards":n,"alive_min":alive_min,"transactions":transactions,"evolutions":purchases,"selected_routes_controlled":m.chosen_routes.duplicate(),"actual_opening_food":opening,"wave":wi+1,"spawns":queue.size(),"queue":queue_hash,
		"viewport":str(t.root.size),"renderer":RenderingServer.get_video_adapter_name(),"peak_enemies":peak,"live_frames":total.size(),"advancing_frames":advance.size(),"wall":wall,"advancing":stepping,
		"p95_ms":wall.p95,"advancing_p95_ms":stepping.p95,"threshold_ms":threshold,"within_threshold":valid and effect_valid and maxf(wall.p95,stepping.p95)<=threshold,"valid_pressure":valid,"actual_skill_pressure":effect_valid,"outlet_live_frames":outlets,"signed_switch_tick":signed_switch,
		"actual_route_events":effects,"real_paid_effects":paid_events,"visual_activity":active_counts,"atlas_inventory_before_sample":inventory,"measure_evolution_telemetry":telemetry,
		"flower_batch_requested":OS.get_environment("M67_FLOWER_BATCH")=="1","flower_batch_active":v.summer_breeze.flower_sequence_painter.is_valid() and v.atmosphere_summer_life.flower_sequence_painter.is_valid(),
		"captures_during_measurement":0,"last_sample_tick":prev_tick,"frames":records,"profile_live_frames":cpu_frames,
		"profile_fields":["tick","enemies","wall_ms","advancing","cpu_bins_us","main_process_ms","draw_calls","primitives"] if profile else []}
	if m.has_method("m10_active") and m.m10_active() and is_instance_valid(v.get("m10_enemy_hud")):
		report["m10_enemy_hud"]=v.m10_enemy_hud.report()
	if m.has_method("m11_active") and m.m11_active():
		var adapter=present.guardian_fx.get("m11_adapter")
		var actual:Dictionary={}
		if adapter!=null:
			actual=adapter.layer.counters.duplicate()
			report["m11_attack_audio"]=adapter.audio.snapshot()
		report["m11_visual_events"]=actual
		report["m11_full_fx"]=bool(m.m11_fx_enabled)
		t.verify((not actual.is_empty())==bool(m.m11_fx_enabled),"M11 requested actual attack renderer arm")
	t.opening["pressure"]=report
	await t.shot("pressure-%d-m8-combat"%n)
	if OS.get_environment("M8_LAYER_DIAG")=="1":
		await load("res://tests/m8_pressure_layer_probe.gd").run(t)
	if m.has_method("m12_active") and m.m12_active() and OS.get_environment("M12_PERF_COMPARE")=="1":
		await load("res://tests/m12_perf_compare.gd").run(t)
	app.set_process(false)
