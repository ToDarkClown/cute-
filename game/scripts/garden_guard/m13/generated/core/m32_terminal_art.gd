extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m32_terminal_art.gd
## All approved home illustrations have a west-side doorstep. These transient
## views retain the original pixels and a vertical roof/wall axis: NO upside
## down building, invented dock, stretched sprite, or change to a battle lane.
static var variants:Dictionary={}

static func point(c:Vector2i)->Vector2:return Vector2(60,88)+Vector2(c)*56.0

static func directions(lay:Dictionary,id:int)->Dictionary:
	var home:Vector2i=lay.goal_cells[id]
	var last:Vector2i=home;var incoming:=Vector2i.ZERO;var dirs:Array[Vector2i]=[]
	for lane:Dictionary in lay.lane_meta:
		if int(lane.get("goal_index",0))!=id:continue
		last=lane.end_cell
		var d:Vector2i=lane.last_dir
		if d not in dirs:dirs.append(d)
		if incoming==Vector2i.ZERO:incoming=d
	var contact:=last-home
	# A common mouth may be fed by opposing lanes. It still has just one
	# building: orient its threshold towards the shared lane at the home tile.
	var facing:Vector2i=-incoming if dirs.size()==1 else contact
	if facing==Vector2i.ZERO:facing=Vector2i.LEFT
	return {"home_cell":home,"end_cell":last,"approach":incoming,"approaches":dirs,"face":facing,"contact":contact}

static func source_variant(tex:Texture2D,spec:Dictionary,face:Vector2i)->Dictionary:
	var key:=str(spec.get("battle_alias",""))+":"+str(face)
	if variants.has(key):return variants[key]
	var pixels:Image=tex.get_image()
	if pixels==null or pixels.is_empty():return {}
	# Crop transparent padding, never a painted pixel. The original alpha and
	# catalog doorstep remain authoritative for picking and anchoring.
	var bound:=pixels.get_used_rect()
	var src:=pixels.get_region(bound)
	if src.is_compressed():src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	var pair:Array=spec.entry_anchor_px;var door:=Vector2(pair[0],pair[1])-Vector2(bound.position)
	var mirror:=face.x>0
	if mirror:src.flip_x();door.x=src.get_width()-door.x
	var slope:=0.0
	if face.y!=0:
		# Shear depth along the original horizontal ground axis; every vertical
		# edge remains vertical. Positive/negative pitch differentiates the two
		# longitudinal approaches without rotating the roof onto its side.
		slope=-float(face.y)*.15
	if slope!=0.0:
		var rise:int=ceili(absf(slope)*src.get_width())
		var y0:=float(rise) if slope<0.0 else 0.0
		var angled:=Image.create_empty(src.get_width(),src.get_height()+rise,false,Image.FORMAT_RGBA8)
		for x in src.get_width():
			angled.blit_rect(src,Rect2i(x,0,1,src.get_height()),Vector2i(x,roundi(y0+slope*x)))
		door.y+=y0+slope*door.x;src=angled
		var trim:=src.get_used_rect();src=src.get_region(trim);door-=Vector2(trim.position)
	var art:=ImageTexture.create_from_image(src)
	var v:={"tex":art,"size":Vector2(src.get_size()),"anchor":door,"mirrored":mirror}
	variants[key]=v
	return v

static func geometry(lay:Dictionary,id:int,spec:Dictionary,tex:Texture2D,protect_reserved:bool=false)->Dictionary:
	var d:=directions(lay,id);var face:Vector2i=d.face
	var v:=source_variant(tex,spec,face)
	if v.is_empty():return {}
	var size:Vector2=v.size
	# Match M3 miniature size; no generic warehouse decal. A little overhang
	# on the road is allowed, but never put the roof over a free pad's foot.
	var scale:=minf(75./size.x,77./size.y);var extent:=size*scale
	var home:=point(d.home_cell);var toward:=Vector2(d.contact)
	var a:Vector2=v.anchor*scale
	# Snap the painted threshold itself, rather than the silhouette's edge,
	# to the real end cap. Slide along its width to leave adjacent feet clear.
	var tangent:=toward.orthogonal()
	var lateral:=clampf((a-extent*.5).dot(tangent),-19.,19.)
	# A straight ribbon has a shallow rounded front cap. At a side intake,
	# use the shoulder on the incoming side, not empty space beyond a bend.
	var inline:bool=dirs_align(d.approaches,-d.contact)
	var inset:=10.0 if inline else 22.0
	var slide:=tangent*lateral
	if not inline and d.approaches.size()==1 and slide.dot(Vector2(d.approach))>0.0:slide=Vector2.ZERO
	var doorway:=point(d.end_cell)-toward*inset+slide
	var start:=doorway-a
	if protect_reserved:
		# The first trial has an explicit geometric contract: its reserve centre
		# stays under the house, and all eight adjacent foot centres remain clear.
		for axis in 2:
			var lo:=maxf(home[axis]-55.7,home[axis]-extent[axis]+.3)
			var hi:=minf(home[axis]+55.7-extent[axis],home[axis]-.3)
			start[axis]=clampf(start[axis],lo,hi)
	var center:=start+extent*.5
	var r:=Rect2(start,extent)
	d.merge({"id":id,"draw_rect":r,"visible_rect":r,"scale":scale,"entry":start+a,"anchor":v.anchor,
		"tex":v.tex,"mirrored":v.mirrored,"foot":Vector2(center.x,r.end.y-r.size.y*.12),"body":r,"door":start+a})
	return d

static func dirs_align(dirs:Array,forward:Vector2i)->bool:
	return forward in dirs

static func health(body:Rect2)->Vector2:
	# The bounds are for the entire 118×36 bar, not just its center.
	return Vector2(clampf(body.get_center().x,61.,899.),clampf(body.position.y-20.,18.,521.))
