extends Control
## Active only on the genuine player host after its terms gate and save mount.
## A new view is mounted on travel; only progress/cycle live in the profile.
const Rules = preload("res://scripts/garden_guard/m21/gift_rules.gd")
const CLOSED = "res://assets/m21/gift/closed.png"
const READY = "res://assets/m21/gift/ready.png"
const ART := Vector2(64,54)
const QUIET_SCALE := .5
const QUIET_ALPHA := .5
const TAG := Rect2(4,48,56,21)
const GOLD := Color("edb956")
const PAPER := Color("fff2d1")
const INK := Color("583a27")
const Journal = preload("res://scripts/garden_guard/s5_ui_kit.gd")

class GiftButton extends Button:
	var alpha_mask:BitMap
	var artwork:TextureRect
	var art_rect:Rect2
	var tip_ref:WeakRef
	var style_hover:Callable
	func _make_custom_tooltip(_requested:String)->Object:
		# Godot owns the native popup and its timing. Keep only a weak link to our
		# own visible caption so stationary pointers never show the prior cycle.
		var note:=Label.new();note.name="M21GiftTooltipText";note.text=tooltip_text
		note.mouse_filter=Control.MOUSE_FILTER_IGNORE
		if style_hover.is_valid():style_hover.call(note,self)
		tip_ref=weakref(note)
		return note
	func refresh_hover(caption:String)->void:
		tooltip_text=caption
		var live:Label=tip_ref.get_ref() as Label if tip_ref!=null else null
		if not is_instance_valid(live) or live.is_queued_for_deletion() or live.text==caption:return
		var resize:=live.text.length()!=caption.length()
		live.text=caption
		if resize and style_hover.is_valid():style_hover.call(live,self)
	func dismiss_hover()->void:
		# The old full-size gift location is no longer an active hit region.
		# Retire only this button's engine-owned popup after a successful claim;
		# a real new hover of the quiet gift can open its current caption normally.
		var live:Label=tip_ref.get_ref() as Label if tip_ref!=null else null
		if is_instance_valid(live):
			var panel:=live.get_parent() as PopupPanel
			if is_instance_valid(panel) and panel.get_parent()==self:
				panel.hide()
				if not panel.is_queued_for_deletion():panel.queue_free()
		tip_ref=null
	func _has_point(p:Vector2)->bool:
		if TAG.has_point(p):return true
		if artwork!=null:p=artwork.get_transform().affine_inverse()*p
		if not art_rect.has_point(p) or alpha_mask==null:return false
		var xy:=Vector2i((p-art_rect.position)/art_rect.size*Vector2(alpha_mask.get_size()))
		return alpha_mask.get_bitv(xy.clamp(Vector2i.ZERO,alpha_mask.get_size()-Vector2i.ONE))

class Gleam extends Control:
	var phase:=0.
	var flash:=0.
	func _draw()->void:
		var center:=Vector2(32,28)
		var power:float=.88+.12*sin(phase*1.8)
		for i in range(9):
			draw_circle(center,34.-i*2.3,Color(1,.76,.29,(.021+.002*i)*power),true,-1,true)
		for i in 4:
			var a:float=phase*.5+i*1.58
			var p:=center+Vector2(cos(a)*28,sin(a)*21)
			var r:=1.6+1.3*pow(maxf(0.,cos(a*2.)),3.)
			draw_colored_polygon(PackedVector2Array([p+Vector2(0,-r*1.5),p+Vector2(r*.42,-r*.3),p+Vector2(r,0),p+Vector2(r*.32,r*.32),p+Vector2(0,r*1.5),p+Vector2(-r*.36,r*.3),p+Vector2(-r,0),p+Vector2(-r*.35,-r*.3)]),Color(1,.91,.55,.9))
		if flash>0:
			for i in 7:
				var a:float=float(i)*TAU/7-.3
				var r:=Vector2.from_angle(a)
				var p:=center+r*(21.+(1.-flash)*15.)
				draw_line(p,p+r*4.,Color(1,.83,.35,flash),2.,true)

var host
var app
var gift_button:GiftButton
var time_tag:Label
var picture:TextureRect
var sheen:Gleam
var time_chip:Panel
var textures:Array[Texture2D]=[]
var masks:Array[BitMap]=[]
var last_claim:Dictionary={}
var _last_ms:=0
var _last_saved_elapsed:=0
var _active:=false
var _save_needed:=false
var _save_failed:=false
var _retry_save_ms:=0
var _claimed_press:=false
var _pressed_cycle:=-1
var _state_painted:=-1
var _shown_sec:=-1
var _large:=false
var _anim:=0.
var _pop:=0.
var _last_draw_ms:=0
var _layout_ms:=-1
var _safety:Array[Rect2]=[]
var _embedded:=false
var _coin_target:Control
var _coin_texture:Texture2D

