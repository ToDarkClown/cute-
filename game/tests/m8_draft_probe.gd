extends SceneTree
## Controlled real-model transactions. Never a natural-win receipt.
const Input67=preload("res://tests/m67_input.gd")
const Input45=preload("res://tests/m45_input.gd")
const Catalog=preload("res://tests/m45_catalog.gd")
const Rules=preload("res://tests/m8_draft_rules.gd")
const Session=preload("res://tests/m67_session.gd")
const TABLE={2:[[1],[1],[1]],3:[[1],[1,2],[1,2]],4:[[1],[1,2],[1,2,3]],5:[[1],[1,2],[1,2,3]],6:[[1],[1,3],[1,2,4]],7:[[1],[1,3],[1,3,5]]}
const AUTHORED={"G017":[1],"G021":[1],"G134":[1,3],"G200":[1,3,4],"G201":[1,3,4],"G278":[1,2,4],"G300":[1,3,4]}
var report_path:String=""
var checks:Array=[]
var failures:Array=[]
var identity:Dictionary={}
var witness:Dictionary={}

func _initialize()->void:run.call_deferred()
func workspace_tmp()->String:return ProjectSettings.globalize_path("res://").replace("\\","/").trim_suffix("/").get_base_dir()+"/tmp"
func verify(ok:bool,label:String,observed:Variant=null)->bool:
	checks.append({"check":label,"ok":ok,"observed":observed})
	if not ok:
		failures.append(label)
		print("M8 draft probe FAIL ",label,": ",observed)
	return ok
func model_for(c:Dictionary,p:Dictionary):
	Input67.effective=p
	Input45.effective=p
	return Input67.model(c,p)
func stage(m,wave:int,food:int)->void:
	var b:Dictionary=m.state.battle
	b.food=food;b.wave=wave;b.phase="prep";b.reward_queue.clear()
# Direct wave/food staging creates a controlled condition; target selection,
# slot occupancy, draw, choose, skip, quote, train and their receipts run natively.
func legal_pad(m,actor:String,lane:int)->int:
	var lay:Dictionary=m.m1_layout()
	for cell in range(120):
		if m.m1_cell_state(cell)!="free":continue
		var pad:int=int(lay.cell_to_pad[cell])
		if Rules.lane_reach(m,{"actor":actor,"id":-2,"pad":pad,"hp":1},lane):return pad
	return -1
func deploy(m,actor:String,lane:int)->int:
	var pad:int=legal_pad(m,actor,lane)
	if pad<0 or not m.place(actor,pad):return -1
	for g:Dictionary in m.state.battle.guardians:
		if g.pad==pad and g.actor==actor:return g.id
	return -1
func set_future(m,rows:Array)->void:
	var b:Dictionary=m.state.battle
	b.balance_level=b.balance_level.duplicate(true)
	for i in range(int(b.wave),b.balance_level.waves.size()):b.balance_level.waves[i].spawns=rows.duplicate(true)
	m._m8_foe_key=[]
func schedule_case(m,gid:String)->void:
	var cap:int=m.capacity()
	if gid in ["G001","G002","G003"] or AUTHORED.has(gid):
		var total:int=m.level().waves.size()
		var expected:Array=[]
		if AUTHORED.has(gid):
			var authored:Array=AUTHORED[gid].duplicate()
			if m.t10_early and gid in ["G200","G201"]:authored=[1,2,4]
			for w:int in authored.slice(0,cap):
				if w<total:expected.append(w)
		elif gid=="G003" and total>1:expected=[1]
		var actual:Array=[]
		for w in range(1,total+1):
			if m._evolution_wave(w,total):
				actual.append(w)
				if AUTHORED.has(gid):m._consume_slot()
		verify(not m._m8_ordinary_intermission() and actual==expected,gid+" keeps tutorial/authored schedule",[actual,expected,total,cap])
		m._claimed_sources.clear()
	else:
		for total:int in TABLE:
			var expected:Array=TABLE[total][cap-1]
			var actual:Array=[]
			for w in range(1,total+1):
				if m._evolution_wave(w,total):
					actual.append(w)
					m._claimed_sources["m8:offered_slots"]=actual.size()
			verify(actual==expected,gid+" native schedule "+str(total)+" waves "+str(cap)+" capacity",[actual,expected])
			m._claimed_sources.clear()
