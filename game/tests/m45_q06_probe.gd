extends RefCounted
## Native basket target, strict lane-isolated normal economy policies. No HP or enemy edits.
const G=preload("res://tests/m1_g134_gallery.gd")
const Shop=preload("res://tests/m3_play_gallery.gd")
const Policy=preload("res://tests/m32_test_policy.gd")
const Term=preload("res://tests/m32_terminal_art.gd")

static func score_site(m,actor:String,lane:int,strict:bool)->int:
	var lay:Dictionary=m.m1_layout();var b:Dictionary=m.state.battle
	var length:=[float(m.path_length(0)),float(m.path_length(1))]
	var best:=-1;var best_score:=-INF
	for pad:int in lay.pad_to_cell.size():
		if not m.placement_error(actor,pad).is_empty():continue
		var pos:Vector2=m.pad_position(pad)
		var radius:float=m.guardian_stats({"actor":actor,"hp":1,"pad":pad,"id":-1}).radius
		if actor=="bigmouth":radius=minf(radius,72.)
		var score:=[0.,0.];var contact:=[0,0]
		for j in 2:
			for d:int in range(0,ceili(length[j])+1,14):
				var p:Vector2=m.enemy_position({"lane":j,"distance":d})
				if pos.distance_to(p)>radius:continue
				contact[j]+=1
				var weight:=1.1+float(d)/maxf(1.,length[j])*.2
				for g:Dictionary in b.guardians:
					if int(g.hp)>0 and m.pad_position(g.pad).distance_to(p)<minf(160.,float(m.guardian_stats(g).radius)):
						weight*=.82
				score[j]+=weight
		if contact[lane]==0 or (strict and contact[1-lane]>0):continue
		# Deployment policy favors repeated coverage and near-exclusive corridors.
		var value:float=score[lane]-score[1-lane]*(3.0 if strict else .35)
		if actor=="bigmouth" and contact[lane]<3:value-=5.0
		if value>best_score:best_score=value;best=pad
	return best

static func place_paid(m,lane:int,strict:bool,kinds:Array,actions:Array)->bool:
	var b:Dictionary=m.state.battle
	for actor:String in kinds:
		if not m.can_recruit(actor) or int(m.definition(actor).cost)>int(b.food):continue
		var seat:=score_site(m,actor,lane,strict)
		if seat<0:continue
		var food:int=b.food
		if not m.place(actor,seat):continue
		actions.append({"guard":actor,"lane":lane,"cell":m.m1_layout().pad_to_cell[seat],"cost":food-int(b.food),"food":b.food})
		return true
	return false

