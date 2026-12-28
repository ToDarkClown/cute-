extends SceneTree
## Controlled economic boundary tests, NOT normal-food strategy or a player
## victory. Food staging isolates actual native transaction debits/refunds.
const MInput=preload("res://tests/m67_input.gd")
var report_path:=""
var failures:Array=[]
var checks:Array=[]
var record:Dictionary={}

func _initialize()->void:run.call_deferred()
func workspace_tmp()->String:
	return ProjectSettings.globalize_path("res://").replace("\\","/").trim_suffix("/").get_base_dir()+"/tmp"
func verify(ok:bool,label:String)->bool:
	checks.append({"ok":ok,"check":label})
	if not ok:failures.append(label)
	return ok
func finish()->void:
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"schema":"m9.economy-probe/1","scope":"controlled payment boundaries and native purchase/recall, not natural budget or wins","complete":true,"checks":checks,"failures":failures,"record":record},"	"))
		f.close()
	quit(0 if failures.is_empty() else 1)
func at(m,pad:int)->Dictionary:
	for g:Dictionary in m.state.battle.guardians:
		if g.pad==pad:return g
	return {}

func run()->void:
	if DisplayServer.get_name()!="headless":quit(2);return
	var c:=MInput.read(self,"m9_economy_probe")
	if c.is_empty():quit(2);return
	var m=MInput.model(c)
	if m==null:verify(false,"signed model");finish();return
	var b:Dictionary=m.state.battle
	var expected:int=5 if m.m9_active() else 4
	record={"effective_id":MInput.effective.effective_id,"id":c.id,"m9":m.m9_active(),"opening_food":b.food,"expected_cost":expected,"harvests":[],"payments":[]}
	if not verify(m.can_recruit("claude") and int(m.definition("claude").cost)==expected,"signed native cat unlocked and cost"):finish();return
	# Collect first fully natural single plot; also compare the game's own harvest
	# preview to this actual transaction before any controlled resource staging.
	for i:int in b.plots.size():
		if not m.mature(i):continue
		var f0:int=b.food
		var quote:int=m.plot_harvest_food(i)
		var s:String=m.farm(i)
		record.harvests.append({"plot":i,"wave":b.wave+1,"quote":quote,"net":b.food-f0,"result":s})
		break
	var lay:Dictionary=m.m1_layout()
	var pad:=-1
	for cell:int in lay.pad_to_cell:
		var p:int=lay.cell_to_pad[cell]
		if m.m1_cell_state(cell)=="free":pad=p;break
	if not verify(pad>=0,"free footing for controlled purchase"):finish();return
	# Exact boundary below the price; none of these assertions infer a win.
	b.food=expected-1
	verify(not m.place("claude",pad) and b.food==expected-1 and at(m,pad).is_empty(),"insufficient funds reject without debit or guard")
	verify(not m.available_routes().any(func(r):return str(r).begins_with("claude_")),"future cat direction cannot promise an unaffordable recruit")
	b.food=expected
	if m.m9_active():
		var promised:int=m.recruitable_route_pad("claude_fold")
		verify(promised>=0 and m.placement_error("claude",promised).is_empty(),"funded route projection points to legal real foothold")
		b.phase="reward"
		var during_reward:int=m.recruitable_route_pad("claude_fold")
		verify(during_reward==promised and b.phase=="reward","reward candidate uses future prep legality without editing phase")
		b.phase="prep"
		for key:String in lay.boxes:
			for cell:int in m.m1_box_feet(key):
				verify(not m.free_army_prep_error("claude",int(lay.cell_to_pad[cell])).is_empty(),"intact treasure cannot be a projected recruit landing")
	verify(m.place("claude",pad) and b.food==0,"exact price native debit")
	var g:=at(m,pad)
	if not verify(not g.is_empty() and int(g.get("paid",-1))==expected,"instance retains actual paid amount"):finish();return
	var who:int=g.id
	record.payments.append({"type":"initial_recruit","id":who,"paid":expected,"food_after":b.food})
	verify(m.recall(who) and b.food==expected and at(m,pad).is_empty(),"prebattle recall full original paid amount")
	verify(m.place("claude",pad) and b.food==0,"second real purchase")
	g=at(m,pad);who=int(g.id)
	b.started=true
	b.wave=1
	b.food=8
	m.chosen_routes["claude"]="claude_fold" # Explicit controlled legal route fixture; no fabricated random offer.
	var q:Array=m.quote(who)
	verify(not q.is_empty() and m.train(q) and b.food==4 and m.tier(who)==1,"first evolution actually debits four")
	verify(not m.train(q) and b.food==4,"reused quote cannot pay twice")
	var q2:Array=m.quote(who)
	verify(not q2.is_empty() and m.train(q2) and b.food==0 and m.tier(who)==2,"second evolution actually debits four")
	verify(not m.train(q2) and b.food==0,"reused second quote cannot pay twice")
	verify(m.recall(who) and b.food==expected-1 and at(m,pad).is_empty(),"post-start recall refunds paid recruit less one, not evolution grain")
	record.payments.append({"type":"trained_recall","refund":b.food,"paid_tiers":m.training_receipts.duplicate(true)})
	b.food=expected
	verify(m.place("claude",pad) and b.food==0,"replacement setup first purchase")
	g=at(m,pad);who=int(g.id)
	g.hp=0 # Controlled fallen-foot boundary; real replacement is the native transaction.
	b.food=expected-1
	verify(not m.place("claude",pad) and b.food==expected-1 and at(m,pad).get("id",-1)==who and int(at(m,pad).get("hp",-1))==0 and b.guardians.any(func(row):return row.id==who),"fallen replacement still needs full quote")
	b.food=expected
	if m.m9_active():
		verify(m.free_army_prep_error("claude",pad).is_empty(),"fallen foot is a real legal prospective cell")
	verify(m.place("claude",pad) and b.food==0 and not b.guardians.any(func(row):return row.id==who),"fallen instance replaced by one actual debit")
	g=at(m,pad)
	verify(not g.is_empty() and g.id!=who and int(g.paid)==expected and m.tier(g.id)==0,"new identity, no hidden free E2 or stale payment")
	record.payments.append({"type":"fallen_replace","old_id":who,"new_id":g.get("id"),"paid":g.get("paid"),"tier":m.tier(g.get("id",-1))})
	finish()
