extends SceneTree
## Read-only production assets; edits are saved as an explicit review draft.
const Library = preload("res://scripts/garden_guard/art_library.gd")
const Visuals = preload("res://scripts/garden_guard/s5_cosmetic_visuals.gd")
const Catalog = preload("res://scripts/garden_guard/s5_cosmetics.gd")
var library = Library.new()
var visuals = Visuals.new(library)
var catalog = Catalog.new()
var keys: OptionButton
var clips: OptionButton
var heads: OptionButton
var auras: OptionButton
var anchor_kind: OptionButton
var layer: OptionButton
var controls: Dictionary = {}
var timeline: HSlider
var mask_toggle: CheckBox
var palette_toggle: CheckBox
var stage: Control
var body: AnimatedSprite2D
var marker: Polygon2D
var mask: Sprite2D
var frame_label: Label
var status: Label
var index = 0
var elapsed = 0.0
var playing = false
var dragging = false
var zoom = 2.0
var draft_path: String
var source_hash: String

func _initialize() -> void: call_deferred("build")
func text(parent: Node, value: String) -> Label:
	var node = Label.new(); node.text = value; parent.add_child(node); return node
func button(parent: Node, value: String, action: Callable) -> Button:
	var node = Button.new(); node.text = value; node.pressed.connect(action); parent.add_child(node); return node
func select(parent: Node) -> OptionButton:
	var node = OptionButton.new(); node.size_flags_horizontal = Control.SIZE_EXPAND_FILL; parent.add_child(node); return node