func install(owner_host,view)->void:
	host=owner_host;app=view;name="M21OnlineGift"
	# Scene order is after board/raw input handlers; STOP only on real painted ink.
	process_mode=Node.PROCESS_MODE_ALWAYS
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	z_index=120
	view.root.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme=app.ui_theme
	textures=[load(CLOSED) as Texture2D,load(READY) as Texture2D]
	for tex:Texture2D in textures:
		var mask:=BitMap.new()
		if tex!=null:
			var img:=tex.get_image()
			if img!=null:mask.create_from_image_alpha(img,.12)
		masks.append(mask)
	gift_button=GiftButton.new();gift_button.style_hover=app.tooltip_style.style_label
	gift_button.name="GiftButton";gift_button.flat=true
	gift_button.size=Vector2(64,69)
	gift_button.mouse_filter=Control.MOUSE_FILTER_STOP
	gift_button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	gift_button.focus_mode=Control.FOCUS_ALL
	for style:String in ["normal","hover","pressed","disabled","hover_pressed"]:
		gift_button.add_theme_stylebox_override(style,StyleBoxEmpty.new())
	gift_button.pressed.connect(_activate)
	add_child(gift_button)
	sheen=Gleam.new();sheen.mouse_filter=Control.MOUSE_FILTER_IGNORE;sheen.size=gift_button.size;gift_button.add_child(sheen)
	picture=TextureRect.new();picture.name="GiftArt";picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
	picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.size=ART;picture.pivot_offset=Vector2(32,47);picture.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	gift_button.add_child(picture);gift_button.artwork=picture
	time_chip=Panel.new();time_chip.name="TimeTicket";time_chip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	time_chip.position=TAG.position;time_chip.size=TAG.size;gift_button.add_child(time_chip)
	time_tag=Label.new();time_tag.name="Time";time_tag.mouse_filter=Control.MOUSE_FILTER_IGNORE
	time_tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;time_tag.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	time_tag.add_theme_color_override("font_color",INK)
	time_tag.add_theme_font_size_override("font_size",13);time_chip.add_child(time_tag)
	time_tag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_coin_target=app.main_view.coin_label
	_coin_texture=Journal.Journal.texture("color/coin")
	_last_ms=Time.get_ticks_msec();_active=_main()
	var state:=Rules.ensure(app.model.state.profile)
	_last_saved_elapsed=int(state.elapsed_ms)
	_embedded=true
	_mount_safety()
	_relayout()
	_sync()

func _main()->bool:
	return is_instance_valid(app) and host.app==app and not host.loading and not host.blocked and not app.quitting and app.model.state.mode=="main" and not app.arcade_hub_open and not app.card_stage and not app.card_cabinet_loading and app.arcade_source.is_empty() and not app.small_mode()

func _allowed()->bool:
	if not _active or app.modal_open or app.save_failure or host.store.blocked or app.store.blocked or app.minimized_to_tray or not app.main_view.is_visible_in_tree():return false
	if is_instance_valid(app.battle_result_effect) or app.manage_open():return false
	var guide=app.field_guide
	return not is_instance_valid(guide) or not is_instance_valid(guide.encounter_blocker) or not guide.encounter_blocker.is_visible_in_tree()

func _notification(what:int)->void:
	if what==NOTIFICATION_APPLICATION_PAUSED or what==NOTIFICATION_APPLICATION_RESUMED:
		_last_ms=Time.get_ticks_msec()

