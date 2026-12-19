extends SceneTree
const Model=preload("res://scripts/garden_guard/s5_model.gd")
const Rule=preload("res://scripts/garden_guard/s7_counterraid.gd")
const Growth=preload("res://scripts/garden_guard/s7_growth_profiles.gd")
const ORDER=[["mushroom",5],["bigmouth",8],["healer",6],["healer",9],["longneck",7],["mushroom",4],["bigmouth",9],["longneck",6],["bigmouth",3],["longneck",2]]
var failures:Array=[]
var cases:Array=[]
var checks:=0
func ck(ok:bool, why:String)->void:
	checks+=1
	if not ok:failures.append(why)
func _initialize()->void:run.call_deferred()
func run_case(side:String,growth:String,file:String,base:bool)->void:
	var m=Model.new()
	for n in range(1,270):
		var k:="G%03d"%n
		m.state.profile.cleared.append(k)
		m.unlock_clear(k)
	m.install_campaign_recruits(m.state.profile)
	if growth=="B":
		var paid:=Growth.install(m,"B",269)
		ck(paid.spent>0 and paid.future_income==0,"normal prior income only")
	ck(m.start_mission(false,"G270"),"start mission")
	var b:Dictionary=m.state.battle
	if file!="" and not base:
		var proposed:Dictionary=m.Balance.canonical(JSON.parse_string(FileAccess.get_file_as_string(file)))
		ck(m.Campaign.validate(proposed).is_empty(),"candidate passes real catalog validation: "+m.Campaign.validate(proposed))
		b.balance_level=proposed.duplicate(true);b.campaign_snapshot.level=proposed.duplicate(true)
	if base and b.balance_level.content_revision!=4:
		var archived:Dictionary=m.campaign.base_level("G270",4)
		ck(not archived.is_empty(),"has r4")
		b.balance_level=archived.duplicate(true);b.campaign_snapshot.level=archived.duplicate(true)
	var projected:Array=[];var spawned:Array=[];var hps:Array=[];var handled:=false
	var casts:Dictionary={}
	for t in 30000:
		b=m.state.battle
		if b.phase=="prep":
			for i in b.plots.size():
				if m.mature(i):m.farm(i)
				if b.plots[i]<0:m.farm(i)
			for duo in ORDER:m.place(duo[0],duo[1])
			hps.append(b.hp)
			if Rule.awaiting(b):
				var orig:Array=m.wave_queue().duplicate(true)
				ck(Rule.choose(m,side) and Rule.arrive(m),"dispatch "+side)
				b=m.state.battle
				handled=true;projected=m.wave_queue().duplicate(true)
				ck(projected==orig.filter(func(row):return row.get("counterraid_group","")!=side),"only selected tagged rows removed")
				if not base:ck("烤栗鼠" in Rule.forecast(b),"both two-species raid texts keep chestnut")
			if not m.start_wave():break
		elif b.phase=="battle":
			var before_tick:int=b.wave
			var cursor:int=b.spawn_cursor
			m.events.clear()
			m.tick()
			if before_tick==2:
				for j in range(cursor,b.spawn_cursor):spawned.append(m.combat.queue_cache[j].duplicate(true))
				for e in m.events:
					var kind=str(e.get("kind",""))
					if kind in ["ember_impact","ember_launch","throw_impact","burrow_enter","burrow_emerge"]:casts[kind]=casts.get(kind,0)+1
		elif b.phase=="reward" and not b.reward_queue.is_empty():
			m.decline_balance_reward(b.reward_queue[0].source)
		else:break
	b=m.state.battle
	ck(handled and not projected.is_empty() and projected==spawned,"real queue and event advances")
	var r:={"revision":b.balance_level.content_revision,"side":side,"growth":growth,"phase":b.phase,"hp":b.hp,"leaks":b.leaks,"wave_hp":hps,"spawns":spawned,"casts":casts}
	cases.append(r)
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args or DisplayServer.get_name()!="headless":quit(2);return
	var file: String=args[1] if args.size()>2 and not String(args[1]).begins_with("--") else ""
	for grade in ["A","B"]:
		for side in Rule.SIDES:
			run_case(side,grade,file,true)
			run_case(side,grade,file,false)
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":failures,"cases":cases},"  "));f.close()
	quit(0 if failures.is_empty() else 1)
