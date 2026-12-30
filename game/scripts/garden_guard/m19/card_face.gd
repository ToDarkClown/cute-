extends Control
## M19 print face. A plate is not a card: actor, star, serial and ownership come only from the real collection.
const F = preload("res://assets/fonts/noto_sans_cjk_sc_regular.otf")
const ApprovedForms = preload("res://scripts/garden_guard/m14/generated/core/m12_form_view.gd")
# Book edition illustrations, not additions to the card pool or evidence of a paid evolution.
const PLATE_KEYS := {"bigmouth":["bigmouth_bump:1","bigmouth_cover:1","bigmouth_bump:2","bigmouth_cover:2"],"mushroom":["mushroom_burst:1","mushroom_mat:1","mushroom_burst:2","mushroom_mat:2"],"fog":["fog_corridor:1","fog_runner:1","fog_corridor:2","fog_runner:2"]}
# The approved full-page paintings of these five base partners, not enlarged battle thumbnails.
# Never use the outdated bigmouth print; the current Corgi and its paid routes have their own art.
const POSTCARDS := {
	"healer":preload("res://assets/garden_guard_s4/album/healer.png"),
	"fog":preload("res://assets/garden_guard_s4/album/fog.png"),
	"longneck":preload("res://assets/garden_guard_s4/album/longneck.png"),
	"mushroom":preload("res://assets/garden_guard_s4/album/mushroom.png"),
	"bell":preload("res://assets/garden_guard_s4/album/bell.png")}
const PRINTS := [
	preload("res://assets/garden_guard/m19_album/field_note.svg"),
	preload("res://assets/garden_guard/m19_album/herbarium.svg"),
	preload("res://assets/garden_guard/m19_album/glasshouse.svg"),
	preload("res://assets/garden_guard/m19_album/rose_theatre.svg"),
	preload("res://assets/garden_guard/m19_album/sun_observatory.svg")]
const BACK = preload("res://assets/garden_guard/m19_album/garden_back.svg")
const EDITIONS := ["原木田记", "压花手藏", "翠晶水庭", "玫瑰剧场", "鎏金日冕"]
const INKS := [Color("61482f"),Color("3d6346"),Color("355d70"),Color("63415e"),Color("6a4e2a")]
const BASE := Vector2(360,500)
static var _bounds_cache: Dictionary = {}
var card: Resource
var owned := true
var serial := 0
var fresh := false
var reduced := false
var admire := false
var _tilt := Vector2.ZERO
var _phase := 0.0
var _bounds := Rect2()
var _postcard:=false
var _portrait:Texture2D
var _pulse_tick := 0.0

func setup(data: Resource, is_owned := true, catalog_number := 0, is_new := false, reduced_motion := false) -> void:
	card = data
	owned = is_owned
	serial = catalog_number
	fresh = is_new
	reduced = reduced_motion
	_bounds = Rect2()
	_portrait=null
	_postcard=false
	if owned and card!=null:
		_portrait=card.front_texture
		var stars:=int(card.star)
		var id:=str(card.card_id)
		if str(card.kind)=="guard" and POSTCARDS.has(id):
			_portrait=POSTCARDS[id]
			_postcard=true
		if stars>=2 and stars<=5 and str(card.kind)=="guard" and PLATE_KEYS.has(id):
			var hd:Texture2D=ApprovedForms.approved_portrait(str(PLATE_KEYS[id][stars-2]))
			if hd!=null:
				_portrait=hd
				_postcard=false
		if _portrait!=null: _bounds=_visible_bounds(_portrait)
	_update_animation()
	queue_redraw()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	resized.connect(queue_redraw)
	visibility_changed.connect(_update_animation)
	_update_animation()

func set_admiration(active: bool) -> void:
	admire = active
	if not active:
		_tilt = Vector2.ZERO
	_update_animation()
	queue_redraw()

func _update_animation() -> void:
	set_process(admire and owned and not reduced and is_visible_in_tree())

func _process(delta: float) -> void:
	_pulse_tick += delta
	if _pulse_tick < 1.0/30.0: return
	var dt := _pulse_tick
	_pulse_tick = 0.0
	var target := Vector2.ZERO
	if get_global_rect().has_point(get_global_mouse_position()) and size.x > 0.0 and size.y > 0.0:
		target = ((get_local_mouse_position()/size - Vector2(.5,.5))*2).clamp(Vector2(-1,-1),Vector2(1,1))
	var next := _tilt.lerp(target,1.0-exp(-9.0*dt))
	var moving := next.distance_squared_to(_tilt)>.000001
	_tilt = next
	_phase = fmod(_phase+dt,8.0)
	if moving or (card != null and int(card.star)>=3):
		queue_redraw()

static func _visible_bounds(texture: Texture2D) -> Rect2:
	# Stable atlas-region key. get_used_rect is native, not a pixel-by-pixel GDScript scan.
	var key := str(texture.get_rid().get_id()) + ":" + str(texture.get_size())
	if texture is AtlasTexture:
		key += ":" + str(texture.region) + ":" + str(texture.margin)
	if _bounds_cache.has(key): return _bounds_cache[key]
	var bounds := Rect2(Vector2.ZERO,texture.get_size())
	var image: Image = texture.get_image()
	if image != null and not image.is_empty():
		var used := image.get_used_rect()
		if used.has_area():
			var correction := texture.get_size()/Vector2(image.get_size())
			bounds = Rect2(Vector2(used.position)*correction,Vector2(used.size)*correction)
	if _bounds_cache.size() >= 180: _bounds_cache.clear()
	_bounds_cache[key]=bounds
	return bounds