static func play_policy(t,m,policy:String)->Dictionary:
	var b:Dictionary=m.state.battle
	var row:Dictionary={"policy":policy,"initial_food":int(b.food),"seed":b.seed,"waves":[],"losses":[]}
	var fixed_side:int=0 if policy=="only-top" else (1 if policy=="only-bottom" else -1)
	for wi:int in m.level().waves.size():
		b=m.state.battle
		if b.phase!="prep":break
		var w:Dictionary={"wave":wi+1,"basket_before":b.goal.hp.duplicate(),"food_before":int(b.food),"actions":[],"damage":[],"guards":[]}
		Policy.tend(m,wi,policy,w.actions)
		var alive:int=b.guardians.filter(func(g):return g.hp>0).size()
		for n:int in range(alive,4+wi*2):
			var lane:int=fixed_side if fixed_side>=0 else n%2
			# In a deliberately lopsided opening leave only one guard in the
			# opposite district, then respond to the actual damaged target.
			if policy=="late-reinforcement":
				if wi==0:lane=1 if n==0 else 0
				elif b.goal.hp[0]!=b.goal.hp[1]:lane=0 if b.goal.hp[0]<b.goal.hp[1] else 1
			var preferred:Array=["mushroom","longneck","bigmouth","deepseek"] if n%2==0 else ["longneck","mushroom","bigmouth","deepseek"]
			if not place_paid(m,lane,fixed_side>=0,preferred,w.actions):break
		if fixed_side<0 and wi>0:
			for g:Dictionary in b.guardians:
				if g.hp>0 and m.eligible(g) and m.train(m.quote(g.id)):
					w.actions.append({"evolve":g.id,"food":b.food});break
		w.guards=b.guardians.map(func(g):return [g.actor,m.m1_layout().pad_to_cell[g.pad],g.id])
		if not m.start_wave():t.verify(false,"native Q06 start "+policy);break
		var ticks:=0;var previous:Array=b.goal.hp.duplicate()
		while b.phase=="battle" and ticks<8000:
			m.events.clear();m.tick();ticks+=1
			if previous!=b.goal.hp:
				w.damage.append({"tick":ticks,"before":previous.duplicate(),"after":b.goal.hp.duplicate()})
				previous=b.goal.hp.duplicate()
		w.ticks=ticks;w.basket_after=b.goal.hp.duplicate();w.hp_reason=b.goal.get("result","")
		w.phase=b.phase;w.food=int(b.food);row.waves.append(w)
		t.verify(ticks<8000,"Q06 bounded isolated natural wave "+policy+"/"+str(wi+1))
		if b.phase=="reward":w.rewards=Policy.cards(t,m,policy)
	row.phase=b.phase;row.final_baskets=b.goal.hp.duplicate();row.hp_reason=b.goal.get("result","")
	if b.phase=="defeat":
		var lost:Array=[]
		for i in 2:
			if int(b.goal.hp[i])==0:lost.append(i)
		row.losses=lost
		var restored:bool=m.restart_campaign() and m.state.battle.goal.hp==[6,6] and m.state.battle.phase=="prep" and m.state.battle.guardians.is_empty()
		row.retry={"restored":restored,"hp":m.state.battle.goal.hp.duplicate(),"wave":m.state.battle.wave}
		t.verify(restored,"real dual defeat retries into two fresh baskets: "+policy)
	return row

static func compare(t,c:Dictionary)->Dictionary:
	var m=t.model_for("","N");var lay:Dictionary=m.m1_layout()
	var a:=Term.directions(lay,0);var b:=Term.directions(lay,1)
	var ok:bool=m.state.battle.goal.hp==[6,6] and a.end_cell==a.home_cell and b.end_cell==b.home_cell and a.home_cell!=b.home_cell
	t.verify(ok,"native two independent terminal/index records")
	var rows:Array=[]
	for p:String in ["only-top","only-bottom","balanced","late-reinforcement"]:
		m=t.model_for("","N");rows.append(play_policy(t,m,p))
	# Failure must be caused by the intentionally ignored side, not one shared pot.
	for i in 2:
		var r:Dictionary=rows[i]
		t.verify(r.phase=="defeat" and r.losses==[1-i] and r.hp_reason=="basket_lost", "natural ignored basket "+str(1-i)+" actually lost; other basket still alive")
	return {"actual_endpoints":[str(a.end_cell),str(b.end_cell)],"strategies":rows,
		"scope":"native normal-grain AI policies, no HP/position/spawn edits; not human gameplay"}

