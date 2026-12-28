extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m32_directional_homes.gd
## Real four-facing illustrations. Only the M3 B2 warehouse consumes them.
## No image warping, port flipping, component rotation or independent X/Y scale.
const Homes=preload("res://scripts/garden_guard/s7_4_landmark_homes.gd")
const Term=preload("res://scripts/garden_guard/m13/generated/core/m32_terminal_art.gd")
const Edge=preload("res://scripts/garden_guard/m13/generated/core/m32_door_fit.gd")
const Routes=preload("res://scripts/garden_guard/s5_routes.gd")
const PREFIX:="res://tests/m32_home_art/"
const DIRS:={Vector2i.LEFT:"west",Vector2i.RIGHT:"east",Vector2i.UP:"north",Vector2i.DOWN:"south"}
const W:=54.0
const Yard=preload("res://scripts/garden_guard/m13/generated/core/m32_home_road_finish.gd")
static var sources:Dictionary={}
static var accepted_body_boxes:Dictionary={}
static func accepted_body_box(id:String,facing:String)->Vector2:
	if accepted_body_boxes.is_empty():
		var raw:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://tests/m32_home_body_sizes.json"))
		if not raw is Dictionary:return Vector2.ZERO
		accepted_body_boxes=raw.get("skins",{})
	var pair:Variant=accepted_body_boxes.get(id,{}).get(facing,[])
	if not pair is Array or pair.size()!=2:return Vector2.ZERO
	return Vector2(pair[0],pair[1])

static func spec_for(region:String,profile:Dictionary)->Dictionary:
	var id:=Homes.equipped_skin_id(profile,region)
	var owned:Array=profile.get("cosmetics",{}).get("owned",[])
	if not id.is_empty() and id in owned:
		var chosen:=Homes.skin(id)
		if chosen.get("region_id","")==region and chosen.get("role","")=="shop":return chosen
	return Homes.default_skin(region)

# Projected 3D corners can lie just outside their antialiased raster, notably
# on the far (thin) corner of the loading sill. Measure the first solid pixel
# along the actual threshold, limited to 2% and at most four original pixels.
# This never re-paints the doorway and never invents an anchor for bad geometry.
static func solid_end(im:Image,pt:Vector2,towards:Vector2)->Vector2:
	var length:=pt.distance_to(towards);var bound:=minf(4.,length*.02)
	var step:=pt.direction_to(towards);var bounds:=Rect2i(Vector2i.ZERO,im.get_size())
	for i in range(floori(bound*4.)+1):
		var q:=pt+step*float(i)*.25;var px:=Vector2i(q.floor())
		if bounds.has_point(px) and im.get_pixelv(px).a>=.70:return q
	return pt