func key() -> String: return keys.get_item_metadata(keys.selected)
func parts() -> PackedStringArray: return key().split("/")
func clip() -> String: return clips.get_item_text(clips.selected)
func pose() -> Dictionary: return visuals.config.poses[key()][clip()][str(index)]
func slot() -> String: return "head" if anchor_kind.selected == 0 else "aura"
func build() -> void:
	var args = OS.get_cmdline_user_args()
	draft_path = args[0] if not args.is_empty() else ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir().path_join("research/garden-guard/shop/anchor_draft.json")
	source_hash = FileAccess.get_file_as_string("res://data/s5_cosmetic_art.json").sha256_text()
	if FileAccess.file_exists(draft_path):
		var saved = JSON.parse_string(FileAccess.get_file_as_string(draft_path))
		if saved is Dictionary and saved.get("source_sha256") == source_hash and saved.get("poses") is Dictionary: visuals.config.poses = saved.poses
	root.title = "商城配饰适配 · 锚点与局部染色遮罩"
	root.size = Vector2i(1120,760)
	var base = MarginContainer.new(); root.add_child(base); base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]: base.add_theme_constant_override("margin_"+edge,16)
	var theme = Theme.new(); theme.default_font = load("res://assets/fonts/noto_sans_cjk_sc_regular.otf"); theme.default_font_size = 17; base.theme = theme
	for type in ["Label","Button","OptionButton","CheckBox","SpinBox","LineEdit","PopupMenu"]:
		for color in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]: theme.set_color(color,type,Color("493126"))
		for state in ["normal","hover","pressed","focus","panel"]:
			var style=StyleBoxFlat.new(); style.bg_color=Color("fff9ed") if state not in ["hover","pressed"] else Color("e2ebd3"); style.border_color=Color("b9a58b"); style.set_border_width_all(1); style.set_corner_radius_all(5); style.set_content_margin_all(5); theme.set_stylebox(state,type,style)
	var layout = HBoxContainer.new(); layout.add_theme_constant_override("separation",20); base.add_child(layout)
	var scroll = ScrollContainer.new(); scroll.custom_minimum_size.x = 355; scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; layout.add_child(scroll)
	var form = VBoxContainer.new(); form.size_flags_horizontal = Control.SIZE_EXPAND_FILL; form.add_theme_constant_override("separation",8); scroll.add_child(form)
	text(form,"商城美术适配")
	keys = select(form)
	var names = {"bigmouth":"大嘴","claude":"Claude","slime":"史莱姆","armadillo":"犰狳"}
	var choices = visuals.config.poses.keys(); choices.sort()
	for value in choices:
		var p = value.split("/")
		keys.add_item(names[p[0]]+" · "+("默认" if p[1]=="default" else "新皮肤")+" · "+("生活" if p[2]=="life" else "战斗"))
		keys.set_item_metadata(keys.item_count-1,value)
	keys.item_selected.connect(func(_i): change_look())
	clips = select(form); clips.item_selected.connect(func(_i): index=0; elapsed=0; render())
	heads = select(form); heads.item_selected.connect(func(_i): render())
	auras = select(form); auras.add_item("无悬浮配饰"); auras.set_item_metadata(0,"")
	for item in catalog.items:
		if item.slot=="aura": auras.add_item(item.name); auras.set_item_metadata(auras.item_count-1,item.id)
	auras.item_selected.connect(func(_i): render())
	frame_label = text(form,"")
	timeline = HSlider.new(); timeline.step=1; form.add_child(timeline)
	timeline.value_changed.connect(func(value): playing=false; index=int(value); elapsed=0; render())
	var transport = HBoxContainer.new(); form.add_child(transport)
	button(transport,"上一帧",func(): advance(-1))
	button(transport,"播放/暂停",func(): playing=not playing)
	button(transport,"下一帧",func(): advance(1))
	button(form,"复制上一帧的当前锚点",copy_previous)
	anchor_kind = select(form); anchor_kind.add_item("头部锚点"); anchor_kind.add_item("悬浮中心"); anchor_kind.item_selected.connect(func(_i): render())
	for field in ["x","y","angle","scale_x","scale_y"]:
		var row = HBoxContainer.new(); form.add_child(row)
		var caption = text(row,{"x":"横坐标","y":"纵坐标","angle":"角度","scale_x":"水平比例","scale_y":"垂直比例"}[field]); caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var spin = SpinBox.new(); spin.custom_minimum_size.x=135; spin.min_value=.1 if field.begins_with("scale") else -180; spin.max_value=3 if field.begins_with("scale") else 180; spin.step=.05 if field.begins_with("scale") else .1; row.add_child(spin)
		controls[field]=spin; spin.value_changed.connect(func(_value): edit())
	layer = select(form); layer.add_item("角色前方"); layer.add_item("角色后方"); layer.item_selected.connect(func(_i): edit())
	mask_toggle = CheckBox.new(); mask_toggle.text="显示当前帧的配色遮罩"; form.add_child(mask_toggle); mask_toggle.toggled.connect(func(_value): render())
	palette_toggle = CheckBox.new(); palette_toggle.text="预览正式配色商品"; form.add_child(palette_toggle); palette_toggle.toggled.connect(func(_value): render())
	text(form,"预览放大倍率")
	var magnify = HSlider.new(); magnify.min_value=1; magnify.max_value=4; magnify.step=.25; magnify.value=2; form.add_child(magnify); magnify.value_changed.connect(func(value): zoom=value; render())
	button(form,"扫描全部动作的缺失数据",scan)
	button(form,"保存适配草稿",save_draft)
	status = text(form,"拖动青色锚点调整位置。\n保存只写草稿，不改正式素材或审核基线。")
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	stage = Control.new(); stage.size_flags_horizontal=Control.SIZE_EXPAND_FILL; stage.mouse_filter=Control.MOUSE_FILTER_STOP; layout.add_child(stage)
	var background = ColorRect.new(); background.color=Color("f1e5cc"); background.mouse_filter=Control.MOUSE_FILTER_IGNORE; stage.add_child(background); background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body = AnimatedSprite2D.new(); stage.add_child(body)
	mask = Sprite2D.new()
	var shader = Shader.new(); shader.code="shader_type canvas_item; void fragment(){COLOR=vec4(0.1,0.8,0.3,texture(TEXTURE,UV).r*0.55);}"
	var material = ShaderMaterial.new(); material.shader=shader; mask.material=material; body.add_child(mask)
	marker = Polygon2D.new(); marker.polygon=PackedVector2Array([Vector2(-4,-1),Vector2(-1,-1),Vector2(-1,-4),Vector2(1,-4),Vector2(1,-1),Vector2(4,-1),Vector2(4,1),Vector2(1,1),Vector2(1,4),Vector2(-1,4),Vector2(-1,1),Vector2(-4,1)]); marker.color=Color("008c98"); body.add_child(marker)
	stage.gui_input.connect(pointer); stage.resized.connect(render)
	change_look()
	process_frame.connect(tick)
	if "--self-test" in args: call_deferred("self_test")

