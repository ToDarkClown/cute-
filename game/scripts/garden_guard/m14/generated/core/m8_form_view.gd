extends Node2D
## Presentation-only. Read registered original sheets; never use costume overlays as evolution.
const INDEX := "res://data/m14/runtime/m8_forms/manifest.json"
static var initialized:=false
static var manifest:Dictionary={}
static var clips_cache:Dictionary={}
static var misses:Dictionary={}
static var sizing_profile:Dictionary={}
var body
var model
var guard_id:=-1
var form_key:=""
var old_frames:SpriteFrames
var old_foot:=48.0
var form_foot:=48.0
var last_cloud:Dictionary={}
var phase_flash:=1.0
var paid_stage:=0
var last_real_stage:=-1
var spark:=.30
var natural_tint:=Color.WHITE
var home_z:=0

static func clips(key:String)->SpriteFrames:
	if clips_cache.has(key):return clips_cache[key]
	if misses.has(key):return null
	if not initialized:
		initialized=true
		if FileAccess.file_exists(INDEX):
			var r=JSON.parse_string(FileAccess.get_file_as_string(INDEX))
			if r is Dictionary:manifest=r.get("forms",{})
	var spec:Dictionary=manifest.get(key,{})
	var definitions:Dictionary=spec.get("clips",{})
	if spec.is_empty() or not definitions.has_all(["idle","attack","death"]):
		misses[key]=true
		return null
	var out:=SpriteFrames.new()
	out.remove_animation(&"default")
	var cell:Vector2i=Vector2i(int(spec.cell[0]),int(spec.cell[1]))
	if cell.x<=0 or cell.y<=0:return null
	for pose in ["idle","attack","death"]:
		var item:Dictionary=definitions[pose]
		var path:=str(item.path)
		if not path.begins_with("res://data/m14/runtime/m8_forms/") or not (ResourceLoader.exists(path) or FileAccess.file_exists(path)):
			misses[key]=true
			return null
		var texture:Texture2D
		if ResourceLoader.exists(path):texture=load(path) as Texture2D
		if texture==null:
			var im:=Image.load_from_file(path)
			if im!=null and not im.is_empty():texture=ImageTexture.create_from_image(im)
		var count:=int(item.frames)
		if texture==null or count<1 or texture.get_width()!=cell.x*count or texture.get_height()!=cell.y:
			misses[key]=true
			return null
		var aliases:Array={"idle":["idle","move","celebrate"],"attack":["attack","heal","skill","brace","aura"],"death":["hurt","retreat","death"]}[pose]
		for alias in aliases:
			out.add_animation(alias)
			out.set_animation_loop(alias,pose=="idle")
			out.set_animation_speed(alias,maxf(.1,float(item.get("fps",8))))
		for i in count:
			var frame:=AtlasTexture.new()
			frame.atlas=texture
			frame.region=Rect2(Vector2(i*cell.x,0),Vector2(cell))
			for alias in aliases:out.add_frame(alias,frame)
	clips_cache[key]=out
	return out

# Match the previously approved V5 readable body volume, then retain its
# cumulative paid-stage growth. This is a uniform rendering scale, never a
# collision, logical range, raw-image edit or X/Y stretch.
# M12 only replacement with explicit resolver. No old-art fallback.
static func m12_replaces(key:String)->bool:
	return key.begins_with("bigmouth_") or key.begins_with("bell_") or key.begins_with("fog_") or key.begins_with("mushroom_")
static func actual_clips(m,key:String)->SpriteFrames:
	if m!=null and m.has_method("m12_active") and m.m12_active() and m12_replaces(key):
		return load("res://scripts/garden_guard/m14/generated/core/m12_form_view.gd").clips(key,true)
	return clips(key)
static func actual_spec(m,key:String)->Dictionary:
	if m!=null and m.has_method("m12_active") and m.m12_active() and m12_replaces(key):
		return load("res://scripts/garden_guard/m14/generated/core/m12_form_view.gd").battle_spec(key)
	return manifest.get(key,{})
