extends RefCounted
## Called only by G134's isolated launcher --model-test. Boundary edits below
## concern in-memory disposable fixtures, never production data or actual play.
const ACTORS=["bigmouth","healer","longneck","mushroom","fog","deepseek","claude","bell"]
const ROUTES=["bigmouth_bump","healer_relay","longneck_pierce","mushroom_burst","fog_runner","deepseek_rebound","claude_trap","bell_duet"]
const Grain=preload("res://scripts/garden_guard/s7_grain_pads.gd")
const Layout=preload("res://tests/m1_g134_layout.gd")

static func examine(m,actor:String,ck:Callable,where:String,moving:int=-1)->Array:
	var rows:Array=m.m1_recommend(actor,moving);var lay:Dictionary=m.m1_layout()
	var label:=where+" "+actor
	ck.call(rows.size()<=3 and rows==m.m1_recommend(actor,moving),"M2 deterministic shortlist "+label)
	var purposes:Dictionary={};var cells:Array=[]
	for r:Dictionary in rows:
		ck.call(r.has("reason") and not str(r.reason).is_empty() and m.m1_cell_state(r.cell_id)=="free" and m.placement_error(actor,lay.cell_to_pad[r.cell_id],moving).is_empty(),"M2 legal and explained "+label)
		ck.call(not purposes.has(r.purpose) and cells.all(func(c):return Layout.center(c).distance_to(Layout.center(r.cell_id))>=112.),"M2 roles + spaces distinct "+label)
		purposes[r.purpose]=true;cells.append(r.cell_id)
	return rows

static func seat(m,actor:String,target:Vector2)->int:
	var l:Dictionary=m.m1_layout();var best:=-1;var d:=INF
	for cell in l.pad_to_cell:
		var pad:int=l.cell_to_pad[cell]
		if m.m1_cell_state(cell)!="free" or not m.placement_error(actor,pad).is_empty():continue
		var dist:=Layout.center(cell).distance_squared_to(target)
		if dist<d:d=dist;best=pad
	if best<0 or not m.place(actor,best):return -1
	return int(m.state.battle.guardians.back().id)

static func run(m,ck:Callable,notes:Dictionary)->void:
	var b:Dictionary=m.state.battle;var lay:Dictionary=m.m1_layout()
	var matrix:Dictionary={};var ids:Array=[];b.food=200
	for actor:String in ACTORS:
		var empty:=examine(m,actor,ck,"empty")
		ck.call(not empty.is_empty(),"M2 usable empty-board advice "+actor)
		matrix[actor]={"empty":empty}
	for args in [["bigmouth",Vector2(400,225)],["longneck",Vector2(440,230)],["mushroom",Vector2(380,250)],["healer",Vector2(445,250)]]:
		var id:=seat(m,args[0],args[1]);ck.call(id>=0,"M2 assemble living team "+args[0]);ids.append(id)
	if ids.any(func(x):return x<0):return
	var live_food:int=b.food;var roster: Array=b.guardians.duplicate(true);var inventory:Dictionary=m.left.duplicate(true)
	for actor:String in ACTORS:
		var active:=examine(m,actor,ck,"mixed");matrix[actor].mixed=active
		ck.call(not active.is_empty(),"M2 relevant mixed-board recommendation "+actor)
	ck.call(b.food==live_food and roster==b.guardians and inventory==m.left,"M2 advice cannot spend, move, or change chests")
	for i in ACTORS.size():
		# Inject an already chosen route. Card candidates/RNG are not part of these checks.
		m.chosen_routes[ACTORS[i]]=ROUTES[i]
		var evolved:=examine(m,ACTORS[i],ck,"evolved")
		matrix[ACTORS[i]].evolved=evolved
		if ACTORS[i]=="claude":ck.call(evolved.all(func(r):return r.purpose!="shield"),"M2 paper trap never promises shields")
		if ACTORS[i]=="bell":ck.call(evolved.all(func(r):return r.purpose!="shields"),"M2 duet never promises shield pulse")
		m.chosen_routes.erase(ACTORS[i])
	b.food=0
	ck.call(m.m1_recommend("mushroom").is_empty(),"M2 cannot recommend unaffordable recruitment")
	ck.call(m.m1_recommend("bigmouth",ids[0]).is_empty(),"M2 no move advice for a deployed partner")
	b.food=200
	var choice:=examine(m,"bigmouth",ck,"fresh recruit after quote")
	ck.call(not choice.is_empty(),"M2 new recruits retain useful ranking with fixed feet")
	if not choice.is_empty():
		var dest:int=lay.cell_to_pad[choice[0].cell_id];var from_pad:int=m.unit(ids[0]).pad;var grain:int=b.food
		ck.call(not m.swap_guardian(ids[0],dest) and m.unit(ids[0]).pad==from_pad and b.food==grain,"M2 recommendation for new recruits cannot move old unit")
		ck.call(m.place("bigmouth",dest) and m.unit(ids[0]).pad==from_pad,"M2 neighboring deployment is independent of old unit")
		var after:=examine(m,"bigmouth",ck,"after new recruit")
		ck.call(after.all(func(r):return r.cell_id!=lay.pad_to_cell[dest]) and m.m1_cell_state(lay.pad_to_cell[from_pad])=="occupied","M2 newly occupied recommendation excluded; original still occupied")
	var c:int=lay.seals[0];ck.call(Grain.buy(m,lay.cell_to_pad[c]).is_empty() and m.m1_cell_state(c)=="free","M2 unlock retains actual transaction")
	var cache:int=lay.boxes.box
	var who:Dictionary=m.unit(ids[0])
	var n:int=m.left.box
	for _i in n:m.chip("box",who,"fixture",m.points.box)
	ck.call(m.m1_cell_state(cache)=="free" and m.left.box==0,"M2 broken box is legal grass")
	examine(m,"mushroom",ck,"terrain changed")
	ck.call(m.recall(ids[2]),"M2 recall releases real position")
	examine(m,"healer",ck,"after recall")
	var eater:int=ids[0];m.unit(eater).hp=0
	ck.call(m.m1_recommend("bigmouth",eater).is_empty(),"M2 fallen cannot be suggested as mover")
	while b.guardians.size()<m.team_cap():
		if seat(m,"bigmouth",Vector2(530,200))<0:break
	ck.call(b.guardians.size()==m.team_cap() and m.m1_recommend("healer").is_empty(),"M2 full roster has no ordinary free-cell suggestions")
	ck.call(m.m1_recommend("longneck",ids[1]).is_empty(),"M2 full roster cannot use recommendations to move")
	m.m2_enabled=false
	var legacy:Array=m._m1_hints.for_actor(m,"longneck",ids[1])
	ck.call(m.m1_recommend("longneck",ids[1])==legacy,"M2 disabled returns exact original M1 ranking")
	m.m2_enabled=true
	ck.call(m.start_wave() and m.m1_recommend("healer").is_empty(),"M2 no combat deployment")
	notes.m2_advice={"matrix":matrix,"fixture":"Food/route/chest/fallen boundaries only; actual recruit, rejected movement, recall, seal and wave transactions; no human balancing claims."}