func change_look() -> void:
	playing=false; index=0; elapsed=0
	clips.clear()
	for name in visuals.config.poses[key()]:
		clips.add_item(name)
		if name=="idle": clips.select(clips.item_count-1)
	heads.clear(); heads.add_item("无头部配饰"); heads.set_item_metadata(0,"")
	for item in catalog.items:
		if item.slot=="head" and parts()[0] in item.targets: heads.add_item(item.name); heads.set_item_metadata(heads.item_count-1,item.id)
	if heads.item_count>1: heads.select(1)
	anchor_kind.select(1 if parts()[0]=="armadillo" else 0)
	render()
func render() -> void:
	if stage==null or keys.item_count==0 or clips.item_count==0: return
	var p = parts()
	var outfit: Dictionary={}
	if p[1]!="default": outfit.skin=str(p[1])
	if heads.selected>0: outfit.head=heads.get_item_metadata(heads.selected)
	if auras.selected>0: outfit.aura=auras.get_item_metadata(auras.selected)
	if palette_toggle.button_pressed: outfit.color=str(p[0])+"_palette"
	if body.has_meta("cosmetic_rig"): body.get_meta("cosmetic_rig").suspended=true
	body.sprite_frames=visuals.frames(p[0],p[2],outfit)
	index=clampi(index,0,body.sprite_frames.get_frame_count(clip())-1)
	body.play(clip()); body.set_frame_and_progress(index,0); body.pause()
	body.position=stage.size*.5
	body.scale=Vector2.ONE*zoom*(library.life_render_scale(p[0]) if p[2]=="life" else 1.0)
	visuals.apply(body,p[0],p[2],outfit,true)
	body.get_meta("cosmetic_rig").suspended=false
	body.get_meta("cosmetic_rig").sync_pose()
	var actual=body.sprite_frames.get_frame_texture(clip(),index)
	var units=actual.get_width()/128.0
	var current=pose().get(slot(),{})
	marker.visible=current.has("position")
	if marker.visible: marker.position=Vector2(current.position[0],current.position[1])*units; marker.scale=Vector2.ONE*units
	for field in controls: controls[field].editable=marker.visible and (slot()=="head" or field in ["x","y"])
	layer.disabled=slot()!="head" or not marker.visible
	var point=current.get("position",[0,0]); var scale=current.get("scale",[1,1])
	for field in controls: controls[field].set_value_no_signal({"x":point[0],"y":point[1],"angle":current.get("rotation_deg",0),"scale_x":scale[0],"scale_y":scale[1]}[field])
	layer.select(1 if current.get("layer", "front")=="behind" else 0)
	timeline.max_value=body.sprite_frames.get_frame_count(clip())-1; timeline.set_value_no_signal(index)
	frame_label.text="%s · %d/%d · %.1f FPS" % [clip(),index+1,int(timeline.max_value)+1,body.sprite_frames.get_animation_speed(clip())]
	mask.visible=mask_toggle.button_pressed
	if mask.visible:
		var atlas=AtlasTexture.new(); atlas.atlas=visuals.texture(visuals.config.masks[key()][clip()]); atlas.region=Rect2(index*actual.get_width(),0,actual.get_width(),actual.get_height()); mask.texture=atlas
	# Keep the editable marker above accessories; no production draw order changes.
	body.move_child(marker,body.get_child_count()-1)
func edit() -> void:
	if not pose().has(slot()): return
	playing=false
	var current=pose()[slot()]
	current.position=[controls.x.value,controls.y.value]
	if slot()=="head": current.rotation_deg=controls.angle.value; current.scale=[controls.scale_x.value,controls.scale_y.value]; current.layer="behind" if layer.selected==1 else "front"
	status.text="草稿已修改；正式素材和玩家存档不受影响。"
	render()