static func visual_fit(key:String,kind:String,spec_override:Dictionary={})->float:
	if sizing_profile.is_empty():
		var src="res://data/m14/runtime/m45_v5_guard_scale.json"
		if FileAccess.file_exists(src):
			var d=JSON.parse_string(FileAccess.get_file_as_string(src))
			if d is Dictionary:sizing_profile=d
	var spec:Dictionary=spec_override if not spec_override.is_empty() else manifest.get(key,{})
	var ref:Dictionary=sizing_profile.get("actors",{}).get(kind,{})
	if ref.is_empty() or spec.is_empty():return 1.0
	var pixels:float=float(spec.get("idle_opaque_pixels",0))
	if pixels<=0.:return 1.0
	var ratio:=sqrt(float(ref.area)/pixels)
	if not spec_override.is_empty():return clampf(ratio,.72,1.35)
	# New artwork has different silhouette proportions. Don't enlarge a narrow
	# neck's wide wings until they fill neighbouring cells. The long A branch
	# was shorter than the approved base; the tall B2 antlers already read large.
	if kind=="deepseek":return clampf(ratio,.76,1.)
	if kind=="longneck":
		var bounds:Array=spec.get("idle_alpha_bounds",[])
		var max_height:float=float(ref.median_extent[1])/maxf(1.,float(bounds[3])-float(bounds[1]))*1.04 if bounds.size()==4 else 1.30
		return clampf(minf(ratio,max_height),1.,1.35)
	if kind=="fog" and key.begins_with("fog_runner"):return clampf(ratio,1.,1.18)
	if kind=="bigmouth" and key=="bigmouth_bump:1":return clampf(ratio,1.,1.05)
	if kind=="bell":return clampf(ratio,.95,1.)
	return 1.0

static func kind_is_revised_corgi(key:String,shape:Dictionary)->bool:
	return key.begins_with("bigmouth_") and shape.get("clips",{}).has("strike")