func _process(_delta:float)->void:
	if not _embedded or not is_instance_valid(host) or host.app!=app:return
	var now:=Time.get_ticks_msec()
	var running:=_main()
	var diff:=now-_last_ms
	_last_ms=now
	var state:=Rules.ensure(app.model.state.profile)
	# Only intervals bracketed by the active main campaign count. No wall clock,
	# and no focus reset. Do not backfill a loaded save with process uptime.
	if running and _active and Rules.advance(app.model.state.profile,diff):_save_needed=true
	var left_main:=_active and not running
	_active=running
	if abs(int(state.elapsed_ms)-_last_saved_elapsed)>=Rules.SAVE_EVERY_MS:_save_needed=true
	if left_main and int(state.elapsed_ms)!=_last_saved_elapsed:_save_needed=true
	if _save_needed and now>=_retry_save_ms and not host.loading and host.opened and not host.blocked:
		_save_needed=false
		if host.save_checkpoint():
			_last_saved_elapsed=int(state.elapsed_ms);_retry_save_ms=0;_save_failed=false
		else:
			# Do not retry a failed full save each frame. Preserve entitlement in RAM.
			_retry_save_ms=now+Rules.SAVE_EVERY_MS;_save_needed=true
			var first_failure:=not _save_failed
			_save_failed=true
			if first_failure and not app.quitting:app.notify("礼盒进度暂未保存，请检查存档后重试")
	var can_show:=_allowed()
	if visible!=can_show:visible=can_show
	if not visible:
		_claimed_press=false;_pressed_cycle=-1
		return
	_sync()
	if now-_layout_ms>=250:
		_relayout();_layout_ms=now
	if _state_painted==1 and now-_last_draw_ms>=33:
		var step:=clampf(float(now-_last_draw_ms)*.001,0.,.08)
		_last_draw_ms=now
		var reduced:bool=app.model.state.settings.reduced_motion
		if not reduced:
			_anim=fmod(_anim+step,TAU*10.)
			_pop=maxf(0.,_pop-step)
			var beat:=fmod(_anim,3.15)
			picture.rotation=.082*sin(beat*TAU*2.1)*sin(clampf(beat/.95,0.,1.)*PI) if beat<.95 else 0.
			picture.position.y=-5.*sin(PI*clampf(_pop/.35,0.,1.))
			picture.scale=Vector2(1.+.09*_pop/.35,1.-.075*_pop/.35)
			sheen.phase=_anim;sheen.flash=_pop/.35;sheen.queue_redraw()
		elif picture.rotation!=0. or picture.scale!=Vector2.ONE or picture.position.y!=0. or sheen.phase!=0.:
			_reset_art();sheen.queue_redraw()

func _sync()->void:
	var state:=Rules.ensure(app.model.state.profile)
	var next:=int(int(state.elapsed_ms)>=Rules.PERIOD_MS)
	var large:bool=app.model.state.settings.large_text
	if _state_painted!=next or _large!=large:
		_pop=.35 if _state_painted==0 and next==1 else 0.
		_reset_art()
		_state_painted=next;_large=large
		picture.texture=textures[next]
		var texture_size:=picture.texture.get_size() if picture.texture!=null else ART
		var fitted:=texture_size*minf(ART.x/maxf(1.,texture_size.x),ART.y/maxf(1.,texture_size.y))
		gift_button.art_rect=Rect2((ART-fitted)*.5,fitted)
		gift_button.alpha_mask=masks[next]
		# Both rendered ink and the true GUI/input transform follow the current state.
		gift_button.scale=Vector2.ONE if next else Vector2.ONE*QUIET_SCALE
		gift_button.modulate.a=1. if next else QUIET_ALPHA
		sheen.visible=next==1
		var paper:=StyleBoxFlat.new()
		paper.bg_color=Color("ffdc85") if next else PAPER
		paper.border_color=Color("b98643");paper.set_border_width_all(1);paper.set_corner_radius_all(8)
		paper.shadow_color=Color(.28,.14,.05,.23);paper.shadow_size=2;paper.shadow_offset=Vector2(0,1)
		time_chip.add_theme_stylebox_override("panel",paper)
		# A slightly larger source glyph keeps the half-size clock legible.
		time_tag.add_theme_font_size_override("font_size",(15 if large else 13) if next else (17 if large else 16))
		_shown_sec=-1;_anim=0.
		_relayout()
	var secs:=ceili(float(Rules.PERIOD_MS-int(state.elapsed_ms))*.001)
	if secs!=_shown_sec:
		_shown_sec=secs
		var caption:="领取" if next else "%02d:%02d"%[floori(secs/60.),secs%60]
		time_tag.text=caption
		gift_button.refresh_hover("收下 %d 金币"%Rules.COINS if next else "在线满 %d 分钟可领 %d 金币 · 还剩 %s"%[ceili(Rules.PERIOD_MS/60000.),Rules.COINS,caption])
		gift_button.accessibility_name="田园礼盒，"+gift_button.tooltip_text

func _reset_art()->void:
	picture.rotation=0.;picture.scale=Vector2.ONE;picture.position=Vector2.ZERO
	sheen.phase=0.;sheen.flash=0.

func _local_rect(c:Control)->Rect2:
	return get_global_transform_with_canvas().affine_inverse()*c.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,c.size)