static func source_for(spec:Dictionary,face:Vector2i)->Dictionary:
	if not DIRS.has(face) or spec.is_empty():return {}
	var token:String=str(spec.battle_texture).get_file().get_basename()
	var prefix:=PREFIX+str(spec.theme)+"/"+token+"/"
	var word:String=DIRS[face];var path:=prefix+word+".png"
	if sources.has(path):return sources[path]
	var m:Dictionary={}
	var im:Image
	var approved_size:=Vector2.ZERO
	if "--m13" in OS.get_cmdline_user_args() and "--test-user" in OS.get_cmdline_user_args():
		var picked:Dictionary=load("res://scripts/garden_guard/m13/homes.gd").payload(spec,word)
		if picked.is_empty():return {}
		m=picked.measure;im=picked.image;approved_size=picked.accepted
	else:
		if not FileAccess.file_exists(prefix+"anchors.json") or not FileAccess.file_exists(path):return {}
		var manifest:Variant=JSON.parse_string(FileAccess.get_file_as_string(prefix+"anchors.json"))
		if not manifest is Dictionary or not manifest.has(word):return {}
		m=manifest[word];im=Image.load_from_file(path)
	var a:Variant=m.get("a",[]);var b:Variant=m.get("b",[])
	if not a is Array or not b is Array or a.size()!=2 or b.size()!=2:return {}
	if im==null or im.is_empty() or im.detect_alpha()==Image.ALPHA_NONE:return {}
	im.convert(Image.FORMAT_RGBA8)
	var cut:=im.get_used_rect()
	if not cut.has_area():return {}
	var img:=im.get_region(cut)
	var p:=Vector2(a[0],a[1])-Vector2(cut.position);var q:=Vector2(b[0],b[1])-Vector2(cut.position)
	var authored_a:=p;var authored_b:=q
	# The projected outer rim is a geometric line, not an opaque pixel center.
	# Sample at most 1.5 *source* pixels into the loading ramp. Do not invent
	# artwork if the entire rim is missing: strict native art QA will reject it.
	var normal_inset:=0.0;var bounds:=Rect2i(Vector2i.ZERO,img.get_size())
	for step in 7:
		var inset_unit:=float(step)*.25;var inward:=-Vector2(face)*inset_unit
		var sa:=solid_end(img,authored_a+inward,authored_b+inward)
		var sb:=solid_end(img,authored_b+inward,authored_a+inward)
		if step==0:p=sa;q=sb
		var solid:=true
		for i in 21:
			var px:=Vector2i(sa.lerp(sb,float(i)/20.).floor())
			if not bounds.has_point(px) or img.get_pixelv(px).a<.70:solid=false;break
		if solid:p=sa;q=sb;normal_inset=inset_unit;break
	var span:=absf((q-p).dot(Vector2(face).orthogonal()))
	if span<4.0:return {}
	# The owner approved the size of the *building*, not a 54px loading door.
	# Uniformly fit the new, correctly oriented original model into that same
	# display box. No doorway width, road width, or independent axis scaling.
	var previous:=approved_size if approved_size!=Vector2.ZERO else accepted_body_box(str(spec.skin_id),word)
	if previous.x<=0 or previous.y<=0:return {}
	var size:=Vector2(img.get_size())
	var baseline_fit:=minf(previous.x/size.x,previous.y/size.y)
	# A faithful frontal view can be narrower and taller than the old oblique
	# render. Preserve whole-house visual area, bounded to +15% on either
	# axis. Its area never grows and the physical door is never rescaled alone.
	var same_area:=sqrt(previous.x*previous.y/(size.x*size.y))
	var scale:=minf(same_area,baseline_fit*1.15);var center:=(p+q)*.5
	var raw_span:=absf((authored_b-authored_a).dot(Vector2(face).orthogonal()))
	var vertical_delta:=absf(authored_b.y-authored_a.y)*baseline_fit
	var rec:={"spec":spec,"tex":ImageTexture.create_from_image(img),"raster":img,"path":path,"a":p,"b":q,"mid":center,
		"size":img.get_size(),"scale":baseline_fit,"max_scale":scale,"face":face,"variant":word,"source_width":span,"original_door_span":raw_span,"body_reference":previous,"door_delta_y":vertical_delta,"door_delta_y_source_px":absf(authored_b.y-authored_a.y),"measure":m,"crop":cut,"sill_inset_px":[p.distance_to(authored_a),q.distance_to(authored_b)],"sill_normal_inset_px":normal_inset}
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
	for k:int in preload("res://scripts/garden_guard/m13/generated/core/m45_treasure_footprint.gd").treasure_cells(lay):
		var c:=Term.point(Vector2i(k%15,floori(k/15.)))
		if c.distance_to(end)>240.:continue
		for x:float in [-21.,-12.,0.,12.,21.]:
			for y:float in [-13.,0.,14.,22.]:chest.append(c+Vector2(x,y))
		chest.append(c+Vector2(24,-28));chest.append(c+Vector2(15,-21))
	for segment:Array in lay.paths:
		for cell:Array in Routes.expand(segment):
			var p:=Term.point(Vector2i(cell[0],cell[1]))
			if not p.is_equal_approx(end) and p.distance_to(end)<=240. and not p in road:road.append(p)
	var pts:=Edge.cap_samples(lay,d)
	if Yard.applies(lay):
		for i in pts.size():pts[i]=Yard.warp(pts[i],lay)
	return {"pads":pads,"chest":chest,"road":road,"cap":pts}

static func fit(lay:Dictionary,id:int,spec:Dictionary)->Dictionary:
	var d:=Term.directions(lay,id);var face:Vector2i=d.face;var g:=source_for(spec,face)
	if g.is_empty():return {}
	var pts:=sample_lists(lay,d)
	var preferred:=g.duplicate();preferred.scale=g.max_scale
	var base:=place(lay,id,preferred,d,pts,false)
	if valid(base,lay,face):return base
	# Same source shape; no more area than the previously accepted entire house.
	# Deep/narrow original models sometimes need sub-pixel placement or a
	# marginally different overall size to cover the actual painted road end.
	var fallback:Dictionary=base
	for ratio:float in [1.,.92,.82,.68,.50,.25,0.]:
		var local:=g.duplicate();local.scale=lerpf(g.scale,g.max_scale,ratio)
		var q:=place(lay,id,local,d,pts,true)
		if valid(q,lay,face):return q
		if q.get("placement_cost",INF)<fallback.get("placement_cost",INF):fallback=q
	return fallback