func purchase_case(c:Dictionary,p:Dictionary)->void:
	var m=model_for(c,p)
	if not verify(m!=null,"purchase model"):return
	stage(m,1,32)
	set_future(m,[{"lane":0,"enemy":"slime","at_tick":0},{"lane":0,"enemy":"slime","at_tick":24}])
	var one:int=deploy(m,"bigmouth",0)
	var two:int=deploy(m,"bigmouth",0)
	if not verify(one>=0 and two>=0 and one!=two,"two real guard placements on free cells",[one,two]):return
	verify("bigmouth_bump" in m.available_routes(),"no healer required for bite-charge")
	m._present()
	var opts:Array=m.current_route_options()
	verify(opts.has("bigmouth_bump"),"legal existing type appears",opts)
	var actors:Array=[];var future_count:int=0
	for key:String in opts:
		var actor:String=m.route_info(key).actor
		if not m._present_actor(actor):future_count+=1
		if actor not in actors:actors.append(actor)
	verify(opts.size()<=3 and actors.size()==opts.size() and future_count<=1,"draft distinct actors and <=1 future",[actors,future_count])
	m._present()
	verify(m.current_route_options()==opts and opts==m._draft(m.available_routes(),1),"reopen and deterministic same-wave draw",opts)
	if opts.is_empty():return
	var source:String=m._offer_source;var before:int=m.state.battle.food
	verify(not m.choose_balance_upgrade("bigmouth_bump",source+"-stale"),"wrong source cannot spend or choose")
	if not verify(m.choose_balance_upgrade("bigmouth_bump",source),"choose shared real route",m.state.battle.phase):return
	verify(not m.choose_balance_upgrade("bigmouth_bump",source) and m.selected_cards.size()==1,"duplicate selection rejected")
	verify(m.state.battle.food==before and m.route_for(one)==m.route_for(two) and m.tier(one)==0 and m.tier(two)==0,"free choice is shared, not two free purchases")
	var health:int=m.unit(one).hp
	var cooldown:Variant=m.unit(one).get("cooldown")
	var q1:Array=m.quote(one);var stale2:Array=m.quote(two)
	if not verify(not q1.is_empty() and m.train(q1),"pay E1"):return
	verify(m.state.battle.food==before-4 and m.tier(one)==1 and m.tier(two)==0 and not m.train(q1) and not m.train(stale2),"E1 debits 4; replay and stale sibling quote rejected")
	var q2:Array=m.quote(one)
	if not verify(not q2.is_empty() and m.train(q2),"pay E2"):return
	verify(m.state.battle.food==before-8 and m.tier(one)==2 and m.quote(one).is_empty() and not m.train(q2),"E2 debits another 4; no third purchase")
	verify(m.unit(one).hp==health and m.unit(one).get("cooldown")==cooldown,"no healing or attack reset by purchases")
	verify(m.train(m.quote(two)) and m.state.battle.food==before-12 and m.tier(two)==1 and m.tier(one)==2,"second instance independently buys")
	witness["transactions"]=m.training_receipts.duplicate(true)
func fallback_case(c:Dictionary,p:Dictionary)->void:
	var m=model_for(c,p)
	if not verify(m!=null,"fallback model"):return
	stage(m,1,0)
	verify(m.available_routes().is_empty(),"no resources or deployed partner, no legal directions")
	m._present()
	if not verify(m._live_projection() and m.current_route_options().is_empty() and not m.state.battle.candidates.is_empty(),"ordinary fallbacks real and reachable",m.state.battle.candidates):return
	var old:String=m._offer_source
	verify(m.decline_balance_reward(old) and int(m._claimed_sources.get("m8:offered_slots",0))==0,"ordinary fallback does not consume deferred opportunity")
	m._present()
	verify(not m._live_projection(),"fallback does not generate second screen at same boundary")
	stage(m,2,12)
	set_future(m,[{"lane":0,"enemy":"slime","at_tick":0},{"lane":0,"enemy":"slime","at_tick":20}])
	var one:int=deploy(m,"bigmouth",0)
	if not verify(one>=0,"deferred actor joins via recruitment"):return
	m._present()
	if not verify(m._live_projection() and not m.current_route_options().is_empty(),"missed offer available at next legal prep",m.current_route_options()):return
	var source:String=m._offer_source
	verify(m.decline_balance_reward(source) and int(m._claimed_sources.get("m8:offered_slots",0))==1 and m.chosen_routes.is_empty(),"explicit decline consumes opportunity but not food or route")
	m._present()
	verify(not m._live_projection() and not m.decline_balance_reward(source),"declining cannot reroll or spend again same wave")
