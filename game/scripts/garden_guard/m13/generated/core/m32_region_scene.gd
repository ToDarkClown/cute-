extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m32_region_scene.gd
## A B1 scene, not a pre-baked postcard: every canvas position below comes from
## the same 15×8 layout and actual battle paths that own mechanics/placement.
const Holiday=preload("res://scripts/garden_guard/m13/generated/core/m32_snow_scenery.gd")
const Dressing=preload("res://scripts/garden_guard/m13/generated/core/m32_b2_dressing.gd")
const NativeTheme=preload("res://scripts/garden_guard/s5_scene_theme.gd")
const Journey=preload("res://scripts/garden_guard/s7_region_journey.gd")
const SEASONS=["","spring","summer","autumn","forest","snow","ancient"]

static func _sprite(v,obj:Dictionary,is_solid:bool)->Sprite2D:
	var tex:Texture2D=v.app.art.texture(str(obj.alias))
	if tex==null:
		push_error("M3-2 unregistered scenery: "+str(obj.alias));return null
	var src:Rect2=obj.get("source_rect",Rect2(Vector2.ZERO,tex.get_size()))
	var art:=AtlasTexture.new()
	art.atlas=tex;art.region=src;art.filter_clip=true
	var r:Rect2=obj.rect
	var item:=Sprite2D.new()
	item.texture=art;item.centered=false;item.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	item.position=r.position;item.scale=r.size/src.size
	item.name=("Obstacle_" if is_solid else "Ground_")+str(obj.get("id",obj.alias)).validate_node_name()
	item.set_meta("alias",str(obj.alias));item.set_meta("board_rect",r)
	item.set_meta("s74_region_prop",is_solid)
	if not is_solid:item.set_meta("vista_landform",true)
	if is_solid:
		item.set_meta("m1_footprint",Rect2(Vector2(32,60)+Vector2(obj.origin)*56.0,Vector2(obj.size)*56.0))
		item.set_meta("holiday",obj.get("holiday",false))
	item.modulate.a=float(obj.get("alpha",1.0))
	v.scenery_under_layer.add_child(item)
	return item

static func paint(v, lay:Dictionary)->void:
	v.clear_decor()
	var clustered:bool=lay.get("scenery","B1")=="B2"
	v.vista_plan={"mode":"m32_"+str(lay.get("scenery","B1")),"revision":lay.revision,"region":lay.region}
	var under:Dressing
	if clustered:
		under=Dressing.new();under.name="M32B2Underpainting"
		v.scenery_under_layer.add_child(under);v.m32_under=under;under.setup(v,lay)
	var hosts:Dictionary={}
	for low:Dictionary in lay.decors:
		var item:=_sprite(v,low,false)
		if item!=null:v.vista_ground_nodes.append(item)
	var upright:Array=lay.props.duplicate()
	upright.sort_custom(func(a,b):return a.rect.end.y<b.rect.end.y)
	for prop:Dictionary in upright:
		var item:=_sprite(v,prop,true)
		if item!=null:
			v.decor_nodes.append(item)
			hosts[int(prop.origin.x+15*prop.origin.y)]=item
	if clustered:
		for row:Dictionary in lay.get("scenery_accents",[]):
			var host:Sprite2D=hosts.get(int(row.host_cell))
			if not is_instance_valid(host):continue
			var tex:Texture2D=v.app.art.texture(str(row.alias))
			if tex==null:continue
			var rect:Rect2=row.rect
			var s:=Sprite2D.new();s.centered=false;s.texture=tex;s.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
			# These are details of this individual solid. Follow the same pivot
			# during Q-bounce, never create a new selectable or blocked cell.
			s.position=(rect.position-host.position)/host.scale
			s.scale=rect.size/tex.get_size()/host.scale;s.flip_h=bool(row.get("flip",false))
			s.modulate.a=float(row.get("alpha",1.));s.set_meta("m32_b2_host",int(row.host_cell))
			host.add_child(s);v.m32_host_accents+=1