func _line(value: String, y: float, px: int, color: Color, x := 26.0, width := 308.0) -> void:
	# Scale text as vector glyphs at the actual presentation size; never stretch a raster title.
	draw_string(F,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_CENTER,width,px,color)

func _draw() -> void:
	if size.x<=0 or size.y<=0: return
	var k := minf(size.x/BASE.x,size.y/BASE.y)
	var origin := (size-BASE*k)*.5
	var tilt_angle := _tilt.x * .022 if admire and not reduced else 0.0
	var scale_vec := Vector2(k,k)
	var pivot := BASE*.5*k
	draw_set_transform(origin + pivot - pivot.rotated(tilt_angle),tilt_angle,scale_vec)
	var star := clampi(int(card.star),1,5) if card != null else 1
	var plate: Texture2D = PRINTS[star-1] if owned else BACK
	draw_texture_rect(plate,Rect2(Vector2.ZERO,BASE),false)
	if not owned or card==null:
		_line("待遇见",396.0,27,Color("f4e6b3"))
		_line("花 园 藏 札",435.0,15,Color("d5d9b2"))
		if serial>0: _line("%03d  /  075" % serial,466.0,14,Color("d3d4aa"))
		draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
		return
	var ink:Color=INKS[star-1]
	if fresh: _line("花园藏札   ·   "+EDITIONS[star-1],47.5,16,ink,89,228)
	else: _line("花 园 藏 札    ·    "+EDITIONS[star-1],47.5,18,ink)
	var texture:Texture2D=_portrait
	if texture!=null and _bounds.has_area():
		var box:=Rect2(57,94,246,216)
		var fit:=minf(box.size.x/_bounds.size.x,box.size.y/_bounds.size.y)
		# Unillustrated guests retain their approved source, mounted smaller rather than inflated into a blurry portrait.
		if not _postcard and maxf(_bounds.size.x,_bounds.size.y)<160 and str(card.card_id)!="bigmouth":
			fit=minf(fit,1.38)
		var center:=box.get_center()+Vector2(_tilt.x*2.4,_tilt.y*1.5)
		# Fit the actual opaque shape, leaving both tips/feet and silhouette inside the print.
		var source_rect:=Rect2(center-_bounds.get_center()*fit,texture.get_size()*fit)
		if _postcard:
			# Warm beveled mount, optical shadow and opposing gilded photo corners.
			draw_rect(Rect2(source_rect.position+Vector2(-5,-3),source_rect.size+Vector2(12,12)),Color(.29,.19,.10,.24))
			draw_rect(source_rect.grow(5),Color("fff3cf"))
			draw_rect(source_rect.grow(5),Color("b59467"),false,1.7,true)
		draw_texture_rect(texture,source_rect,false)
		if _postcard:
			for corner in [0,1]:
				var p:=source_rect.position if corner==0 else source_rect.end
				var d:=1.0 if corner==0 else -1.0
				draw_colored_polygon(PackedVector2Array([p+Vector2(-3,-3)*d,p+Vector2(14,-3)*d,p+Vector2(-3,14)*d]),Color("b08d58"))
				draw_line(p+Vector2(-1,9)*d,p+Vector2(9,-1)*d,Color("f3dfaf"),1,true)
	var stars_width:=star*20.5+16
	draw_rect(Rect2(180.0-stars_width*.5,324,stars_width,24),Color("f6edd9"))
	_line("★".repeat(star),344.0,21,ink)
	var display_name:=str(card.display_name)
	var title_size := 31 if display_name.length()<7 else 26
	_line(display_name,395.0,title_size,ink)
	var kind := "田间伙伴" if str(card.kind)=="guard" else "林间来客"
	var number := "%03d / 075" % serial if serial>0 else "花园珍藏"
	_line("%s     ·     %s" % [kind,number],469,16,ink)
	if fresh:
		draw_colored_polygon(PackedVector2Array([Vector2(23,11),Vector2(84,11),Vector2(84,48),Vector2(54,41),Vector2(23,48)]),Color("a54c35"))
		_line("新藏",35,16,Color("fff0c8"),23,60)
	if admire and not reduced and star>=3:
		# A restrained specular glint along the engraved inks, not a flashing rectangle over the actor.
		var glint := .5+.5*sin(_phase*1.1+_tilt.x*1.7)
		var nx := 49.0+(_tilt.x+1.0)*9.0
		_glint(Vector2(nx,122.0+glint*15.0),3.0+glint*2.4,glint*.53)
		if star>=4: _glint(Vector2(291.0,281.0-glint*12.0),3.0+glint*3.1,(1.0-glint)*.72)
		if star==5:
			_glint(Vector2(181.0+_tilt.x*29.0,68.0),3+4.5*glint,.28+glint*.64)
			for i in 4:
				var xx := 65.0+i*66.0
				var yy := 415.0+sin(i*2.1+_phase)*1.9
				draw_line(Vector2(xx,yy),Vector2(xx+11.0+glint*13.0,yy-2.0),
					Color.from_hsv(fmod(.08+i*.18+_phase*.055,1.0),.35,1.0,.34),1.5,true)
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)

func _glint(at:Vector2,r:float,a:float)->void:
	var c:=Color(1,.98,.78,a)
	draw_colored_polygon(PackedVector2Array([at+Vector2(0,-r*1.8),at+Vector2(.85,-.85),at+Vector2(r,0),at+Vector2(.85,.85),at+Vector2(0,r*1.8),at+Vector2(-.85,.85),at+Vector2(-r,0),at+Vector2(-.85,-.85)]),c)

