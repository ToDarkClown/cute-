extends "res://tests/s7_sluice_five_flow_visual.gd"
# G152 only. Scratch experiments for how the owner's chosen 04 runnel enters the real two-cell pool.
# Only this test scene ever draws these menus. No change to map, timings, status or wetness area.
var pick:=0  # 0 authentic pooled terrain alone, 1 previous 04, 2 pool mouth, 3 side feeder.
var flow_tex:ImageTexture
var mouth_meshes:Dictionary={}
var mesh_rows:Array[ArrayMesh]=[]
var wet:Vector2
var flow_time:=0.0
var hide_route_marks:=false

func expanded(raw:Array)->PackedVector2Array:
	var out:=PackedVector2Array([Vector2(raw[0][0],raw[0][1])])
	for k in range(1,raw.size()):
		var z:=Vector2(raw[k][0],raw[k][1]);var a:=out[-1];var off:=z-a
		var steps:=maxi(1,roundi(maxf(absf(off.x),absf(off.y))/56.))
		for j in range(1,steps+1):out.append(a+off*(float(j)/steps))
	return out

func real_trace(b,m)->PackedVector2Array:
	var fork:Vector2=m.Sluice.fork_point(b)
	var side:int=m.Sluice.destination(b)
	var al:=expanded(b.route.lanes[side*2]);var bl:=expanded(b.route.lanes[(1-side)*2])
	var n:=0
	while n<mini(al.size(),bl.size()) and al[-1-n].is_equal_approx(bl[-1-n]):n+=1
	var points:=PackedVector2Array()
	var start:=al.find(fork)
	if start<0:return points
	for i in range(start,al.size()-maxi(n,1)+1):points.append(al[i])
	var c:=Curve2D.new();c.bake_interval=2.
	c.add_point(points[0])
	for i in range(1,points.size()-1):
		var a:=points[i-1].direction_to(points[i]);var z:=points[i].direction_to(points[i+1]);var m0:=points[i]
		if a.dot(z)>.998:continue
		c.add_point(m0-a*14,Vector2.ZERO,a*7.84);c.add_point(m0+z*14,-z*7.84,Vector2.ZERO)
	c.add_point(points[-1])
	var out:=PackedVector2Array();var total:=c.get_baked_length()
	for k in range(20,int(total)-8,2):
		var s:=float(k);var raw:=c.sample_baked(s);var t:=c.sample_baked(s-1).direction_to(c.sample_baked(s+1))
		out.append(raw-t.orthogonal()*(9.+1.15*sin(s*.029)+.75*cos(s*.069))*smoothstep(21.,41.,s))
	return out

func interpolated_trace(a:PackedVector2Array,method:int)->PackedVector2Array:
	var path0:=PackedVector2Array()
	for z in a:
		var p:=z;var x:=p.x-wet.x
		if absf(p.y-wet.y)<22. and absf(x)<122. and method>=2:
			var local:=1.-smoothstep(57.,119.,absf(x))
			if method==2:
				# Left inlet meets the broader western end. Right outlet aligns with the narrow eastern lip.
				var mouth_y:float=wet.y+lerpf(.4,-.6,smoothstep(-30.,42.,x))
				p.y=lerpf(p.y,mouth_y,local)
			else:
				# Real wet cells remain unchanged; the narrow, readable main runnel curls around the LOWER bank.
				var edge:=wet.y+12.9+.95*cos(x*.061)
				p.y=lerpf(p.y,edge,local)
		path0.append(p)
	return path0

