extends "res://tests/s7_sluice_phase2_biome_native.gd"
# Isolated visual audition only. No game scene imports this test.
var samples:Array[ImageTexture]=[]
var snow_samples:Array[ImageTexture]=[]
var preview_variant:int=0
var ribbons:Array=[]

# The two historical audition launchers stage their original ten samples into fresh TEMP.
func flow_fixture_path(style:int,snow:=false)->String:
	assert(style >= 1 and style <= 5)
	return OS.get_environment("TEMP").path_join("s7-sluice-flow-fixture").path_join("water-%d%s.png" % [style,"-snow" if snow else ""])
var plate_layer:Node2D

func with_real_route(b,model)->PackedVector2Array:
	var fork:Vector2=model.Sluice.fork_point(b)
	var branch:int=model.Sluice.destination(b)
	var a:Array=b.route.lanes[branch*2]
	var other:Array=b.route.lanes[(1-branch)*2]
	var n:int=0
	while n<mini(a.size(),other.size()) and a[-1-n]==other[-1-n]:n+=1
	var end:int=a.size()-maxi(n,1)
	var knots:=PackedVector2Array()
	var started:=false
	for j in range(end+1):
		var p:=Vector2(a[j][0],a[j][1])
		if p==fork:started=true
		if started and (knots.is_empty() or not knots[-1].is_equal_approx(p)):knots.append(p)
	if knots.size()<2:return PackedVector2Array()
	var curved:=Curve2D.new()
	curved.bake_interval=2.0
	curved.add_point(knots[0])
	for j in range(1,knots.size()-1):
		var p:=knots[j]
		var f:=knots[j-1].direction_to(p);var z:=p.direction_to(knots[j+1]);var rad:=minf(14,minf(knots[j-1].distance_to(p),p.distance_to(knots[j+1]))*.42)
		if f.dot(z)>.998:continue
		curved.add_point(p-f*rad,Vector2.ZERO,f*rad*.56)
		curved.add_point(p+z*rad,-z*rad*.56,Vector2.ZERO)
	curved.add_point(knots[-1])
	var total:=curved.get_baked_length()
	var result:=PackedVector2Array()
	for s in range(20,int(total)-8,3):
		var d:=float(s); var p:=curved.sample_baked(d)
		var tangent:=curved.sample_baked(maxf(0,d-1)).direction_to(curved.sample_baked(minf(total,d+1)))
		# The runnel starts at the gate opening before curving into the inside shoulder.
		var pool:Vector2=model.Sluice._pool_center(b)
		var near_pool:float=0.0
		if branch==1 and absf(p.y-pool.y)<25.:
			near_pool=1.-smoothstep(58.,112.,absf(p.x-pool.x))
		p+=-tangent.orthogonal()*(9.0+1.15*sin(d*.029)+.75*cos(d*.069))*smoothstep(21.,41.,d)*(1.-near_pool)
		result.append(p)
	return result

func mesh_for(trace:PackedVector2Array,variant:int,pool:Vector2,side:int)->ArrayMesh:
	var half:float=[10.4,10.5,10.8,10.1,10.4][variant]
	var period:float=[265.,257.,278.,248.,230.][variant]
	var vs:=PackedVector2Array();var uv:=PackedVector2Array();var colors:=PackedColorArray();var inds:=PackedInt32Array()
	var l:=0.
	for j in trace.size():
		var p:=trace[j]
		if j>0:l+=p.distance_to(trace[j-1])
		var n:=trace[maxi(0,j-1)].direction_to(trace[mini(trace.size()-1,j+1)]).orthogonal()
		var width:=half*(1.0+.027*sin(l*.061)+.032*cos(l*.039))
		var fade:=smoothstep(0.,8.,float(j)*3.)*(1.-smoothstep(0.,32.,(float(j-trace.size()+1))*3.+32.))
		if side==1:
			# Underlay the authentic wetland only in the two game cells; no duplicate pool.
			var wet:=((p-pool)/Vector2(67,24)).length()
			fade*=smoothstep(.66,.96,wet)
		# Mirrored mapping keeps cropped hand-painted end textures continuous.
		var u:=1.-absf(fposmod(l/period,2.)-1.)
		vs.append(p-n*width);vs.append(p+n*width)
		uv.append(Vector2(u,0));uv.append(Vector2(u,1))
		var alpha:float=([.88,.89,.84,.88,.87][variant] as float)*fade
		var tint:=Color(1.,1.,1.,alpha);colors.append(tint);colors.append(tint)
		if j>0:
			var k:=j*2
			inds.append_array(PackedInt32Array([k-2,k-1,k,k,k-1,k+1]))
	var arr:Array=[];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=vs;arr[Mesh.ARRAY_TEX_UV]=uv;arr[Mesh.ARRAY_COLOR]=colors;arr[Mesh.ARRAY_INDEX]=inds
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	return mesh

