extends "res://scripts/garden_guard/m14/generated/core/m67_map_view.gd"
## M14 presentation only. A is the unchanged inherited renderer. Keep all original paint commands.
var m14_enabled:=false
var m14_hint_hits:=0
var m14_cue_scheduled:=0
var m14_cue_retained:=0
var m14_old_stamps:Dictionary={}
var m14_world:Dictionary={}
var m14_home_region:=""
var m14_skin:=""
var m14_owned:=false
var m14_home_spec:Dictionary={}

# Read the very same first idle frame as ActorView. Many identical newly spawned
# actors previously forced a GPU->CPU atlas readback and alpha scan on the first HUD use.
# Keys use the actual Texture2D identity (not role or filename). No source textures are retained.
var m14_metrics:Dictionary={}
var m14_head_hits:=0
var m14_head_reads:=0
func m14_invalidate_texture(id:int)->void:
	m14_metrics.erase(id)
func m14_measure_head(tex:Texture2D)->float:
	if tex is ViewportTexture:return Actor.actual_idle_head_offset(tex)
	var id:=tex.get_instance_id()
	if m14_metrics.has(id):
		var row:Dictionary=m14_metrics[id]
		if row.ref.get_ref()==tex:
			m14_head_hits+=1
			return float(row.offset)
		m14_metrics.erase(id)
	var offset:=Actor.actual_idle_head_offset(tex)
	m14_head_reads+=1
	if is_inf(offset):return offset
	var clear:=m14_invalidate_texture.bind(id)
	if not tex.changed.is_connected(clear):tex.changed.connect(clear,CONNECT_ONE_SHOT)
	if tex is AtlasTexture and tex.atlas!=null and not tex.atlas.changed.is_connected(clear):
		tex.atlas.changed.connect(clear,CONNECT_ONE_SHOT)
	if m14_metrics.size()>=256:
		# A safety bound on remembered measurements, never a limit on displayed actors.
		for k in m14_metrics.keys():
			if m14_metrics[k].ref.get_ref()==null:m14_metrics.erase(k)
		if m14_metrics.size()>=256:m14_metrics.erase(m14_metrics.keys()[0])
	m14_metrics[id]={"ref":weakref(tex),"offset":offset}
	return offset

func m14_set_render(value:bool)->void:
	m14_enabled=value
	m14_actor_measure=Callable(self,"m14_measure_head") if value else Callable()
	for actor in nodes.values():
		if is_instance_valid(actor):actor.m14_head_metric=m14_actor_measure
	m14_present_policy=Callable(self,"m14_refresh_cue") if value else Callable()
	m14_old_stamps.clear()
	m14_world={}
	for layer in [entry_cues,chestnut_cues,mechanism_cues,controls]:
		if is_instance_valid(layer):layer.queue_redraw()

func active_granary_spec()->Dictionary:
	if not m14_enabled or not m32_active():return super.active_granary_spec()
	var layout:Dictionary=app.model.m1_layout()
	if layout.get("scenery","")!="B2":return super.active_granary_spec()
	var region:=str(layout.region)
	var profile:Dictionary=app.model.state.profile
	var equipped:=LandmarkHomes.equipped_skin_id(profile,region)
	var owned:bool=not equipped.is_empty() and equipped in profile.get("cosmetics",{}).get("owned",[])
	if m14_home_spec.is_empty() or region!=m14_home_region or equipped!=m14_skin or owned!=m14_owned:
		m14_home_spec=super.active_granary_spec()
		m14_home_region=region;m14_skin=equipped;m14_owned=owned
	return m14_home_spec

func draw_sluice_plaque()->void:
	if not m14_enabled or not m32_active() or not m1_on() or not is_instance_valid(m3_goal_ink):
		super.draw_sluice_plaque();return
	var b:Dictionary=app.model.state.battle
	if b.has("sluice_lane") or b.has("sluice_auto"):
		# M3's world-anchored plate ignores center and draws once on its dedicated CanvasItem.
		# Its own geometry is calculated by the real retained layer when scale, position or health changes.
		draw_goal_health(Vector2.ZERO,b.hp,10)

