extends "res://tests/s7_sluice_g152_04_pool_options.gd"
# Only a G152 proof. The current, pond and shores are one mesh/one shader surface.
# No former road film, texture atlas for water, second surface or wet-logic modification.
const Liquid=preload("res://tests/s7_sluice_contiguous_surface_preview.gdshader")
const Ground=preload("res://scripts/garden_guard/s5_ground_art.gd")
var aquatic:Node2D
var liquid_material:ShaderMaterial
var old_texture:=false
var view0:Node
var result_north:Dictionary={}
var result_south:Dictionary={}


func alpha_fade(x:float,lo:float,hi:float)->float:
	return smoothstep(lo,lo+16.,x)*(1.-smoothstep(hi-16.,hi,x))

func full_mesh(trace:PackedVector2Array,active:bool,include_wet:bool)->Dictionary:
	var pts:=PackedVector2Array();var ts:=PackedVector2Array();var colors:=PackedColorArray();var indices:=PackedInt32Array()
	var arclength:=0.;var wide:=0.;var throat:=0.;var max_wet_half:=0.;var wet_samples:=0
	var bank_y_min:=1000.;var bank_y_max:=-1000.;var nverts:=9
	for i in trace.size():
		if i>0:arclength+=trace[i].distance_to(trace[i-1])
		var z:=trace[i];var tangent:=trace[maxi(0,i-1)].direction_to(trace[mini(trace.size()-1,i+1)])
		var x:=z.x-wet.x
		var locally_wet:=include_wet and absf(z.y-wet.y)<25.0 and absf(x)<82.0
		var reach:=0.
		if locally_wet:
			reach=1.-smoothstep(28.,57.,absf(x))
			# Smooth asymmetry in the bed, one surface; the road center and main travel line stay visible.
			z.y=lerpf(z.y,wet.y+.75*sin(.117*x),1.-smoothstep(54.,82.,absf(x)))
		var alpha:=smoothstep(0.,12.,float(i)*2.)*smoothstep(0.,27.,float(trace.size()-i-1)*2.)
		if not active:
			if not locally_wet:continue
			alpha*=alpha_fade(x,-61.,61.)
		var half:=lerpf(7.4,21.15,reach)*(1.+0.045*sin(arclength*.091)+.028*sin(arclength*.167))
		if absf(x)<13. and locally_wet:
			wide=maxf(wide,half*2.)
		if locally_wet and absf(x)>58. and absf(x)<72.:
			throat=maxf(throat,half*2.)
		if locally_wet and alpha>.004:
			max_wet_half=maxf(max_wet_half,half)
			bank_y_min=minf(bank_y_min,z.y-half);bank_y_max=maxf(bank_y_max,z.y+half)
			wet_samples+=1
		var side:=tangent.orthogonal()
		for j in nverts:
			var u:=float(j)/float(nverts-1);var q:=u*2.-1.
			var k:=pts.size()
			pts.append(z+side*q*half);ts.append(Vector2(arclength,u))
			colors.append(Color(reach,1. if active else 0.,0.,alpha))
			if k>=nverts and j>0:
				indices.append_array(PackedInt32Array([k-nverts-1,k-nverts,k,k-nverts-1,k,k-1]))
	var data:Array=[];data.resize(Mesh.ARRAY_MAX);data[Mesh.ARRAY_VERTEX]=pts;data[Mesh.ARRAY_TEX_UV]=ts;data[Mesh.ARRAY_COLOR]=colors;data[Mesh.ARRAY_INDEX]=indices
	var a:=ArrayMesh.new()
	if not pts.is_empty():a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return {"mesh":a,"water_width":wide,"run_width":throat,"bank_min":bank_y_min,"bank_max":bank_y_max,"max_wet_half":max_wet_half,"wet_samples":wet_samples}

func attach_ink()->void:
	if is_instance_valid(aquatic):aquatic.queue_free()
	plate_layer=view0.road_arrow_layer
	aquatic=Node2D.new();aquatic.name="Private_ContinuousWaterOnly";plate_layer.get_parent().add_child(aquatic)
	plate_layer.get_parent().move_child(aquatic,plate_layer.get_index())
	aquatic.transform=plate_layer.transform;aquatic.z_index=plate_layer.z_index
	liquid_material=ShaderMaterial.new();liquid_material.shader=Liquid;aquatic.material=liquid_material
	aquatic.draw.connect(paint_liquid)
	var ground:Node2D=view0.ground_markers
	if ground.draw.is_connected(view0.draw_ground_markers):ground.draw.disconnect(view0.draw_ground_markers)
	if not ground.draw.is_connected(paint_ground_without_film):ground.draw.connect(paint_ground_without_film)

func paint_ground_without_film()->void:
	# Exact default layer behavior, minus the former water asset. No touch to wet cells.
	var m=app.model;var ground:Node2D=view0.ground_markers
	if not m.is_s5():return
	view0.draw_decor_shadows(ground)
	if old_texture:InsetPaint.paint_water(ground,view0.MAP_ORIGIN+m.Sluice._pool_center(m.state.battle))
	var material:Dictionary=view0.route_surface.theme.get("pad",{})
	for i in m.map_data().pads.size():
		var p:Vector2=view0.MAP_ORIGIN+m.pad_position(i)
		if m.GrainPads.blocked(m.state.battle,i):Ground.sealed_pad_floor(ground,p,view0.is_raised_pad(i))
		else:Ground.pad_ground(ground,p,view0.is_raised_pad(i),material)

func paint_liquid()->void:
	if old_texture:return
	var m=app.model;var b:Dictionary=m.state.battle
	var south:int=m.Sluice.destination(b)
	if south==1 and not result_south.is_empty():
		aquatic.draw_mesh(result_south.current.mesh,null)
	elif not result_north.is_empty():
		aquatic.draw_mesh(result_north.current.mesh,null)
		aquatic.draw_mesh(result_south.standing.mesh,null)

