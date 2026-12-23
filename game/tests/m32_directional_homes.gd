extends RefCounted
## Real four-facing illustrations. Only the M3 B2 warehouse consumes them.
## No image warping, port flipping, component rotation or independent X/Y scale.
const Homes=preload("res://scripts/garden_guard/s7_4_landmark_homes.gd")
const Term=preload("res://tests/m32_terminal_art.gd")
const Edge=preload("res://tests/m32_door_fit.gd")
const Routes=preload("res://scripts/garden_guard/s5_routes.gd")
const PREFIX:="res://tests/m32_home_art/"
const DIRS:={Vector2i.LEFT:"west",Vector2i.RIGHT:"east",Vector2i.UP:"north",Vector2i.DOWN:"south"}
const W:=54.0
static var sources:Dictionary={}

static func spec_for(region:String,profile:Dictionary)->Dictionary:
	var id:=Homes.equipped_skin_id(profile,region)
	var owned:Array=profile.get("cosmetics",{}).get("owned",[])
	if not id.is_empty() and id in owned:
		var chosen:=Homes.skin(id)
		if chosen.get("region_id","")==region and chosen.get("role","")=="shop":return chosen
	return Homes.default_skin(region)

static func source_for(spec:Dictionary,face:Vector2i)->Dictionary:
	if not DIRS.has(face) or spec.is_empty():return {}
	var token:String=str(spec.battle_texture).get_file().get_basename()
	var prefix:=PREFIX+str(spec.theme)+"/"+token+"/"
	var word:String=DIRS[face];var path:=prefix+word+".png"
	if sources.has(path):return sources[path]
	if not FileAccess.file_exists(prefix+"anchors.json") or not FileAccess.file_exists(path):return {}
	var manifest:Variant=JSON.parse_string(FileAccess.get_file_as_string(prefix+"anchors.json"))
	if not manifest is Dictionary or not manifest.has(word):return {}
	var m:Dictionary=manifest[word];var a:Variant=m.get("a",[]);var b:Variant=m.get("b",[])
	if not a is Array or not b is Array or a.size()!=2 or b.size()!=2:return {}
	var im:=Image.load_from_file(path)
	if im==null or im.is_empty() or im.detect_alpha()==Image.ALPHA_NONE:return {}
	im.convert(Image.FORMAT_RGBA8)
	var cut:=im.get_used_rect()
	if not cut.has_area():return {}
	var img:=im.get_region(cut)
	var p:=Vector2(a[0],a[1])-Vector2(cut.position);var q:=Vector2(b[0],b[1])-Vector2(cut.position)
	var span:=absf((q-p).dot(Vector2(face).orthogonal()))
	if span<4.0:return {}
	var scale:=W/span;var center:=(p+q)*.5
	var rec:={"tex":ImageTexture.create_from_image(img),"raster":img,"path":path,"a":p,"b":q,"mid":center,
		"size":img.get_size(),"scale":scale,"face":face,"variant":word,"source_width":span,"crop":cut}
	if sources.size()>=8:sources.erase(sources.keys()[0])
	sources[path]=rec
	return rec

static func opaque(g:Dictionary,o:Vector2,pos:Vector2)->bool:
	var ij:=Vector2i(((pos-o)/float(g.scale)).floor())
	var im:Image=g.raster
	return ij.x>=0 and ij.y>=0 and ij.x<im.get_width() and ij.y<im.get_height() and im.get_pixelv(ij).a>=.55