static func sync(actor,m,g:Dictionary,tier:int,old:int)->void:
	var adapter=actor.get_node_or_null("M8EvolutionBody")
	if adapter==null:
		if tier<=0 and g.actor!="fog":return
		adapter=new()
		adapter.name="M8EvolutionBody"
		adapter.body=actor
		adapter.model=m
		adapter.guard_id=int(g.id)
		adapter.old_frames=actor.sprite.sprite_frames
		adapter.old_foot=actor.foot_offset
		adapter.home_z=actor.sprite.z_index
		adapter.process_priority=8
		actor.add_child(adapter)
	var key:String=str(m.route_for(int(g.id)))+":"+str(tier) if tier>0 else ""
	# Keep progression and branch effects, but never replace a shop body.
	# Clearing the visual key lets unequipping restore the current tier.
	if actor.uses_m18_body():
		actor.sync_m18_form(str(m.route_for(int(g.id))) if tier>0 else "",tier)
		adapter.paid_stage=tier
		if not adapter.form_key.is_empty():
			adapter.form_key=""
			actor.set_meta("m8_art_ready",false)
			for flag in ["m12_v2_body","m12_v2_native_right","m12_v2_directions","m12_v2_hand"]:
				if actor.has_meta(flag):actor.remove_meta(flag)
			if actor.has_meta("m8_visual_fit"):
				var fit:float=actor.get_meta("m8_visual_fit")
				actor.sprite_factor/=fit
				actor.remove_meta("m8_visual_fit")
				if actor.has_meta("m45_v5_stage") and tier==old:
					actor.set_meta("m45_v5_stage",float(actor.get_meta("m45_v5_stage"))/fit)
			actor.idle_head_offset=INF
			actor.render_guard()
	elif key!=adapter.form_key:
		adapter.form_key=key
		adapter.paid_stage=tier
		var frames:=actual_clips(m,key) if tier>0 else null
		var shape:=actual_spec(m,key)
		var wants_v2:bool=tier>0 and m.has_method("m12_active") and m.m12_active() and load("res://scripts/garden_guard/m14/generated/core/m12_form_view.gd").is_v2_key(key)
		var v2:bool=wants_v2 and frames!=null
		if actor.has_meta("m12_missing_v2"):
			actor.remove_meta("m12_missing_v2")
			actor.sprite.show()
		if v2:
			actor.set_meta("m12_v2_body",true)
			actor.set_meta("m12_v2_native_right",bool(shape.native_right))
			actor.set_meta("m12_v2_hand",Vector2(shape.attack_origin[0],shape.attack_origin[1])-Vector2(64.,64.))
			var directions:Dictionary={}
			for pose in shape.clips:
				if not shape.clips[pose].has("native_right"):continue
				for alias in load("res://scripts/garden_guard/m14/generated/core/m12_form_view.gd").ALIASES.get(pose,[]):directions[StringName(alias)]=bool(shape.clips[pose].native_right)
			actor.set_meta("m12_v2_directions",directions)
		elif actor.has_meta("m12_v2_body"):
			actor.remove_meta("m12_v2_body");actor.remove_meta("m12_v2_native_right");actor.remove_meta("m12_v2_directions");actor.remove_meta("m12_v2_hand")
		adapter.form_foot=float(shape.get("foot",adapter.old_foot))
		if frames!=null:
			var form_fit:float=visual_fit(key,str(g.actor),actual_spec(m,key) if m.has_method("m12_active") and m.m12_active() and m12_replaces(key) else {})
			if kind_is_revised_corgi(key,shape):
				# E0's original 128px front idle silhouette: 3,644 pixels at alpha>48 on both skins.
				# Preserve existing fitting, unless smaller than the new E0 footprint. The
				# established 1.08 / 1.15 tier scale is composed once, afterwards by M2.
				var pixels:=float(shape.get("idle_opaque_pixels",0))
				if pixels>0.:form_fit=maxf(form_fit,1.15*sqrt(3644./pixels))
			actor.set_meta("m8_visual_fit",form_fit)
			# The inherited V5 sync already restored the raw stage on a
			# purchase. M2 consumes this adjusted visual scale exactly once.
			if actor.has_meta(&"m45_v5_stage"):
				actor.set_meta(&"m45_v5_stage",float(sizing_profile.tier_scale[tier])*form_fit)
			actor.sprite_factor*=form_fit
			actor.sprite.sprite_frames=frames
			actor.idle_head_offset=INF
			actor.foot_offset=adapter.form_foot
			actor.current_pose=""
			actor.render_guard()
		elif wants_v2:
			# The offline gate normally prevents entry. A corrupt direct engine run must not
			# present E0 or V1 as the purchased form. Do not mutate the unit or its receipts.
			actor.set_meta("m12_missing_v2",true)
			actor.sprite.hide()
			push_error("Approved M12 V2 evolution art failed to load: "+key)
		else:
			# Do not visually present a previous stage as a newly validated form.
			actor.sprite.sprite_frames=adapter.old_frames
			actor.idle_head_offset=INF
			actor.foot_offset=adapter.old_foot
			actor.current_pose=""
			actor.render_guard()
		actor.set_meta("m8_art_ready",frames!=null)
		if old>=0 and tier>old and not (m.has_method("m9_active") and m.m9_active()):
			adapter.phase_flash=0.0
			adapter.set_process(true)
			adapter.queue_redraw()
	elif tier>0 and actual_clips(m,key)!=null and actor.sprite.sprite_frames!=actual_clips(m,key):
		# Restoring costume/animation state must not put the old body back.
		actor.sprite.sprite_frames=actual_clips(m,key)
		actor.foot_offset=adapter.form_foot
		actor.current_pose=""
		actor.idle_head_offset=INF
		actor.render_guard()
	if g.actor=="fog":
		adapter.last_cloud=m.route_runtime_view(g.id).get("m8_cloud",{}) if g.hp>0 and not "frozen" in actor.statuses and m.state.battle.phase=="battle" and m.m8_enabled else {}
		adapter.set_process(true)
	elif adapter.phase_flash>=.65 and adapter.spark>=.30:adapter.set_process(false)

