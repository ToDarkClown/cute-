extends "res://tests/s7_campaign_curve_audit.gd"
const WaveOverlay=preload("res://tests/t10_wave_overlay.gd")
class Observed extends "res://tests/rework_trial_session.gd":
	var traffic:Dictionary={}
	var targeted:Dictionary={}
	var gap:Dictionary={}
	var gap_now:=0
	func tick()->void:
		var wave:int=state.battle.wave+1
		var key:=str(wave)
		events.clear()
		super.tick()
		if not traffic.has(key):traffic[key]={}
		var counts:Dictionary=traffic[key]
		if state.battle.enemies.is_empty():
			gap_now+=1
			gap[key]=maxi(gap.get(key,0),gap_now)
		else:gap_now=0
		for ev in events:
			if ev.kind!="enemy_skill_cue" or ev.get("actor","") not in ["shell_thrower","chestnut_slinger"]:continue
			var k:String=ev.actor+"/"+ev.phase
			counts[k]=int(counts.get(k,0))+1
			if ev.phase=="cast":
				for target in ev.get("target_ids",[]):
					var pos:="%s/%s/%s"%[wave,ev.actor,target]
					targeted[pos]=int(targeted.get(pos,0))+1

var sample_arm:="base"
var last
var checked_layouts:=[]
var results:=[]
func build_model(id:String,profile:String):
	var m=Observed.new()
	if not m.enable_trial_session() or not m.configure_t10(false,sample_arm!="t9",false,sample_arm if sample_arm in ["replace","add"] else "base",13402):return null
	var pred:Array=m.campaign.predecessors(id)
	var k:=id+profile
	if not prepared.has(k):
		m.state.profile=history_profile(m,id)
		growth_receipt=Profiles.install(m,profile,pred.size(),["talents","partners"] if pred.size()<2 else [])
		prepared[k]={"profile":m.state.profile.duplicate(true),"receipt":growth_receipt}
	else:
		m.state.profile=prepared[k].profile.duplicate(true)
		growth_receipt=prepared[k].receipt
	source_sha=FileAccess.get_sha256(m.campaign.entries[id].path)
	if not m.start_mission(false,id):return null
	last=m
	return m

func upgrade(m:RefCounted)->String:
	if not m.current_route_options().is_empty():return m.current_route_options()[0]
	return super.upgrade(m)

func totals(l:Dictionary)->Dictionary:
	var shell:=0;var ember:=0;var all:=0;var boss:=0
	var amounts:Array=[]
	var mult:=0;var sw:=0;var ew:=0;var dry:=0
	for w in l.waves:
		var s:int=w.spawns.filter(func(e):return e.enemy=="shell_thrower").size()
		var c:int=w.spawns.filter(func(e):return e.enemy=="chestnut_slinger").size()
		var z:int=w.spawns.filter(func(e):return e.get("boss",false)).size()
		amounts.append([s,c,w.spawns.size(),z]);shell+=s;ember+=c;all+=w.spawns.size();boss+=z
		mult+=int(s+c>=2);sw+=int(s>0);ew+=int(c>0);dry+=int(s+c==0)
	return {"shell":shell,"ember":ember,"all":all,"boss":boss,"dry_waves":dry,"shell_waves":sw,"ember_waves":ew,"multi_ranged_waves":mult,"waves":amounts}

func geometry()->void:
	var c:=WaveOverlay.new()
	for id in WaveOverlay.IDS:
		var original:Dictionary=c.level(id)
		var before:=JSON.stringify(original)
		var reference:=totals(original)
		var row={"level":id,"original":reference}
		for extend in [false,true]:
			for mode in ["base","replace","add"]:
				var v:=WaveOverlay.build(original,extend,mode)
				var stat:=totals(v);var issue:String=c.validate(v)
				var key:String=str(extend)+"/"+str(mode)
				row[key]=stat
				check(issue=="",id+" "+key+" formal catalog validation "+issue)
				check(before==JSON.stringify(original) and JSON.stringify(v)==JSON.stringify(WaveOverlay.build(original,extend,mode)),id+" immutable source/repeatable "+key)
				check(stat.all==reference.all if mode!="add" else stat.all>reference.all,id+" equal-count/add control "+key)
				if mode=="base":check(stat.shell==reference.shell and stat.ember==reference.ember,id+" both ranged counts unchanged in tempo control")
				check(stat.boss==reference.boss and stat.dry_waves>=1,id+" no duplicate boss, real quiet stage")
				if mode!="base":check(stat.shell>reference.shell and (stat.ember>reference.ember if id!="G017" else stat.ember==0),id+" both enemies gain at legal gates "+key)
		checked_layouts.append(row)

func run()->void:
	var args=OS.get_cmdline_user_args()
	if not ("--test-user" in args and "--preview" in args and "--rework" in args):quit(2);return
	geometry()
	var ids:PackedStringArray="G017,G134,G201".split(",")
	var profiles:PackedStringArray="C".split(",")
	var variants:PackedStringArray="0".split(",")
	var arms:PackedStringArray="t9,base,replace,add".split(",")
	for a in args:
		if a.begins_with("--ids="):ids=a.trim_prefix("--ids=").split(",")
		if a.begins_with("--profiles="):profiles=a.trim_prefix("--profiles=").split(",")
		if a.begins_with("--variants="):variants=a.trim_prefix("--variants=").split(",")
		if a.begins_with("--arms="):arms=a.trim_prefix("--arms=").split(",")
	for id in ids:
		for prof in profiles:
			for variant in variants:
				for arm in arms:
					sample_arm=arm
					last=null
					var row:=audit(id,prof,int(variant))
					check(row.get("error","")=="" and row.get("phase","") in ["victory","defeat"],str([id,prof,arm,row.get("error","")]))
					row.arm=arm
					if last:
						row.ranged_events=last.traffic
						row.repeated_targets=last.targeted
						row.max_empty_board_ticks=last.gap
						row.choices=last.selected_cards.duplicate(true)
					results.append(row)
					print("sample ", id," ",prof," ",arm," ",row.get("phase","")," ",row.get("combat_ticks",0))
		prepared.clear()
		write_result(args[0],false)
	write_result(args[0],true)
	quit(0 if failures.is_empty() else 1)

func write_result(path:String,done:bool)->void:
	var f:=FileAccess.open(path,FileAccess.WRITE)
	f.store_string(JSON.stringify({"done":done,"assertions":assertions,"failures":failures,"profiles":"same seed, no paid training: keep comparable before testing economy","layouts":checked_layouts,"battles":results},"\t"))
	f.close()