func flowing_mesh(a:PackedVector2Array,method:int)->ArrayMesh:
	var trace:=interpolated_trace(a,method)
	var vs:=PackedVector2Array();var uv:=PackedVector2Array();var co:=PackedColorArray();var ind:=PackedInt32Array()
	var samples_v:=[0.,.10,.23,.40,.56,.73,.88,1.]
	var l:=0.
	for j in trace.size():
		var p:=trace[j]
		if j>0:l+=p.distance_to(trace[j-1])
		var norm:=trace[maxi(0,j-1)].direction_to(trace[mini(trace.size()-1,j+1)]).orthogonal()
		var u:=1.-absf(fposmod(l/248.,2.)-1.)
		var x:=absf(p.x-wet.x)
		var near:=absf(p.y-wet.y)<24. and x<126.
		var half:=10.1*(1.+.027*sin(l*.061)+.032*cos(l*.039))
		var total_alpha:=.88*smoothstep(0.,8.,float(j)*2.)*smoothstep(0.,24.,float(trace.size()-j-1)*2.)
		var local:=0.;var bank:=0.;var fan:=0.
		if near:
			if method==1:
				var old:=((p-wet)/Vector2(67,24)).length()
				total_alpha*=smoothstep(.77,1.09,old)
			elif method==2:
				# Sediment and little stones fade before the original bank. A tapering fan transitions into one open sheet of water.
				local=1.-smoothstep(42.,98.,x);bank=1.-smoothstep(46.,91.,x)
				fan=(1.-smoothstep(52.,87.,x))*smoothstep(20.,47.,x)
				half=lerpf(half,13.2,fan)
				total_alpha*=smoothstep(23.,54.,x)*lerpf(1.,.79,local)
			elif method==3:
				local=1.-smoothstep(54.,99.,x);bank=.72*local
				half=lerpf(half,4.8,local)
				total_alpha*=lerpf(1.,.8,local)
		for h in samples_v.size():
			var v:=float(samples_v[h])
			var side:=absf(2.*v-1.)
			# Fade pigment at the expanded mouth, not the whole garden, and release the leaf texture before it touches still water.
			var margin:=1.-bank*smoothstep(.28,1.,side)*.97
			var v2:=lerpf(v,.49+(v-.5)*.47,bank)
			var tint:=Color(1.+.035*bank,1.+.030*bank,1.+.058*bank,total_alpha*margin)
			vs.append(p+norm*((v-.5)*2.*half));uv.append(Vector2(u,v2));co.append(tint)
			if j>0 and h>0:
				var k:=vs.size()-1;var cols:=samples_v.size()
				ind.append_array(PackedInt32Array([k-cols-1,k-cols,k,k-cols-1,k,k-1]))
	var ar:Array=[];ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX]=vs;ar[Mesh.ARRAY_TEX_UV]=uv;ar[Mesh.ARRAY_COLOR]=co;ar[Mesh.ARRAY_INDEX]=ind
	var res:=ArrayMesh.new();res.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar);return res

func branch_mouth(left:bool)->void:
	if mouth_meshes.has(left):
		plate_layer.draw_mesh(mouth_meshes[left],null);return
	# Side reservoir: a small curved feeder (only one or two px at the tip), not a second wet road.
	var a:=PackedVector2Array()
	if left:
		a=PackedVector2Array([Vector2(-77,12),Vector2(-64,11),Vector2(-58,8),Vector2(-53,5),Vector2(-44,1),Vector2(-35,.7)])
	else:
		a=PackedVector2Array([Vector2(37,-.2),Vector2(46,1.2),Vector2(54,5.5),Vector2(61,9),Vector2(67,10.7),Vector2(74,12.1)])
	var ws:=[1.5,3.0,3.5,3.6,3.5,2.0] if left else [2.,3.,3.7,3.7,3.,1.5]
	var al:=[.02,.22,.30,.29,.17,.02] if left else [.03,.17,.25,.31,.21,.025]
	var vs:=PackedVector2Array();var cs:=PackedColorArray();var idx:=PackedInt32Array()
	for j in a.size():
		var n:=a[maxi(0,j-1)].direction_to(a[mini(a.size()-1,j+1)]).orthogonal()
		for t in [-1.,0.,1.]:
			vs.append(wet+a[j]+n*t*float(ws[j]));cs.append(Color(.70,.85,.81,float(al[j])*(1.-absf(t))))
		if j>0:
			for h in [1,2]:
				var k:=3*j+int(h)
				idx.append_array(PackedInt32Array([k-4,k-3,k,k-4,k,k-1]))
	var ar:Array=[];ar.resize(Mesh.ARRAY_MAX);ar[Mesh.ARRAY_VERTEX]=vs;ar[Mesh.ARRAY_COLOR]=cs;ar[Mesh.ARRAY_INDEX]=idx
	var local:=ArrayMesh.new();local.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar)
	mouth_meshes[left]=local
	plate_layer.draw_mesh(mouth_meshes[left],null)

func soft_ripple(c:Vector2,span:float,bend:float,alpha:float)->void:
	for k in 12:
		var a:=float(k)/12.;var b:=float(k+1)/12.
		var q:=func(t):return c+Vector2((t-.5)*span, -sin(t*PI)*bend)
		var w:=sin((a+b)*.5*PI)
		plate_layer.draw_line(q.call(a),q.call(b),Color(.92,.97,.89,alpha*w*.88),.95,true)