func confirmed_branch(event:Dictionary)->void:
	var row:Dictionary=event.get("m67_evidence",{})
	# Only a real branch grant/resolution at the current paid stage, never an aim,
	# charge, future push, canceled attack, or «healed» cue at full health.
	if row.get("proof","") not in ["realized","state_grant","marker_applied"] or not row.get("is_paid_effect",false) or float(row.get("value",0))<=0.0:return
	if int(row.get("required_tier",0))!=paid_stage or paid_stage<=last_real_stage:return
	last_real_stage=paid_stage
	natural_tint=body.sprite.self_modulate
	spark=0.0;set_process(true)

func _process(dt:float)->void:
	if not is_instance_valid(body):return
	var sprite:AnimatedSprite2D=body.sprite
	if spark<.30:
		spark=minf(.30,spark+dt)
		var tint:=Color("ffe0a3") if paid_stage>=2 else Color("d9f0c7")
		var amount:=.42 if body.reduced_motion else .7
		sprite.self_modulate=natural_tint.lerp(tint,sin(PI*spark/.30)*amount) if spark<.30 else natural_tint
		if spark>=.30 and phase_flash>=.65 and body.actor!="fog":set_process(false)
	if body.actor=="fog":
		# Move only the picture. Input, bar, hit anchor, targeting and selection use actor.position.
		var delta:=Vector2.ZERO
		if not last_cloud.is_empty():
			var cloud:=last_cloud
			var k:=int(model.state.battle.tick)
			var u:=clampf(float(k-int(cloud.start))/maxf(1.0,float(cloud.until)-float(cloud.start)),0.0,1.0)
			var dest:=Vector2(cloud.point)-Vector2(cloud.origin)
			match str(cloud.phase):
				"lift":delta=Vector2.UP*18.*smoothstep(0.,1.,u)
				"travel":delta=dest*smoothstep(0.,1.,u)+Vector2.UP*lerpf(18.,38.,u)
				"rain":delta=dest+Vector2.UP*38.
				"return":delta=(Vector2(cloud.get("from_point",cloud.point))-Vector2(cloud.origin)+Vector2.UP*38.)*(1.-smoothstep(0.,1.,u))
		# The actor computes per-pose position.y and animated scale. A local offset
		# (not a world position) survives its parent process and restores immediately.
		var foot_fix:float=body.current_foot_offset-form_foot if body.get_meta("m8_art_ready",false) else 0.
		var next_offset:=Vector2(delta.x/maxf(absf(sprite.scale.x),.001),delta.y/maxf(absf(sprite.scale.y),.001)+foot_fix)
		if not sprite.offset.is_equal_approx(next_offset):sprite.offset=next_offset
		# Flying picture legibility only; real actor foot, target and HP still use the original position.
		var above:=home_z+5 if not last_cloud.is_empty() else home_z
		if sprite.z_index!=above:sprite.z_index=above
	if phase_flash<.65:
		phase_flash=minf(.65,phase_flash+dt)
		queue_redraw()
		if phase_flash>=.65 and spark>=.30 and body.actor!="fog":set_process(false)

func _draw()->void:
	if phase_flash>=.65:return
	var t:=phase_flash/.65
	var tint:=Color("f1c065") if paid_stage==2 else Color("91c569")
	var alpha:=sin(PI*t)
	var calm:bool=body.reduced_motion
	var p:=Vector2(0,body.ground_y)
	var radius:=17. if calm else (lerpf(25.,8.,smoothstep(0.,.30,t)) if t<.30 else lerpf(8.,27.,smoothstep(.30,1.,t)))
	var contour:=PackedVector2Array()
	for i in 25:
		var axis:=Vector2.from_angle(TAU*i/24)
		contour.append(p+Vector2(axis.x*radius,axis.y*radius*.30))
	draw_polyline(contour,Color(tint,alpha*.96),2.,true)
	if not calm:
		for i in 5:
			var ang:=TAU*i/5
			var axis:=Vector2(cos(ang),sin(ang)*.4)
			var at:=p+axis*radius-Vector2(0,t*9.)
			draw_line(at,at+Vector2(-2,-5)*alpha,Color("fff3ce",alpha),2.,true)
