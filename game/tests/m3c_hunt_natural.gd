extends RefCounted
## P01 normal grain/talent policy, full authored waves. No view callbacks / bonus
## food / forced phase / fake damage. Independent model, same ledger for replay.
const Session=preload("res://tests/m32_session.gd")
const Policy=preload("res://tests/m32_test_policy.gd")
const TROOPS=["mushroom","longneck","bigmouth","longneck","mushroom","healer","longneck","bigmouth","mushroom","longneck","healer","mushroom","longneck","bigmouth","mushroom","longneck"]
static func fresh(t,book:Dictionary):
	var m=Session.new()
	if not m.enable_trial_session() or not m.configure_m32("P01","N",false,book,"B2"):return null
	var id:String=m.m3_level_id()
	for previous in m.campaign.predecessors(id):
		m.state.profile.cleared.append(previous);m.unlock_clear(previous)
	t.Growth.install(m,"C",m.state.profile.cleared.size())
	m.state.settings.tutorial=false
	return m if m.start_mission(false,id) else null

static func full(t,m,defend:bool)->Dictionary:
	var b:Dictionary=m.state.battle
	var waves:Array=[]
	for wi in m.level().waves.size():
		if b.phase!="prep":break
		var actions:Array=[]
		Policy.tend(m,wi,"spread",actions)
		var living:int=b.guardians.filter(func(g):return g.hp>0).size()
		for n in range(living,(3+2*wi if defend else 1)):
			var name:String=TROOPS[n%TROOPS.size()] if defend else "longneck"
			for k:String in [name,"longneck","mushroom","bigmouth","healer"]:
				if not m.can_recruit(k) or k not in m.state.profile.unlocked or m.definition(k).cost>b.food:continue
				var pad:int=Policy.score_pad(m,k,"spread",wi)
				if not defend:
					var best:=INF
					for i in m.m1_layout().pad_to_cell.size():
						if not m.placement_error(k,i).is_empty():continue
						var d:float=m.pad_position(i).distance_squared_to(m.points.box)
						if d<best:best=d;pad=i
				if pad>=0 and m.place(k,pad):break
		if defend and wi>0:
			for g in b.guardians:
				if g.hp>0 and m.eligible(g) and m.train(m.quote(g.id)):break
		var before:Dictionary=m.left.duplicate()
		if not m.start_wave():break
		var ticks:=0
		while b.phase=="battle" and ticks<8000:
			if (defend or wi>0) and m.order=="" and ticks%40==0:
				for key in ["box","hay","vault"]:
					if m.left[key]>0 and m.command_box(b.id,b.wave,key):break
			m.tick();ticks+=1
		waves.append({"wave":wi+1,"before":before,"after":m.left.duplicate(),"phase":b.phase,"ticks":ticks})
		Policy.cards(t,m,"spread")
		b=m.state.battle
		if b.phase=="goal":Policy.tend(m,wi,"spread",actions);m.complete_goal()
	var receipts:Dictionary={}
	var resumed:Dictionary={};var after:Dictionary={}
	for e in m.history:
		if e.size()<6 or str(e[2]) not in ["defend","resume","hit","splash"]:continue
		var type:String=str(e[2]);receipts[type]=int(receipts.get(type,0))+1
		var id:String="%s/%s/%s"%[e[0],e[3],(e[5] if type in ["defend","resume"] else e[4])]
		if type=="defend":resumed[id]=false
		elif type=="resume" and resumed.has(id):resumed[id]=true
		elif type=="hit" and resumed.get(id,false):after[id]=true
	return {"phase":b.phase,"hp":b.hp,"paid":m.paid,"pending":m.pending(),"ledger":m.claimed.duplicate(),"left":m.left.duplicate(),"waves":waves,
		"receipts":receipts,"same_guard_wave_target_resumed_then_hit":after.keys()}

static func run(t):
	var book:Dictionary={}
	var m=fresh(t,book)
	if m==null:t.verify(false,"P01 natural economic model starts");return
	var first:Dictionary=full(t,m,true)
	t.verify(first.phase=="victory" and first.paid>0 and not first.ledger.is_empty(),"normal grain and authored waves actually win and settle simulated coins")
	m.settle_trial();m.settle_trial()
	t.verify(m.paid==first.paid and m.claimed==first.ledger,"same natural victory settlement is idempotent")
	var m2=fresh(t,book)
	if m2==null:t.verify(false,"same ledger new P01 starts");return
	for uid in first.ledger:
		var kind:String=str(uid).get_slice("/",1)
		t.verify(m2.left[kind]==m2.treasure_life(kind) and m2.m1_cell_state(m2.m1_layout().boxes[kind])=="treasure" and m2.claimed.has(uid),
			"real returning player has old receipt and new physical obstruction: "+uid)
	var second:Dictionary=full(t,m2,true)
	t.verify(second.phase=="victory" and second.paid==0 and second.left==first.left and second.ledger==first.ledger,"same natural strategy breaks the same objects again with zero repeat credit")
	t.verify(not first.same_guard_wave_target_resumed_then_hit.is_empty(),"real enemy drew defender; same guardian resumed and hit same cache in same wave")
	var failed=fresh(t,{})
	var loss:Dictionary=full(t,failed,false)
	t.verify(loss.phase=="defeat" and loss.paid==0 and loss.ledger.is_empty(),"natural under-defended attempt really loses; no payment")
	var repaired:Dictionary={}
	if loss.phase=="defeat":
		var before:Dictionary=loss.waves.back().before
		var boundary:Dictionary=failed.state.battle.wave_checkpoint.payload
		var changed:bool=before!=loss.waves.back().after
		var accepted:bool=failed.retry_wave()
		var rebound:Dictionary=failed.state.battle
		loss["retry"]={"accepted":accepted,"expected_phase":boundary.phase,"phase":rebound.phase,"expected_wave":boundary.wave,"wave":rebound.wave,"changed_in_failing_wave":changed,"order":failed.order,"before":before,"after":loss.waves.back().after,"restored":failed.left.duplicate(),"error":failed.last_error}
		t.verify(changed,"failed wave actually dealt treasure damage before rollback")
		t.verify(accepted and rebound.phase==boundary.phase and rebound.wave==boundary.wave and failed.left==before and failed.order=="","native retry restored exact pre-choice boundary, actual prior treasure durability and cleared focus")
		for kind in before:
			var state:String=failed.m1_cell_state(failed.m1_layout().boxes[kind])
			t.verify((state=="treasure")==bool(before[kind]>0),"legitimate footprint equals restored remaining life "+kind)
			repaired[kind]=state
	t.opening["m3c_hunt_natural"]={"method":"P01/N/B2 real combat + unchanged normal economy; no grants, HP edits or forced outcomes","win":first,"replay":second,"loss":loss,"retry_occupancy":repaired}

