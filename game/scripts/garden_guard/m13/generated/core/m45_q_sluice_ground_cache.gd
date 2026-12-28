extends Node2D
## Generated M13 runtime projection; source of truth: tests/m45_q_sluice_ground_cache.gd
## A Q-only draw-command cache for the original opaque road/ground surface.
## Reuse exact pixels at native, integral canvas coordinates; show the original
## surface immediately at any other pixel transform (including window resize).
## World geometry, touch effects, water shader, props, critters are independent.
const BOX:=Vector2i(960,540)
var original:Node2D
var host:Control
var visual_key:Array=[]
var updates:=0
var reused_draws:=0
var painter:SubViewport
var display:Sprite2D
var cached:=false
var draws:=0
var native_abandoned:=false
var activated_once:=false
var stable_frames:=0
var skipped_reason:=""

func mount(owner:Control,item:Node2D)->void:
	original=item
	host=owner
	position=item.position
	show_behind_parent=item.show_behind_parent
	z_index=item.z_index
	var index:=item.get_index()
	owner.add_child(self);owner.move_child(self,index)
	original.reparent(self,false)
	original.position=Vector2.ZERO;original.show_behind_parent=false;original.z_index=0
	painter=SubViewport.new()
	painter.name="NativeGroundPixelCache"
	painter.size=BOX
	painter.disable_3d=true
	painter.transparent_bg=true
	painter.render_target_clear_mode=SubViewport.CLEAR_MODE_ALWAYS
	painter.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(painter)
	display=Sprite2D.new();display.name="ExactGroundPixels"
	display.centered=false;display.texture=painter.get_texture()
	display.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	display.hide();add_child(display)
	original.draw.connect(_original_redrawn)
	original.visibility_changed.connect(_visibility)
	# The launcher may set its real root size after building this view.
	# Wait for the first aligned native frame instead of abandoning early.

func can_cache()->bool:
	var vp:=get_viewport()
	if vp==null:return false
	# The root's canvas_items stretch uses a final viewport transform. Do not
	# rasterize at a lower resolution nor shift a subpixel sampling lattice.
	var transform_:=vp.get_final_transform()*get_global_transform_with_canvas()
	return transform_.x.is_equal_approx(Vector2.RIGHT) and transform_.y.is_equal_approx(Vector2.DOWN) and transform_.origin.is_equal_approx(transform_.origin.round())

func set_cached(value:bool)->void:
	if cached==value:return
	cached=value
	if cached:activated_once=true
	if cached:
		visual_key=[]
		original.reparent(painter,false)
		original.position=Vector2.ZERO
		_refresh_pixels()
		original.queue_redraw()
	else:
		display.hide()
		original.reparent(self,false)
		original.position=Vector2.ZERO
		original.queue_redraw()
		painter.render_target_update_mode=SubViewport.UPDATE_DISABLED
	_visibility()

# The native draw calls the wetland callback ONLY in campaign_wetland<0
# or campaign_wetland==1 && !external_wet_art branches. A formal automatic
# sluice uses the separate live ContinuousSluiceWater shader instead. Summer
# demo still requests periodic redraws of the unreachable callback's owner.
func ribbon_static()->bool:
	var river=host.get("sluice_river")
	return bool(original.external_wet_art) and int(original.campaign_wetland)>=0 and is_instance_valid(river) and river.visible and river.shader_material!=null

func _dynamic()->bool:
	if original.vista_touch.feedback!=null or original.uses_terrain_sprites:return true
	return not ribbon_static()

func _key()->Array:
	# Native route setup rebuilds road, shoulder and detail meshes. Include
	# theme/material selection and lane content; no prior draw is skipped when
	# actual static inputs change. The water and all prop layers stay outside.
	return [original.surface_id,original.visual_theme_id,original.road_mesh,original.shoulder_mesh,original.road_detail_mesh,
		hash(original.theme),hash(original.lanes),original.campaign_wetland,original.external_wet_art]

func _refresh_pixels()->void:
	visual_key=_key()
	updates+=1
	painter.render_target_update_mode=SubViewport.UPDATE_ONCE

func _original_redrawn()->void:
	draws+=1
	if cached:
		if _dynamic() or _key()!=visual_key:_refresh_pixels()
		else:reused_draws+=1

func _visibility()->void:
	display.visible=cached and original.visible

func _process(_dt:float)->void:
	# Switch only once to the direct painter after resizing; the next normal
	# view rebuild can enable a fresh native cache at its own transform.
	var dynamic:=_dynamic()
	if cached and (not can_cache() or dynamic):
		skipped_reason="dynamic terrain" if dynamic else "non-native pixel transform"
		set_cached(false)
		# Initial resize before the first draw should still allow the settled
		# native 1280×720 window to cache. A visible cached canvas never
		# repeatedly changes rendering arms while the user resizes.
		native_abandoned=draws>0
	elif not cached and not native_abandoned:
		if not dynamic and can_cache():
			stable_frames+=1
			if stable_frames>=5:set_cached(true)
		else:stable_frames=0

func receipt()->Dictionary:
	var tr:=get_viewport().get_final_transform()*get_global_transform_with_canvas()
	return {"transform":str(tr),"viewport":str(get_viewport().get_visible_rect()),"can_cache":can_cache(),"cached":cached,
		"draws":draws,"native_abandoned":native_abandoned,"activated_once":activated_once,"skipped_reason":skipped_reason,
		"terrain_sprites":original.uses_terrain_sprites,"touch":original.vista_touch.feedback!=null,"wet_ripple":original.wetland_ripple_draw.is_valid(),
		"actual_wetland":original.campaign_wetland,"external_wet_art":original.external_wet_art,"ribbon_static":ribbon_static(),
		"active_shader":is_instance_valid(host.get("sluice_river")),"render_updates":updates,"redundant_requests":reused_draws}

