extends RefCounted
## Observer of the live model/viewport. Does not set HP, switch gates, inject bosses or move the cart.
const Raid=preload("res://scripts/garden_guard/s7_counterraid.gd")

static func picture(t,key:String,receipts:Dictionary,data:Dictionary)->void:
	if receipts.has(key):return
	t.app.main_view.refresh();t.app.main_view.sync_actors();await t.frames(3)
	await t.shot("field-special-"+key)
	var b:Dictionary=t.app.model.state.battle
	receipts[key]={"wave":b.wave+1,"tick":b.tick,"phase":b.phase,"state":data.duplicate(true)}

static func dispatch(t,receipts:Dictionary)->bool:
	var v=t.app.main_view;var m=t.app.model
	v.rebuild();await t.frames(4)
	if not is_instance_valid(v.raid_overlay):return false
	var raid=v.raid_overlay
	await picture(t,"raid-1-selectable",receipts,{"legal":Raid.awaiting(m.state.battle),"targets":raid.centers.duplicate()})
	if not raid.north.is_visible_in_tree() or raid.north.disabled:return false
	await t.click_control(raid.north)
	var b:Dictionary=m.state.battle
	var accepted:bool=str(b.get("counterraid_order",""))=="north"
	t.verify(accepted,"real north nest button submits dispatch")
	if not accepted:return false
	await picture(t,"raid-2-selected",receipts,{"order":b.counterraid_order})
	for i in 300:
		if not m.state.battle.has("counterraid_order"):break
		await t.frames(1)
	b=m.state.battle
	var demolished:bool=str(b.get("counterraid_choice",""))=="north" and not b.has("counterraid_order")
	t.verify(demolished,"arrival marks one nest demolished")
	if demolished:
		await t.create_timer(.9).timeout
		await picture(t,"raid-3-demolished",receipts,{"choice":b.counterraid_choice,"removed":Raid.impact(b,"north").count})
	return demolished

static func prep(t,receipts:Dictionary)->void:
	var m=t.app.model;var v=t.app.main_view
	if m.m3_sample!="P11" or receipts.has("escort-planned-ambush"):return
	var marks:Array=v.escort_road_marks()
	if not marks.any(func(x):return x.tone=="ambush"):return
	await picture(t,"escort-planned-ambush",receipts,{"stations":marks,"next":v.m32_escort_readout()})

static func observe(t,wi:int,b:Dictionary,receipts:Dictionary)->void:
	var m=t.app.model;var v=t.app.main_view
	match m.m3_sample:
		"P06":
			var row:Dictionary=m.Sluice.schedule(b)
			if not row.has("switch_tick"):return
			var left:int=int(row.switch_tick)-int(b.tick)
			if left==4 and not receipts.has("gate-pre-switch"):
				await picture(t,"gate-pre-switch",receipts,{"outlet":m.Sluice.destination(b),"will_switch":m.Sluice.upcoming(b),"next":m.Sluice.next_destination(b),"remaining_ticks":left})
			if left==-4 and not receipts.has("gate-post-switch"):
				await picture(t,"gate-post-switch",receipts,{"outlet":m.Sluice.destination(b),"will_switch":m.Sluice.upcoming(b),"remaining_ticks":left})
		"P11":
			var idx:=int(b.goal.get("cart",{}).get("stop_index",0))
			if idx>0 and not receipts.has("escort-next-stop"):
				await picture(t,"escort-next-stop",receipts,{"next":v.m32_escort_readout(),"previous_unloaded":idx})
			if not receipts.has("escort-live-ambush") and int(b.tick)%6==0:
				var row:Array=v.live_escort_ambush_marks()
				if not row.is_empty():await picture(t,"escort-live-ambush",receipts,{"warnings":row})
		"P12":
			if receipts.has("boss-on-field"):return
			# Same authoritative order / lane / 100-tick window used by the live countdown.
			var count:Dictionary=v.boss_entry_countdown(b,v.boss_arrivals)
			if not count.is_empty():
				var seconds:=int(count.seconds)
				if seconds in [5,2] and not receipts.has("boss-approach-"+str(seconds)):
					await picture(t,"boss-approach-"+str(seconds),receipts,count)
			elif receipts.has("boss-approach-2") and b.enemies.any(func(e):return e.has("boss")):
				await picture(t,"boss-on-field",receipts,{"countdown_ended":count.is_empty(),"boss_present":true})

static func result(t,receipts:Dictionary)->void:
	var s:String=t.app.model.m3_sample
	var required:Array=[]
	match s:
		"P04":required=["raid-1-selectable","raid-2-selected","raid-3-demolished"]
		"P06":required=["gate-pre-switch","gate-post-switch"]
		"P11":required=["escort-planned-ambush","escort-next-stop","escort-live-ambush"]
		"P12":required=["boss-approach-5","boss-approach-2","boss-on-field"]
	for key in required:t.verify(receipts.has(key),"native special state: "+key)
	if s=="P06" and receipts.has("gate-pre-switch") and receipts.has("gate-post-switch"):
		t.verify(receipts["gate-pre-switch"].state.outlet!=receipts["gate-post-switch"].state.outlet,"gate actually changed open outlet")
	t.observations.append({"special_visuals":receipts,"mode":"normal economy; real ticks accelerated between native posture captures; P04 uses real button/arrival"})