func draw_option()->void:
	var model=app.model;var b:Dictionary=model.state.battle
	if pick>0 and mesh_rows.size()==3:
		plate_layer.draw_mesh(mesh_rows[pick-1],flow_tex)
		if pick==2:
			# Sparse curved highlights in the same current direction on the two lips only. Never paint a blue stripe over the basin.
			soft_ripple(wet+Vector2(-36.5,1.0),13.,2.35,.20)
			soft_ripple(wet+Vector2(34.5,-.15),10.0,1.55,.17)
		elif pick==3:
			branch_mouth(true);branch_mouth(false)
			soft_ripple(wet+Vector2(-43.,4.),7.2,1.12,.16)
	model.Sluice.paint_auto_dam(plate_layer,b,false,-1.)
	if not hide_route_marks:model.Sluice.paint_auto_cues(plate_layer,model,app.ui_theme.default_font,0.)

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args or DisplayServer.get_name()=="headless":quit(2);return
	path=args[0].get_base_dir()
	var im:=Image.load_from_file(ProjectSettings.globalize_path(RESEARCH).simplify_path().path_join("water-4.png"))
	if im.is_empty():ck(false,"04 art exists");finish();return
	flow_tex=ImageTexture.create_from_image(im)
	app=AppScene.instantiate();root.add_child(app)
	var time_limit:=Time.get_ticks_msec()+16000
	while (app.main_view==null or app.main_view.board==null) and Time.get_ticks_msec()<time_limit:await process_frame
	if app.main_view==null:ck(false,"app ready");finish();return
	app.close_modal();var model=app.model
	for j in range(1,152):
		var id:="G%03d"%j
		if id not in model.state.profile.cleared:model.state.profile.cleared.append(id);model.unlock_clear(id)
	model.install_campaign_recruits(model.state.profile)
	model.state.settings.reduced_motion=true
	root.size=Vector2i(1600,900)
	if not await enter("G152"):ck(false,"use player picker");finish();return
	var v=app.main_view;var b:Dictionary=model.state.battle;var wi:=-1
	for j in b.balance_level.sluice_waves.size():
		if b.balance_level.sluice_waves[j].open==1:wi=j;break
	if wi<0:ck(false,"authored real south opening");finish();return
	b.wave=wi
	v.refresh();v.sync_actors();await frames(3)
	plate_layer=v.road_arrow_layer
	plate_layer.draw.disconnect(v.draw_ground_arrows);plate_layer.draw.connect(draw_option)
	var trace:=real_trace(b,model);wet=model.Sluice._pool_center(b)
	ck(model.Sluice.destination(b)==1 and trace.size()>120,"actual irrigation branch via legal plan")
	ck(wet.is_equal_approx(Vector2(424,368)),"native wet pond stays anchored")
	ck(model.Sluice.uses_inset_art(b),"master atlas and pool are in use")
	for mode in range(1,4):mesh_rows.append(flowing_mesh(trace,mode))
	var with_meta:={}
	for mode in [2,3]:
		var adjusted:=interpolated_trace(trace,mode)
		var max_edge:=0.;var core:=0;var points:=[]
		for z in adjusted:
			var dx:=z.x-wet.x
			if absf(dx)<=100. and absf(z.y-wet.y)<28.:
				var h0:=13.3 if mode==2 else lerpf(10.8,4.8,1.-smoothstep(54.,99.,absf(dx)))
				max_edge=maxf(max_edge,absf(z.y-wet.y)+h0)
				if absf(dx)<=22.:core+=1
				points.append([snappedf(dx,.1),snappedf(z.y-wet.y,.1)])
		ck(max_edge<26. and core>12,"all visible edge pigment stays inside road and wet center unchanged, option "+str(mode))
		with_meta[str(mode)]={"max_edge_offset_logical":max_edge,"pool_core_samples":core,"route_samples_at_pond":points}
	evidence["candidate_bounds"]=with_meta
	for mode in 4:
		pick=mode
		hide_route_marks=false
		await snapshot("G152-pool-"+str(mode))
		hide_route_marks=true
		await snapshot("G152-clean-"+str(mode))
	plate_layer.draw.disconnect(draw_option);plate_layer.draw.connect(v.draw_ground_arrows)
	finish()