## Inspect the actual native ribbon arrays. This distinguishes a short rounded
## road cap from a phantom outgoing centerline or a border-extension bug.
static func mesh_receipt(t,surface,lay:Dictionary)->Dictionary:
	var mesh:ArrayMesh=surface.road_mesh
	var caps:Dictionary=surface.m3_cap_mesh_audit()
	var rows:Array=[];var origins:Dictionary={}
	for lane:Dictionary in lay.lane_meta:origins[Term.point(lane.start_cell)]=true
	t.verify(surface.extensions.size()==2 and surface.extensions.keys().all(func(k):return origins.has(k)),"only the two physical entrance mouths may extend to the screen")
	if mesh==null or mesh.get_surface_count()!=2:
		t.verify(false,"actual dual road ribbon lacks its separate rounded caps");return {}
	var base:Variant=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var cap_vertices:Variant=mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
	for lane:Dictionary in lay.lane_meta:
		var endpoint:=Term.point(lane.end_cell);var dir:=Vector2(lane.last_dir);var side:=dir.orthogonal()
		var gap:=INF;var outgoing:=0;var cap_reach:=0.0
		for j in range(3,base.size(),7):
			var offset:=Vector2(base[j].x,base[j].y)-endpoint
			gap=minf(gap,offset.length())
			if absf(offset.dot(side))<.3 and offset.dot(dir)>.3 and offset.dot(dir)<=112.:outgoing+=1
		for vertex in cap_vertices:
			var offset:=Vector2(vertex.x,vertex.y)-endpoint
			if offset.length()<=28.:cap_reach=maxf(cap_reach,offset.dot(dir))
		var actual_cap:Vector2=surface.endcaps.get(endpoint,Vector2.ZERO)
		t.verify(gap<.1 and outgoing==0 and not surface.extensions.has(endpoint) and actual_cap.is_equal_approx(dir) and cap_reach>0. and cap_reach<=16.3,
			"real ribbon ends at basket "+str(lane.goal_index)+"; rounded cap only, no outgoing road")
		rows.append({"basket":int(lane.goal_index),"terminal":str(endpoint),"direction":str(dir),
			"center_gap_px":gap,"outgoing_center_vertices_within_two_cells":outgoing,"rounded_cap_reach_px":cap_reach})
	t.verify(int(caps.get("checked",0))==2 and is_equal_approx(float(caps.get("terminal_width_factor",0.)),1.0),"both independent terminal caps have full road width")
	return {"native_ribbon_surface_count":mesh.get_surface_count(),"caps":caps,"terminal_mesh":rows,"scope":"actual ArrayMesh arrays, not a coordinate-only assertion"}

static func run(t)->void:
	var m=t.app.model;var b:Dictionary=m.state.battle;var v=t.app.main_view
	var lay:Dictionary=m.m1_layout();var data:Array=[]
	t.verify(b.goal.kind=="dual" and b.goal.hp==[6,6] and lay.goal_cells.size()==2,"real separate basket pools")
	for i in 2:
		var d:Dictionary=v.m32_basket_body(i);var end:Vector2=Term.point(d.end_cell)
		var basket_id:int=d.end_cell.y*15+d.end_cell.x
		t.verify(d.home_cell==d.end_cell and d.body.has_point(end) and m.m1_cell_state(basket_id)=="goal","actual basket foot/occupied terminal "+str(i))
		data.append({"lane":i,"body":str(d.body),"health_plate":str(d.bar),"world_endpoint":str(end),"grid_cell":basket_id})
	t.verify(not v.m32_basket_frame(0).intersects(v.m32_basket_frame(1)) and v.basket_warning_plate(0,Vector2.ZERO).distance_to(v.basket_warning_plate(1,Vector2.ZERO))>120.,"separate native warning plates")
	var mesh:=mesh_receipt(t,v.route_surface,lay)
	await t.shot("dual-01-ready")
	for i in b.plots.size():
		if m.mature(i):await t.click_control(v.plot_buttons[i])
	var actions:Array=[]
	for i in 2:
		var k:=score_site(m,"longneck",i,false)
		if k<0 or await Shop.buy(t,"longneck",int(lay.pad_to_cell[k]))<0:
			t.verify(false,"paid longneck deployment in basin "+str(i));return
		actions.append(int(lay.pad_to_cell[k]))
	await G.tap(t,actions[0]);await t.shot("dual-02-range-top")
	await G.tap(t,actions[1]);await t.shot("dual-03-range-bottom")
	await t.click_control(v.start)
	t.verify(b.phase=="battle","native wave start with two paid defenders")
	var lanes:Dictionary={};var until:=Time.get_ticks_msec()+6000
	while b.phase=="battle" and Time.get_ticks_msec()<until:
		for e:Dictionary in b.enemies:lanes[int(e.lane)]=true
		await t.frames(2)
		if lanes.size()==2:break
	t.verify(lanes.has(0) and lanes.has(1),"real monsters spawned on both independent lanes")
	await t.shot("dual-04-combat")
	t.opening["dual_receipt"]={"targets":data,"mesh":mesh,"guard_feet":actions,"lanes":lanes.keys(),"basket_hp":b.goal.hp.duplicate(),"tick":b.tick,
		"scope":"native viewport input, real recruit/attack wave, not an artificial clear"}