func paint_demo()->void:
	var m=app.model;var b:Dictionary=m.state.battle
	if preview_variant>0 and ribbons.size()==5:
		var colors:Array[ImageTexture]=snow_samples if b.level=="G292" else samples
		plate_layer.draw_mesh(ribbons[preview_variant-1],colors[preview_variant-1])
	# The actual two-frame atlas, cues, draw order, actor layer and HUD stay native.
	m.Sluice.paint_auto_dam(plate_layer,b,false,-1.)
	m.Sluice.paint_auto_cues(plate_layer,m,app.ui_theme.default_font,0.)

func snapshot(tag:String)->void:
	plate_layer.queue_redraw()
	await frames(2);await RenderingServer.frame_post_draw
	var im=root.get_texture().get_image()
	ck(im.save_png(path.path_join(tag+".png"))==OK,"write "+tag)

func play_set(id:String)->void:
	if not await enter(id):ck(false,"real picker "+id);return
	var m=app.model;var v=app.main_view;var b:Dictionary=m.state.battle
	ck(m.Sluice.automatic(b) and m.Sluice.uses_inset_art(b),"approved master "+id)
	plate_layer=v.road_arrow_layer
	plate_layer.draw.disconnect(v.draw_ground_arrows);plate_layer.draw.connect(paint_demo)
	for side in ([1,0] if id=="G152" else [1]):
		var wi:int=-1
		for j in b.balance_level.sluice_waves.size():
			if int(b.balance_level.sluice_waves[j].open)==side:wi=j;break
		if wi<0:ck(false,"authored open branch "+id);continue
		b.wave=wi
		ck(m.Sluice.destination(b)==side,id+" real schedule "+str(side))
		var trace:=with_real_route(b,m)
		ck(trace.size()>24,id+" private open branch exists")
		if trace.size()<25:continue
		var pool:Vector2=m.Sluice._pool_center(b)
		ribbons=[]
		for j in 5:ribbons.append(mesh_for(trace,j,pool,side))
		v.refresh();v.sync_actors();await frames(2)
		var prefix:=id+("-S" if side==1 else "-N")
		var tr:Transform2D=plate_layer.get_global_transform_with_canvas()
		var scale_to_px:Transform2D=root.get_stretch_transform()
		var fork:Vector2=m.Sluice.fork_point(b)
		var meta:Dictionary={"logical_trace":[],"fork":str(fork),"puddle":str(pool),"revision":b.balance_level.content_revision,"wave":wi+1,"region":SceneTheme.region_for_level(m.campaign,id),"canvas":str(tr),"stretch":str(scale_to_px),"size":str(root.get_texture().get_size())}
		for p:Vector2 in trace:meta.logical_trace.append([snappedf(p.x,.1),snappedf(p.y,.1)])
		evidence[prefix]=meta
		for variant in 6:
			preview_variant=variant
			await snapshot(prefix+"-"+str(variant))
	plate_layer.draw.disconnect(paint_demo);plate_layer.draw.connect(v.draw_ground_arrows);plate_layer.queue_redraw()
	ribbons=[]

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args or DisplayServer.get_name()=="headless":quit(2);return
	path=args[0].get_base_dir()
	for i in range(1,6):
		var im=Image.load_from_file(flow_fixture_path(i))
		if im==null or im.is_empty():ck(false,"texture "+str(i));finish();return
		samples.append(ImageTexture.create_from_image(im))
		var snow:=Image.load_from_file(flow_fixture_path(i,true))
		if snow==null or snow.is_empty():ck(false,"snow texture "+str(i));finish();return
		snow_samples.append(ImageTexture.create_from_image(snow))
	app=AppScene.instantiate();root.add_child(app)
	var end:=Time.get_ticks_msec()+18000
	while (app.main_view==null or app.main_view.board==null) and Time.get_ticks_msec()<end:await process_frame
	if app.main_view==null:ck(false,"entry");finish();return
	app.close_modal();var m=app.model
	for j in range(1,293):
		var id:="G%03d"%j
		if id not in m.state.profile.cleared:m.state.profile.cleared.append(id);m.unlock_clear(id)
	m.install_campaign_recruits(m.state.profile)
	m.state.settings.reduced_motion=true
	root.size=Vector2i(1600,900)
	for id in ["G152","G292"]:await play_set(id)
	finish()