func pointer(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		dragging=event.pressed and marker.visible and marker.global_position.distance_to(stage.get_global_transform()*event.position)<20
		if dragging: playing=false
	if event is InputEventMouseMotion and dragging:
		var local=body.to_local(stage.get_global_transform()*event.position)/(body.sprite_frames.get_frame_texture(clip(),index).get_width()/128.0)
		controls.x.set_value_no_signal(local.x); controls.y.set_value_no_signal(local.y); edit()
func advance(direction: int) -> void:
	playing=false; index=posmod(index+direction,body.sprite_frames.get_frame_count(clip())); elapsed=0; render()
func tick() -> void:
	if not playing:return
	elapsed+=root.get_process_delta_time()
	var duration=body.sprite_frames.get_frame_duration(clip(),index)/body.sprite_frames.get_animation_speed(clip())
	if elapsed>=duration: elapsed=0; index=posmod(index+1,body.sprite_frames.get_frame_count(clip())); render()
func copy_previous() -> void:
	if index==0: status.text="第一帧没有上一帧。"; return
	var previous=visuals.config.poses[key()][clip()][str(index-1)]
	if previous.has(slot()): pose()[slot()]=previous[slot()].duplicate(true); status.text="已复制上一帧的当前锚点。"; render()
func scan() -> void:
	var missing: Array=[]
	var total=0
	for value in visuals.config.poses:
		var p=value.split("/"); var outfit: Dictionary={} if p[1]=="default" else {"skin":str(p[1])}
		var frames=visuals.frames(p[0],p[2],outfit)
		for name in frames.get_animation_names():
			for i in range(frames.get_frame_count(name)):
				total+=1
				var data=visuals.config.poses[value].get(str(name),{}).get(str(i),{})
				if not data.has("aura") or (p[0]!="armadillo" and not data.has("head")): missing.append(value+"/"+str(name)+"/"+str(i))
			if not FileAccess.file_exists(visuals.config.masks.get(value,{}).get(str(name),"")):missing.append(value+"/"+str(name)+" 遮罩")
	status.text="已扫描 %d 个帧姿态；缺失 %d 项。%s" % [total,missing.size(),"" if missing.is_empty() else "\n"+"\n".join(missing)]
func save_draft() -> void:
	DirAccess.make_dir_recursive_absolute(draft_path.get_base_dir())
	var file=FileAccess.open(draft_path,FileAccess.WRITE)
	if file==null: status.text="无法写入草稿："+error_string(FileAccess.get_open_error()); return
	file.store_string(JSON.stringify({"version":1,"source_sha256":source_hash,"poses":visuals.config.poses},"  ")); file.close()
	status.text="适配草稿已保存。正式导入仍需独立审核。\n"+draft_path
func self_test() -> void:
	for i in range(keys.item_count):
		keys.select(i); change_look()
		for n in range(clips.item_count):
			clips.select(n); index=0; render(); mask_toggle.button_pressed=true; render()
			if body.sprite_frames.get_frame_count(clip())>1: advance(1); copy_previous()
		controls.x.value+=.1; edit()
		var before=pose()[slot()].position.duplicate()
		var press=InputEventMouseButton.new(); press.button_index=MOUSE_BUTTON_LEFT; press.pressed=true; press.position=stage.get_global_transform().affine_inverse()*marker.global_position; pointer(press)
		var motion=InputEventMouseMotion.new(); motion.position=press.position+Vector2(12,8); pointer(motion)
		press.pressed=false; pointer(press)
		assert(pose()[slot()].position!=before,"Dragging marker edits only the selected pose")
	scan(); save_draft()
	assert(FileAccess.file_exists(draft_path))
	assert(FileAccess.get_file_as_string("res://data/s5_cosmetic_art.json").sha256_text()==source_hash,"Draft tool never overwrites production data")
	if DisplayServer.get_name()!="headless":
		for i in range(keys.item_count):
			if keys.get_item_metadata(i)=="claude/claude_garden/life": keys.select(i); change_look(); break
		index=0; auras.select(1); render()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(draft_path.get_base_dir().path_join("cosmetic_workbench.png"))
	print("Cosmetic workbench: all 12 look/context profiles, clips, masks, anchor edits and draft save passed")
	quit()
