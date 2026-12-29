extends SceneTree
## Offline, controlled event/coach equivalence. This file is excluded from distributables.
const Old=preload("res://scripts/garden_guard/m13/generated/core/m67_evolution_evidence.gd")
const New=preload("res://scripts/garden_guard/m14/generated/core/m67_evolution_evidence.gd")
const Factory=preload("res://scripts/garden_guard/m14/factory.gd")
var bad:Array=[]
var n:int=0
var cues:int=0
func check(ok:bool,message:String)->void:
	n+=1
	if not ok:bad.append(message)
func _initialize()->void:call_deferred("run")
func run()->void:
	if not "--test-user" in OS.get_cmdline_user_args():quit(2);return
	var m=Factory.build("G001")
	if m==null:printerr(Factory.last_error);quit(3);return
	var combat=m.combat
	check(not combat.m67_recording() and combat.m67_contribution_report().is_empty(),"G001 no automatic observer")
	var old=Old.new()
	var newer=New.new()
	var routes:Array=Old.SPEC.keys()
	routes.append("custom/fire")
	routes.append("custom/unclassified")
	for wave in [1,2,3]:
		for tier in [0,1,2]:
			for pair:String in routes:
				var cut:=pair.split("/")
				var a={"route":cut[0],"kind":cut[1],"tier":tier,"id":2,"target":21,"amount":3.5,"wave":wave,"seq":cues,"tick":10,"point":Vector2(14,19)}
				var b:Dictionary=a.duplicate(true)
				var c:Dictionary=a.duplicate(true)
				var details:Dictionary={"effect":"actual_burn","required_tier":1,"unit":"enemy_hp","proof":"realized","value":2.0,"master_extra":0.25} if pair=="custom/fire" else {}
				old.annotate(m,a,details)
				New.emit_player_cue(m,b,details)
				newer.annotate(m,c,details)
				check(a==b and b==c,"event differs "+pair+"/E"+str(tier))
				cues+=1
	var before:Dictionary=old.report(m).by_wave
	var expect:Dictionary={}
	for w:String in before:
		for key:String in before[w]:
			var r:Dictionary=before[w][key]
			if int(r.required_tier)>=1 and r.proof=="realized" and r.quantity>0 and r.unit in ["enemy_hp","guard_hp","pixels","interrupts"]:
				expect.get_or_add(w,{})[key]=r
	check(expect==newer.report(m).by_wave,"paid tutorial event rows and quantities equal")
	var g=m.state.battle
	g.level="G003"
	m.state.settings.tutorial=false
	check(combat.m67_recording(),"uncleared G003 retains wave results even if toggled on mid-course")
	m.state.profile.cleared.append("G003")
	check(not combat.m67_recording(),"completed G003 replay skips aggregation")
	m.state.profile.cleared.erase("G003")
	g.level="G143"
	check(not combat.m67_recording() and combat._m67_book==null,"dense battle no analytics object")
	combat.install_combat_observer(old)
	check(combat.m67_recording() and is_same(combat._m67_log(),old) and combat.m67_contribution_report().has("witnesses"),"injected real historic observer")
	combat.install_combat_observer(null)
	check(not combat.m67_recording(),"reverse observer removable")
	# Explicitly exercise four valid and three rejected previous-wave teaching result kinds.
	var b2=New.new()
	for unit:String in ["enemy_hp","guard_hp","pixels","interrupts","road_px","shield_hp","ticks"]:
		var e={"route":"manual","kind":"manual","tier":2,"wave":3,"amount":2,"id":1,"target":2,"tick":1}
		b2.annotate(m,e,{"effect":unit,"required_tier":1,"unit":unit,"proof":"realized"})
	var rows:Dictionary=b2.report(m).by_wave["3"]
	check(rows.size()==4,"teacher accepts exactly four paid, realized kinds")
	for u:String in ["enemy_hp","guard_hp","pixels","interrupts"]:
		check(rows.has("manual/E2/"+u+"/realized/R1"),"teacher preserves "+u)
	var out={"ok":bad.is_empty(),"assertions":n,"cues_compared":cues,"failures":bad,"scope":"controlled native branch payloads and new-game G001 factory; not human play or PCK"}
	var dest:=OS.get_environment("GG_M14_EVIDENCE")
	if not dest.is_empty():
		var f:=FileAccess.open(dest.path_join("events.json"),FileAccess.WRITE)
		if f:f.store_string(JSON.stringify(out,"  "))
	print("M14_EVENT_SPLIT ",JSON.stringify(out))
	quit(0 if bad.is_empty() else 5)