func forecast_case(c:Dictionary,p:Dictionary)->void:
	var m=model_for(c,p)
	if not verify(m!=null,"forecast model"):return
	stage(m,1,18)
	var archer:int=deploy(m,"longneck",0)
	if not verify(archer>=0,"real prospective firing lane"):return
	for foe:String in ["wind_hare","clover_medic","shell_thrower","chestnut_slinger"]:
		set_future(m,[{"enemy":foe,"lane":0,"at_tick":0}])
		verify(("longneck_snipe" in m.available_routes())==(foe in ["shell_thrower","chestnut_slinger"]),"snipe future eligibility "+foe)
	set_future(m,[{"enemy":"shell_thrower","lane":0,"at_tick":0,"counterraid_group":"A"}])
	m.state.battle.counterraid_choice=""
	verify("longneck_snipe" not in m.available_routes(),"uncertain reinforcement does not promise a snipe")
	m.state.battle.counterraid_choice="A"
	verify("longneck_snipe" not in m.available_routes(),"removed reinforcement cannot qualify")
	m.state.battle.counterraid_choice="B"
	verify("longneck_snipe" in m.available_routes(),"committed surviving reinforcement qualifies")
func separation(c:Dictionary,p:Dictionary)->void:
	var m=model_for(c,p)
	if not verify(m!=null,"isolated progression model"):return
	verify(m.snapshot().get("experiment")=="m8","tag isolated profile explicitly")
	var legacy:Dictionary=p.duplicate(true)
	legacy.erase("m8")
	var other=Session.new()
	verify(other.enable_trial_session() and not other.configure_m67(c,legacy),"M8 launcher rejects plain M67 effective packet")
	var wrong:Dictionary=p.duplicate(true)
	wrong.m8.scripts["tests/m8_draft_rules.gd"]="0".repeat(64)
	verify(not other.configure_m67(c,wrong),"reject mismatched semantic source")
	m.m67_slot=m.m67_slot.duplicate(true)
	m.m67_slot.progress=m.snapshot()
	m.m67_slot.progress.erase("experiment")
	verify(not m.apply_progress(),"reject untagged history in M8")
func run()->void:
	var c:Dictionary=Input67.read(self,"m8_draft_probe")
	if c.is_empty():quit(2);return
	var p:Dictionary=Input67.effective
	identity={"map":c.id,"candidate_id":c.candidate_id,"effective_id":p.effective_id,"mode":p.get("m8",{}).get("mode")}
	if verify(c.id=="G227" and p.get("m8",{}).get("mode")=="full","primary signed G227 full packet",identity):
		var main=model_for(c,p)
		if verify(main!=null,"G227 real model loads"):
			schedule_case(main,c.id)
			purchase_case(c,p);fallback_case(c,p);forecast_case(c,p);separation(c,p)
		var path:String=report_path.get_base_dir()+"/schedule-suite.json"
		var dig:String=""
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--suite-sha="):dig=a.trim_prefix("--suite-sha=")
		if verify(dig.length()==64 and FileAccess.get_sha256(path)==dig,"signed schedule suite"):
			var suite:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
			if verify(suite is Array and suite.size()==12,"all fixture cases present"):
				for row:Dictionary in suite:
					var rc:Dictionary=Catalog.integers(row.candidate)
					var rp:Dictionary=Catalog.integers(row.effective)
					var m=model_for(rc,rp)
					if verify(m!=null,rc.id+" signed real model loads"):schedule_case(m,rc.id)
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if f==null:quit(3);return
	f.store_string(JSON.stringify({"complete":true,"schema":"m8.draft-controlled/1","kind":"controlled real model, staged prep and budget; not natural wins","primary":identity,"checks":checks,"failures":failures,"witness":witness},"\t"))
	f.close();quit(0 if failures.is_empty() else 1)