func _mount_safety()->void:
	var view=app.main_view
	var board:Rect2=_local_rect(view.board)
	var offset:=board.position
	var home:Rect2=view.active_granary_layout().get("visible_rect",Rect2())
	if home.has_area():_safety.append(Rect2(offset+home.position,home.size))
	if view.has_method("q_roof_badge_obstacles") and app.model.has_method("m1_layout"):
		for obstacle:Dictionary in view.q_roof_badge_obstacles(app.model.m1_layout()):
			var box:Rect2=obstacle.rect
			_safety.append(Rect2(offset+box.position,box.size))
	var hp:Vector2=view.m1_warehouse_plate_center()
	_safety.append(Rect2(hp-Vector2(65,21),Vector2(130,42)))
	if app.model.state.battle.get("goal",{}).get("kind","")=="dual" and view.has_method("m32_basket_body"):
		for lane:int in 2:
			var b:Dictionary=view.m32_basket_body(lane)
			_safety.append(Rect2(offset+Vector2(b.body.position),b.body.size))
			_safety.append(Rect2(offset+Vector2(b.bar)-Vector2(55,18),Vector2(110,36)))

func _relayout()->void:
	var view=app.main_view
	var edge:Vector2=_local_rect(view.board).position
	var protected:=_safety.duplicate()
	for c in [view.objective_hud,view.throw_preview,view.route_upgrade_icon,view.route_upgrade_hover,view.sluice_status,view.guard_tip]:
		if is_instance_valid(c) and c.is_visible_in_tree():protected.append(_local_rect(c))
	if is_instance_valid(view.phase_title) and view.phase_title.is_visible_in_tree():
		protected.append(_local_rect(view.phase_title.get_parent()))
	if is_instance_valid(view.hint_icon) and view.hint_icon.is_visible_in_tree():protected.append(_local_rect(view.hint_icon))
	var raid=view.raid_overlay
	if is_instance_valid(raid) and is_instance_valid(raid.paper) and raid.paper.is_visible_in_tree():protected.append(_local_rect(raid.paper))
	var outpost=view.outpost_banner
	if is_instance_valid(outpost) and outpost.is_visible_in_tree():
		var box:Rect2=outpost._card_rect() if outpost.close_btn.visible else outpost._pill_rect()
		protected.append(get_global_transform_with_canvas().affine_inverse()*outpost.get_global_transform_with_canvas()*box)
	var boss=view.boss_alert
	if is_instance_valid(boss) and boss.is_visible_in_tree():
		if boss.has_method("_banner_rect") and not boss.active_alert.is_empty():
			protected.append(get_global_transform_with_canvas().affine_inverse()*boss.get_global_transform_with_canvas()*boss._banner_rect())
		elif is_instance_valid(boss.recall_btn) and boss.recall_btn.visible:protected.append(_local_rect(boss.recall_btn))
	if is_instance_valid(app.field_guide) and app.field_guide.is_visible_in_tree():
		var guide=app.field_guide
		if is_instance_valid(guide.bubble) and guide.bubble.is_visible_in_tree():protected.append(_local_rect(guide.bubble))
		if guide.anchor.has_area() and guide.anchor.size.x<400:
			protected.append(get_global_transform_with_canvas().affine_inverse()*guide.get_global_transform_with_canvas()*guide.anchor)
	# The grid begins at board y=60. Keep the label above it, never reserve a cell.
	# A free horizontal interval starts at the left border or immediately
	# after a protected rectangle. Check all such boundaries (not a coarse
	# grid of guesses) so even a single slot on a crowded boss/escort map works.
	# Quiet state uses the outermost legal corner; ready state retains its
	# previous prominent placement. Measure the actual transformed footprint.
	if _state_painted==0 and _place_if_free(Vector2(2.,edge.y-10.),protected):return
	var footprint:=gift_button.size*gift_button.scale
	var candidates:Array[float]=[6.]
	var limit:float=view.board.size.x-footprint.x-4.
	for box:Rect2 in protected:
		var after:=ceilf(box.end.x-edge.x+2.)
		if after>6 and after<=limit:candidates.append(after)
	candidates.sort()
	for x:float in candidates:
		if _place_if_free(edge+Vector2(x,-10),protected):return
	# A centered boss alert and the ranged panel can fill the whole sky band.
	# Try the screen lip first (also entirely above the deployment grid).
	if _place_if_free(Vector2(2,edge.y-10),protected):return
	# The formal 15x8 M1 grid spans local x=32..872. The right-hand 88px
	# is non-deployable even on a completely empty board. Use ONLY that gutter
	# for a vertical fallback, never hide/disable a pad, cover a road cell or
	# preempt a right click on a defender. Port and warehouse ink remain reserved.
	var grid_right:=32.+15.*56.
	var lo:float=edge.x+grid_right+2.
	var hi:float=edge.x+view.board.size.x-footprint.x-2.
	var max_y:float=edge.y+view.board.size.y-footprint.y-4.
	var xs:Array[float]=[lo,hi]
	var ys:Array[float]=[edge.y-10.]
	for box:Rect2 in protected:
		var bx:=ceilf(box.end.x+2.)
		var by:=ceilf(box.end.y+2.)
		if bx>=lo and bx<=hi:xs.append(bx)
		if by>=edge.y-10 and by<=max_y:ys.append(by)
	ys.sort();xs.sort()
	for y:float in ys:
		for x:float in xs:
			if x>=lo and x<=hi and _place_if_free(Vector2(x,y),protected):return
	gift_button.hide()

