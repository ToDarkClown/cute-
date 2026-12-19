extends SceneTree
const Model=preload("res://scripts/garden_guard/s5_model.gd")
const Rule=preload("res://scripts/garden_guard/s7_counterraid.gd")
var n:=0
var failures:Array=[]
var result_rows:Array=[]
func _initialize()->void: run.call_deferred()
func ck(v:bool,msg:String)->void:
	n+=1
	if not v:failures.append(msg)
func exercise(m:RefCounted,id:String,side:String)->void:
	ck(m.start_mission(false,id),"official mission entry "+id)
	var b:Dictionary=m.state.battle
	if not b.has("counterraid_choice"):
		ck(false,id+" official scope missing");return
	var wi:=Rule.wave_index(b)
	var theory:Array=b.balance_level.waves[wi].spawns
	# Intentional fixture starts at the dispatch wave. No simulating an entire
	# player's clear, carry-over HP, wallet, permanent coins or unit stats.
	b.wave=wi
	b.grown_waves=range(wi)
	var gate:=false
	for i in m.map_data().pads.size():
		if m.place("bigmouth",i):gate=true;break
	ck(gate,id+" ordinary defending unit with base food")
	var old_regular:=theory.filter(func(s):return not s.has("counterraid_group"))
	var expect:=theory.filter(func(s):return s.get("counterraid_group","")!=side)
	var marker:=Rule.target(b,side)
	var alternate:=Rule.target(b,Rule.other(side))
	ck(not m.start_wave(),id+" wait for order")
	ck(Rule.choose(m,side) and m.wave_queue()==theory,id+" order alone leaves queue untouched")
	ck(Rule.arrive(m) and not Rule.arrive(m),id+" arrival commits once")
	b=m.state.battle
	var effective:Array=m.wave_queue()
	ck(effective==expect and effective.size()==theory.size()-2,id+" only two explicit rows removed")
	ck(effective.filter(func(s):return not s.has("counterraid_group"))==old_regular,id+" regular spawn records identical")
	ck(effective.filter(func(s):return s.get("counterraid_group","")==alternate.id).size()==2,id+" surviving tagged rows")
	ck(m.start_wave(),id+" normal start after dispatch")
	var actual:Array=[]
	for _i in 3000:
		if b.phase!="battle" or b.spawn_cursor>=effective.size():break
		var cursor:int=b.spawn_cursor
		m.tick()
		for index in range(cursor,b.spawn_cursor):
			var row=m.combat.queue_cache[index]
			actual.append(row.duplicate(true))
	ck(actual==expect,id+" actual model ticks spawned every expected row")
	result_rows.append({"id":id,"revision":b.balance_level.content_revision,"side":side,"wave":wi+1,"removed":marker.enemy,"withheld_lane":marker.lane,"retained":alternate.enemy,"actual_size":actual.size(),"regular":old_regular.size()})

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args or DisplayServer.get_name()!="headless":quit(2);return
	var m=Model.new()
	for id in m.campaign.ordered_ids:
		m.state.profile.cleared.append(id)
		m.unlock_clear(id)
	m.install_campaign_recruits(m.state.profile)
	var old_count:=0
	for id in m.campaign.ordered_ids:
		var snap:Dictionary=m.campaign.base_level(id)
		if not snap.has("counterraid"):continue
		ck(m.Campaign.validate(snap).is_empty(),"catalog validation "+id)
		old_count+=1
		for side in Rule.SIDES:exercise(m,id,side)
	var file:=FileAccess.open(args[0],FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":n,"failures":failures,"stage_count":old_count,"cases":result_rows},"  "));file.close()
	quit(0 if failures.is_empty() else 1)