static func valid(r:Dictionary,lay:Dictionary,face:Vector2i)->bool:
	return (not r.is_empty() and r.cap_visible==0 and r.covered_feet==0 and r.covered_foot_fringe==0
		and r.treasure_conflicts==0 and r.other_road_centers_covered==0 and r.press_px>=8.0
		and (not lay.get("home_spur",false) or face!=Vector2i.DOWN or r.exposed_bay_px>=9.))

static func place(lay:Dictionary,id:int,g:Dictionary,d:Dictionary,pts:Dictionary,fine:bool)->Dictionary:
	var spec:Dictionary=g.spec;var face:Vector2i=d.face
	var scale:float=g.scale;var size:=Vector2(g.size)*scale;var end:=Term.point(d.end_cell)
	var f:=Vector2(face);var side:=f.orthogonal()
	var best:=INF;var answer:Dictionary={};var is_bay:bool=lay.get("home_spur",false)
	var offsets:Array=[0.,-1.5,1.5,-3.,3.,-5.,5.,-7.5,7.5,-10.,10.,-13.5,13.5]
	var depths:Array=[8.,10.,12.,14.,16.,18.,20.,22.,25.,28.,31.,34.,38.]
	var cap_bounds:=Rect2(Vector2(pts.cap[0]),Vector2.ZERO)
	for v:Vector2 in pts.cap:cap_bounds=cap_bounds.expand(v)
	if fine:
		if size.x<cap_bounds.size.x or size.y<cap_bounds.size.y:return {}
		depths=[14.]
		for i in range(1,99):
			if 14.-i*.25>=8.:depths.append(14.-i*.25)
			depths.append(14.+i*.25)
		offsets=[0.]
		for i in range(1,55):
			offsets.append(-i*.25);offsets.append(i*.25)
	for pen:float in depths:
		for shift:float in offsets:
			var o:Vector2=end+f*pen+side*shift-Vector2(g.mid)*scale
			# Do not clip the house against the board, even at the edge.
			o=o.clamp(Edge.OUT.position,Edge.OUT.end-size)
			var r:=Rect2(o,size);var door:Vector2=o+Vector2(g.mid)*scale
			var over:float=(door-end).dot(f);var lateral:=absf((door-end).dot(side))
			var neck:float=Term.point(lay.home_junction).y-W*.5-r.end.y if is_bay and face==Vector2i.DOWN else -1.
			if fine and (not r.encloses(cap_bounds) or (is_bay and face==Vector2i.DOWN and neck<9.) or over<8.):continue
			var cap:=0;var feet:=0;var other:=0;var box:=0;var fringe:=0
			for p:Vector2 in pts.cap:
				if not opaque(g,o,p):
					cap+=1
					if fine:break
			if fine and cap>0:continue
			for p:Vector2 in pts.pads:
				feet+=int(opaque(g,o,p))
				if r.grow(5.).has_point(p):
					for delta:Vector2 in [Vector2(4,0),Vector2(-4,0),Vector2(0,4),Vector2(0,-4)]:fringe+=int(opaque(g,o,p+delta))
			for p:Vector2 in pts.road:other+=int(opaque(g,o,p))
			for p:Vector2 in pts.chest:box+=int(opaque(g,o,p))

			var cost:=float(feet+other)*150000.+float(cap)*30000.+float(box)*4050.+fringe*1100.+maxf(0.,8.-over)*4100.+lateral*3.+absf(over-14.)
			if neck>=0.0 or (is_bay and face==Vector2i.DOWN):cost+=maxf(0.,12.-neck)*100.
			if not Edge.OUT.encloses(r):cost+=180000.
			if cost>=best:continue
			best=cost
			answer={"placement_cost":cost,"id":id,"tex":g.tex,"native_art":true,"native_file":g.path,"native_skin":spec.skin_id,"native_face":g.variant,
				"draw_rect":r,"visible_rect":r,"body":r,"foot":Vector2(r.get_center().x,r.end.y-r.size.y*.1),"entry":door,"door":door,
				"threshold_a":o+Vector2(g.a)*scale,"threshold_b":o+Vector2(g.b)*scale,"door_clear_width":g.source_width*scale,
				"body_reference":g.body_reference,"original_door_span":g.original_door_span,"door_delta_y":g.door_delta_y_source_px*scale,"road_width":W,"press_px":over,"side_offset_px":lateral,"cap_samples":pts.cap.size(),"cap_visible":cap,
				"covered_feet":feet,"covered_foot_fringe":fringe,"treasure_conflicts":box,"other_road_centers_covered":other,
				"exposed_bay_px":neck,"source_scale":scale,"source_crop":g.crop,"sill_inset_px":g.sill_inset_px,"sill_normal_inset_px":g.sill_normal_inset_px,"mirrored":false}
			if fine and valid(answer,lay,face):
				answer.merge(d);return answer
	if answer.is_empty():return {}
	answer.merge(d)
	return answer