func _place_if_free(p:Vector2,protected:Array)->bool:
	var r:=Rect2(p,gift_button.size*gift_button.scale).grow(1)
	if not Rect2(Vector2.ZERO,size).encloses(r):return false
	for box:Rect2 in protected:
		if box.has_area() and r.intersects(box):return false
	gift_button.position=p;gift_button.show();return true

func _input(event:InputEvent)->void:
	if not _embedded or not visible or not _main() or not _allowed() or not gift_button.is_visible_in_tree():return
	if not event is InputEventMouseButton or event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:return
	var local:Vector2=gift_button.get_global_transform_with_canvas().affine_inverse()*event.position
	var hit:=gift_button._has_point(local)
	if event.button_index==MOUSE_BUTTON_RIGHT:
		if hit:get_viewport().set_input_as_handled()
		return
	if event.pressed:
		_claimed_press=hit
		if not hit:return
		_pressed_cycle=int(Rules.ensure(app.model.state.profile).cycle)
		get_viewport().set_input_as_handled()
	elif _claimed_press:
		_claimed_press=false
		get_viewport().set_input_as_handled()
		if hit:_activate()
		_pressed_cycle=-1
	elif hit:get_viewport().set_input_as_handled()

func _activate()->void:
	if not _main() or not _allowed() or not gift_button.is_visible_in_tree():return
	var state:=Rules.ensure(app.model.state.profile)
	if int(state.elapsed_ms)<Rules.PERIOD_MS:
		app.notify(gift_button.tooltip_text);return
	var expected:=_pressed_cycle if _pressed_cycle>=0 else int(state.cycle)
	# The successful claim immediately shrinks/moves the widget. Capture its
	# actual ready-state origin first so flying coins emerge from the old box.
	var coin_start:=gift_button.get_transform()*Vector2(32,24)
	last_claim=Rules.claim(app.model,expected)
	if not last_claim.ok:
		if last_claim.reason=="store":app.notify("礼盒领取未保存，奖励仍在，请重试")
		return
	_last_ms=Time.get_ticks_msec();_last_saved_elapsed=0;_save_failed=false;_save_needed=false;_retry_save_ms=0
	_sync()
	gift_button.dismiss_hover()
	var actual:=int(last_claim.applied)
	var pending:=int(last_claim.pending)
	# Native observer owns the wallet number and amount float; a cap is not a +500.
	app.show_resource_changes()
	if pending>0:app.notify("礼盒到账 %d 金币，%d 金币已记入待领"%[actual,pending])
	if actual>0:
		app.desktop_view.play_arcade_coin_tick(1.04)
		if not app.model.state.settings.reduced_motion:_fly_coins(coin_start)
	if not app.model.state.settings.reduced_motion:
		var bounce:=picture.create_tween()
		picture.scale=Vector2(.89,.92)
		bounce.tween_property(picture,"scale",Vector2.ONE,.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _fly_coins(start:Vector2)->void:
	var finish:=_local_rect(_coin_target).get_center()
	for index:int in 5:
		var icon:=TextureRect.new()
		icon.name="GiftCoin";icon.mouse_filter=Control.MOUSE_FILTER_IGNORE;icon.texture=_coin_texture
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.size=Vector2(16,16);icon.pivot_offset=icon.size*.5
		icon.position=start-icon.pivot_offset;icon.modulate.a=0;add_child(icon)
		var bend:=Vector2(start.x+(finish.x-start.x)*.45+index*5,minf(start.y,finish.y)-24-index*2)
		var travel:=icon.create_tween()
		travel.tween_interval(float(index)*.045)
		travel.tween_method(func(t:float)->void:
			icon.modulate.a=clampf(t*10.,0.,1.)
			icon.position=start.bezier_interpolate(bend,bend,finish,t)-icon.pivot_offset
			icon.scale=Vector2.ONE*(1.-.24*t),0.,1.,.58).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		travel.tween_callback(icon.queue_free)