func take(name0:String,now:float)->void:
	liquid_material.set_shader_parameter("clock_s",now)
	view0.ground_markers.queue_redraw();aquatic.queue_redraw();plate_layer.queue_redraw()
	await frames(2);await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	ck(im.save_png(path.path_join(name0+".png"))==OK,"capture "+name0)

func make_meshes(b:Dictionary,m,original_wave:int,wave_n:int,wave_s:int)->void:
	b.wave=wave_n
	result_north={"current":full_mesh(real_trace(b,m),true,false)}
	b.wave=wave_s
	var trace:=real_trace(b,m)
	result_south={"current":full_mesh(trace,true,true),"standing":full_mesh(trace,false,true)}
	b.wave=original_wave

func wet_witness(wi:int)->void:
	var m=app.model;var b:Dictionary=m.state.battle
	b.wave=wi;b.grown_waves=[]
	for i in range(wi):b.grown_waves.append(i)
	var best:=-1
	var score:=-INF
	for j in m.map_data().pads.size():
		var p:Vector2=m.pad_position(j)
		if p.x>score and not m.GrainPads.blocked(b,j):
			score=p.x;best=j
	ck(best>=0 and m.place("bigmouth",best),"normal distant defender placement")
	view0.refresh()
	await frames(2)
	view0.start.pressed.emit();app.paused=true
	ck(b.phase=="battle","real Start Defense launched actual wave")
	var prior:={}
	var sample_before:=0.;var sample_water:=0.;var sample_after:=0.;var has_status:=false;var about:=0
	for i in 970:
		if b.phase!="battle":break
		m.tick()
		for e:Dictionary in b.enemies:
			if not e.has("slow") or e.get("actor")!="slime" or int(e.lane)<2:continue
			var p:Vector2=m.enemy_position(e)
			if absf(p.y-wet.y)>2. or about>0 and e.id!=about:continue
			var previous:float=float(prior.get(e.id,e.distance));var speed0:float=float(e.distance)-previous;prior[e.id]=e.distance
			if speed0<=0.:continue
			if p.x<wet.x-61 and p.x>wet.x-100 and float(e.slow)==0.:
				about=e.id
				sample_before=speed0
			if sample_before>0. and absf(p.x-wet.x)<28. and float(e.slow)>0.:
				sample_water=speed0
				if not has_status:
					view0.refresh();view0.sync_actors();await frames(3)
					has_status=view0.cast_origins.badge_rows.any(func(row):return row.id==about and row.label=="\u51cf\u901f")
					await take("G152-water-live-slow",1.6)
			if sample_water>0. and p.x>wet.x+61 and float(e.slow)==0.:
				sample_after=speed0
				break
		if sample_after>0:break
		if i%200==0:await process_frame
	var ratio:=sample_water/maxf(.0001,sample_before)
	ck(sample_before>0. and sample_water>0. and sample_after>0. and absf(ratio-.85)<.005 and is_equal_approx(sample_before,sample_after),"same unmodified enemy dry/wet/dry ratio actual 85%")
	ck(has_status,"actual slowed slime shows native text tag")
	evidence["wet_witness"]={"dry":sample_before,"wet":sample_water,"after":sample_after,"ratio":ratio,"tag":has_status,"actor":about}

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args or DisplayServer.get_name()=="headless":quit(2);return
	path=args[0].get_base_dir()
	app=AppScene.instantiate();root.add_child(app)
	var time_limit:=Time.get_ticks_msec()+16000
	while (app.main_view==null or app.main_view.board==null) and Time.get_ticks_msec()<time_limit:await process_frame
	if app.main_view==null:ck(false,"app ready");finish();return
	app.close_modal();var m=app.model
	for j in range(1,152):
		var id:="G%03d"%j
		if id not in m.state.profile.cleared:m.state.profile.cleared.append(id);m.unlock_clear(id)
	m.install_campaign_recruits(m.state.profile)
	m.state.settings.reduced_motion=true
	root.size=Vector2i(1600,900)
	if not await enter("G152"):ck(false,"real menu entry");finish();return
	view0=app.main_view;var b:Dictionary=m.state.battle
	if is_instance_valid(view0.sluice_river):view0.sluice_river.hide()
	wet=m.Sluice._pool_center(b)
	var n:=-1;var s:=-1
	for i in b.balance_level.sluice_waves.size():
		if n<0 and b.balance_level.sluice_waves[i].open==0:n=i
		if s<0 and b.balance_level.sluice_waves[i].open==1:s=i
	if mini(n,s)<0:ck(false,"find both legal schedule openings");finish();return
	make_meshes(b,m,b.wave,n,s)
	attach_ink()
	ck(m.Sluice.uses_inset_art(b) and b.route.wetland_cells.size()==2 and wet==Vector2(424,368),"unchanged atlas and authentic two wet cells")
	var metrics:Dictionary=result_south.current.duplicate();metrics.erase("mesh");evidence["surface"]=metrics
	ck(metrics.water_width>38. and metrics.run_width>12. and metrics.water_width/metrics.run_width>2.4,"continuous wet mouth at least 2.4x the creek")
	ck(metrics.bank_min>wet.y-24. and metrics.bank_max<wet.y+24.,"visible pond bank stays between road shoulders")
	b.wave=s;view0.refresh()
	old_texture=true;await take("G152-water-old",0.)
	old_texture=false;await take("G152-water-contiguous",0.)
	await take("G152-water-contiguous-phase2",2.6)
	b.wave=n;view0.refresh();await take("G152-water-north-stillpool",0.)
	m.state.settings.reduced_motion=true
	await wet_witness(s)
	finish()