func _sync_hints(pointer:Vector2)->void:
	if not m14_enabled or not is_instance_valid(hint_icon):
		super._sync_hints(pointer);return
	var b:Dictionary=app.model.state.battle
	var tag:Control=phase_title.get_parent()
	hint_icon.position=tag.position+Vector2(tag.size.x-32,4)
	var phase:=str(b.get("phase",""))
	var expanded:bool=(phase=="prep" and int(b.wave)==0) or (hint_icon.get_global_rect().has_point(pointer) and not app.modal_open) or phase not in ["prep","battle"]
	# M45 set these to 100 then M67 immediately set them back to 22 every frame:
	# both writes dirty the native CanvasItem ordering, even when nothing visible changes.
	tag.z_index=22;hint_icon.z_index=23
	tag.visible=expanded and not app.modal_open
	hint_icon.visible=not expanded and not app.modal_open
	if hint_icon.visible:hint_icon.get_child(0).texture=phase_icon.texture
	if is_instance_valid(objective_hud):
		objective_hud.z_index=22
		var four:bool=b.get("mechanics",{}).get("escort",{}).get("schedule_mode","")=="seven_waves_four_segments"
		objective_hud.visible=(expanded or (four and phase=="prep")) and not app.modal_open and not app.small_mode() and b.get("goal",{}).get("kind","")=="escort"
	if is_instance_valid(raid_overlay) and is_instance_valid(raid_overlay.paper):
		raid_overlay.paper.z_index=22
		if raid_overlay.visible:
			raid_overlay.paper.visible=(expanded or raid_overlay.north.visible or raid_overlay.direction!="") and not app.modal_open and not app.wave_outro_active()
			raid_overlay.self_modulate.a=0. if phase=="battle" else 1.
			for i in raid_overlay.badges.size():
				var badge:Label=raid_overlay.badges[i]
				badge.visible=phase=="prep"
				if i<raid_overlay.centers.size():badge.position=raid_overlay.centers[i]+Vector2(-38,37)
	m14_hint_hits+=1

func m14_refresh_cue(layer:Node2D,kind:String)->void:
	# Retain only a provably empty display-list. If a single element could emit
	# geometry, execute the unmodified painter on EVERY original render frame;
	# this covers same-tick inputs, transient position/actor changes and casts.
	var b:Dictionary=app.model.state.battle
	if not is_same(m14_world,b):
		m14_world=b;m14_old_stamps.clear()
	if not layer.visible:
		m14_old_stamps.erase(kind);return
	var live:bool=b.get("phase","")!="battle"
	if not live:
		match kind:
			"mechanism":
				var mechanics:Dictionary=b.get("mechanics",{})
				live=mechanics.has("boss") or mechanics.has("escort")
			"throw":
				live=throw_preview.button_pressed or not b.get("seed_projectiles",[]).is_empty()
				if not live:
					for e:Dictionary in b.enemies:
						if e.has("throw_damage") and e.hp>0 and int(e.get("throw_at",-1))>=0:
							live=true;break
			"chestnut":
				live=not b.get("ember_shots",[]).is_empty()
				if not live:
					for e:Dictionary in b.enemies:
						if e.actor==app.model.Balance.CHESTNUT and e.hp>0 and int(e.get("ember_at",-1))>=int(b.tick):
							live=true;break
				if not live:
					for g:Dictionary in b.guardians:
						if g.hp>0 and int(g.get("ember_until",-1))>=int(b.tick):
							live=true;break
			_:live=true
	if live:
		m14_old_stamps.erase(kind);layer.queue_redraw();m14_cue_scheduled+=1;return
	# On transitions or rebuild issue one redraw to clear potentially previous
	# telegraphs before retaining an empty list. Never reuse a different node.
	var id:=layer.get_instance_id()
	if m14_old_stamps.get(kind,0)==id:
		m14_cue_retained+=1;return
	m14_old_stamps[kind]=id
	layer.queue_redraw();m14_cue_scheduled+=1