static func sample_lists(lay:Dictionary,d:Dictionary)->Dictionary:
	var end:=Term.point(d.end_cell);var pads:Array=[];var chest:Array=[];var road:Array=[]
	for p:int in lay.get("pad_to_cell",[]):
		var c:=Term.point(Vector2i(p%15,floori(p/15.)))
		if c.distance_to(end)<=240.:pads.append(c)
	for name_:String in lay.get("boxes",{}):
		var k:int=lay.boxes[name_];var c:=Term.point(Vector2i(k%15,floori(k/15.)))
		if c.distance_to(end)>240.:continue
		for x:float in [-21.,-12.,0.,12.,21.]:
			for y:float in [-13.,0.,14.,22.]:chest.append(c+Vector2(x,y))
		chest.append(c+Vector2(24,-28));chest.append(c+Vector2(15,-21))
	for segment:Array in lay.paths:
		for cell:Array in Routes.expand(segment):
			var p:=Term.point(Vector2i(cell[0],cell[1]))
			if not p.is_equal_approx(end) and p.distance_to(end)<=240. and not p in road:road.append(p)
	return {"pads":pads,"chest":chest,"road":road,"cap":Edge.cap_samples(lay,d)}

static func fit(lay:Dictionary,id:int,spec:Dictionary)->Dictionary:
	var d:=Term.directions(lay,id);var face:Vector2i=d.face;var g:=source_for(spec,face)
	if g.is_empty():return {}
	var scale:float=g.scale;var size:=Vector2(g.size)*scale;var end:=Term.point(d.end_cell)
	var f:=Vector2(face);var side:=f.orthogonal();var pts:=sample_lists(lay,d)
	var best:=INF;var answer:Dictionary={};var is_bay:bool=lay.get("home_spur",false)
	var offsets:Array=[0.,-1.5,1.5,-3.,3.,-5.,5.,-7.5,7.5,-10.,10.,-13.5,13.5]
	var depths:Array=[8.,10.,12.,14.,16.,18.,20.,22.,25.,28.,31.,34.,38.]
	for pen:float in depths:
		for shift:float in offsets:
			var o:Vector2=end+f*pen+side*shift-Vector2(g.mid)*scale
			# Do not clip the house against the board, even at the edge.
			o=o.clamp(Edge.OUT.position,Edge.OUT.end-size)
			var r:=Rect2(o,size);var door:Vector2=o+Vector2(g.mid)*scale
			var over:float=(door-end).dot(f);var lateral:=absf((door-end).dot(side))
			var cap:=0;var feet:=0;var other:=0;var box:=0;var fringe:=0
			for p:Vector2 in pts.cap:cap+=int(not opaque(g,o,p))
			for p:Vector2 in pts.pads:
				feet+=int(opaque(g,o,p))
				if r.grow(5.).has_point(p):
					for delta:Vector2 in [Vector2(4,0),Vector2(-4,0),Vector2(0,4),Vector2(0,-4)]:fringe+=int(opaque(g,o,p+delta))
			for p:Vector2 in pts.road:other+=int(opaque(g,o,p))
			for p:Vector2 in pts.chest:box+=int(opaque(g,o,p))
			var neck:float=Term.point(lay.home_junction).y-W*.5-r.end.y if is_bay and face==Vector2i.DOWN else -1.
			var cost:=float(feet+other)*150000.+float(cap)*30000.+float(box)*4050.+fringe*1100.+maxf(0.,8.-over)*4100.+lateral*3.+absf(over-14.)
			if neck>=0.0 or (is_bay and face==Vector2i.DOWN):cost+=maxf(0.,12.-neck)*100.
			if not Edge.OUT.encloses(r):cost+=180000.
			if cost>=best:continue
			best=cost
			answer={"id":id,"tex":g.tex,"native_art":true,"native_file":g.path,"native_skin":spec.skin_id,"native_face":g.variant,
				"draw_rect":r,"visible_rect":r,"body":r,"foot":Vector2(r.get_center().x,r.end.y-r.size.y*.1),"entry":door,"door":door,
				"threshold_a":o+Vector2(g.a)*scale,"threshold_b":o+Vector2(g.b)*scale,"door_clear_width":g.source_width*scale,
				"road_width":W,"press_px":over,"side_offset_px":lateral,"cap_samples":pts.cap.size(),"cap_visible":cap,
				"covered_feet":feet,"covered_foot_fringe":fringe,"treasure_conflicts":box,"other_road_centers_covered":other,
				"exposed_bay_px":neck,"source_scale":scale,"source_crop":g.crop,"mirrored":false}
	answer.merge(d)
	return answer