static func foot(coord:Vector2i)->Vector2:return Vector2(60,88)+Vector2(coord)*56.0

static func sync(v,lay:Dictionary)->void:
	var m=v.app.model;var b:Dictionary=m.state.battle
	var key:String="M32|"+str(lay.sample)+"|"+str(lay.revision)+"|"+str(lay.get("scenery","B1"))
	if v.scene_key==key and is_same(v.sample_route,b.route):return
	v.scene_key=key;v.sample_route=b.route;v.sample_map=b.map
	var theme:=NativeTheme.visual_spec_for_region(lay.region)
	var mode:String=SEASONS[int(lay.zone)]
	if str(theme.get("visual_id",""))!="s74_"+mode+"_region":
		push_error("M32 unexpected region visual id "+str(theme.get("visual_id")));return
	v.road_samples.clear()
	v.route_surface.external_wet_art=b.has("sluice_auto")
	var wet:=int("wetland" in m.level().enabled_terrain) if b.route.get("version",1)==2 else -1
	v.route_surface.setup(b.route,b.map,v.app.art,theme,wet)
	for lane in b.route.paths.size():
		for d in range(0,int(m.path_length(lane))+1,10):
			v.road_samples.append(m.enemy_position({"lane":lane,"distance":d}))
	v.cache_route_directions()
	v.build_scene_decor()
	v.ground_markers.queue_redraw();v.build_ground_details();v.ambient_seeds.clear()
	var roads:Array[Vector2]=[];roads.assign(v.road_samples)
	var occupied:=PackedVector2Array()
	for cell in preload("res://scripts/garden_guard/m13/generated/core/m45_treasure_footprint.gd").treasure_cells(lay):occupied.append(foot(Vector2i(int(cell)%15,int(cell)/15)))
	for cell in lay.seals:occupied.append(foot(Vector2i(int(cell)%15,int(cell)/15)))
	for xy in lay.facility_cells:occupied.append(foot(Vector2i(xy[0],xy[1])))
	for meta:Dictionary in lay.lane_meta:occupied.append(foot(meta.start_cell))
	var goals:Array[Vector2]=[]
	for c:Vector2i in lay.goal_cells:goals.append(foot(c))
	# Protect the actual roof-local bar as well as its home cell when choosing
	# fire, insect and squirrel anchors (especially at two independently moving HP values).
	for t:Dictionary in v.m32_terminal_probe().targets:
		var bar:Vector2=t.bar
		for offset in [-40.,0.,40.]:occupied.append(bar+Vector2(offset,0.))
	var fixtures:=PackedVector2Array()
	for n:Sprite2D in v.decor_nodes:
		var r:Rect2=n.get_meta("board_rect");fixtures.append(r.position+r.size*Vector2(.5,.88))
	var surfaces:Array[Rect2]=v._atmosphere_prop_footprints()
	var perches:PackedVector2Array=v._scenery_perch_points(occupied,goals)
	var reduced:bool=m.state.settings.reduced_motion
	# Layout/sample is a visual seed only. Never alias to a postcard, activate
	# G290's experimental shader, or use the source campaign level's biome.
	v.atmosphere_pilot.configure(mode,roads,occupied,goals,fixtures,lay.sample,perches,Rect2(),surfaces)
	if mode=="forest":_anchor_torches(v,roads,occupied,goals,lay)
	v.atmosphere_pilot.advance(0.0,false,reduced,false)
	v.atmosphere_snow.visible=mode=="snow"
	v.atmosphere_snow_tier=-1
	if mode=="snow":
		v.atmosphere_snow_tier=v.m32_snow_tier(b)
		v.atmosphere_snow.configure(v.atmosphere_snow_tier,occupied,goals)
		v.atmosphere_snow.set_road_points(PackedVector2Array(roads));v.atmosphere_snow.advance(0.,false,reduced,false)
		v.snowbank=Holiday.new();v.snowbank.mount(v,lay,occupied,goals)
	v.atmosphere_ancient.visible=mode=="ancient"
	if mode=="ancient":
		v.atmosphere_ancient.configure(roads,occupied,goals,fixtures);v.atmosphere_ancient.advance(0.,false,reduced,false)
	v.route_surface.wetland_ripple_draw=Callable()
	v.atmosphere_summer.visible=mode=="summer";v.atmosphere_summer_life.visible=mode=="summer"
	v.summer_light.visible=mode=="summer";v.summer_breeze.visible=mode=="summer"
	if mode=="summer":
		var sc:=theme.duplicate()
		var water:PackedVector2Array=v.route_surface.wet_road_marks if v.route_surface.campaign_wetland>=0 else PackedVector2Array(v.route_surface.wetland_cells)
		sc["atmosphere_level_id"]=lay.sample;sc["atmosphere_region"]=lay.region
		sc["summer_life_wetland_points"]=water;sc["summer_pond_surface_owner"]=v.route_surface
		sc["summer_life_prop_rects"]=surfaces;sc["summer_roam_perches"]=perches
		v.atmosphere_summer.configure(roads,occupied,goals,fixtures,sc)
		v.atmosphere_summer_life.configure(roads,occupied,goals,fixtures,sc)
		var crowns:Array[Rect2]=[]
		for n:Sprite2D in v.decor_nodes:
			var a:String=n.get_meta("alias","")
			# Native canopy aliases present in these two B1 maps. Cast shade from
			# them without swapping the actual atlas graphic for a new willow.
			if a.contains("willow") or a.contains("tree") or a in ["s74_summer_sprite_007","s74_summer_sprite_012","s74_summer_sprite_039","s74_summer_sprite_048","s74_summer_sprite_052"]:
				crowns.append(n.get_meta("board_rect"))
		var b1:={"level":lay.sample,"explicit_region":lay.region,"ponds":[],"stones":[],"dry_glades":[],"accents":[]}
		for layer in [v.summer_light,v.summer_breeze]:
			layer.configure(lay.sample,roads,occupied,goals,water,surfaces,crowns,v.atmosphere_summer,b1)
			layer.advance(0.,false,reduced,false)
	v.atmosphere_autumn.visible=mode=="autumn"
	if mode=="autumn":
		var ac:=theme.duplicate();ac["atmosphere_level_id"]=lay.sample;ac["autumn_prop_rects"]=surfaces
		v.atmosphere_autumn.configure(roads,occupied,goals,fixtures,ac);v.atmosphere_autumn.advance(0.,false,reduced,false)
	v.ambient.visible=false

static func _anchor_torches(v,roads:Array[Vector2],occupied:PackedVector2Array,goals:Array[Vector2],lay:Dictionary)->void:
	var picks:=PackedVector2Array()
	var candidates:=PackedVector2Array()
	# Prefer the edges of scenery, not the middle of a deployable grass pad.
	for obj:Dictionary in lay.props:
		var r:Rect2=obj.rect
		for frac in [.09,.91,.30,.70]:
			candidates.append(Vector2(r.position.x+r.size.x*float(frac),r.end.y-4.0))
	for x in [95,225,375,550,685,820]:candidates.append(Vector2(x,40));candidates.append(Vector2(x,522))
	for p in candidates:
		if v.AtmospherePilot._near(p,roads,33) or v.AtmospherePilot._near(p,occupied,44) or v.AtmospherePilot._near(p,goals,70):continue
		if v.AtmospherePilot._near(p,picks,105):continue
		picks.append(p)
		if picks.size()>=6:break
	if not picks.is_empty():
		v.atmosphere_pilot.torches=picks;v.atmosphere_pilot._update_visuals();v.atmosphere_pilot.queue_redraw()
