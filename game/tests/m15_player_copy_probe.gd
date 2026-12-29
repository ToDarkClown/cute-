extends SceneTree
## In-memory formal provider and display methods, not a UI click/settlement or player save.
const Factory=preload("res://scripts/garden_guard/m14/factory.gd")
const Rules=preload("res://scripts/garden_guard/s5_onboarding.gd")
const Guide=preload("res://scripts/garden_guard/m14/generated/core/m9_guide.gd")
const ThemeData=preload("res://scripts/garden_guard/m14/generated/core/m12_theme.gd")
const Words=preload("res://scripts/garden_guard/campaign_player_words.gd")
const Skill=preload("res://scripts/garden_guard/m14/generated/core/m11_skill_rules.gd")
class Host extends Node:
	var model
var checks:Array=[]
var failed:Array=[]
func check(ok:bool,case_id:String,value:Variant=null)->void:
	var line:Dictionary={"id":case_id,"ok":ok,"observed":value}
	checks.append(line)
	if not ok:failed.append(line)

func _initialize()->void:
	if DisplayServer.get_name()!="headless" or "--test-user" not in OS.get_cmdline_user_args():
		quit(2);return
	Engine.set_meta("garden_guard_m14_campaign",true)
	call_deferred("run")

func run()->void:
	var m=Factory.build("G001")
	check(m!=null,"real G001 initialized",Factory.last_error)
	if m!=null:
		var guide=Guide.new()
		var host=Host.new()
		host.model=m
		guide.app=host
		var h:Dictionary=Rules.first_prep(m,"")
		check(h.get("id")=="M01" and h.get("target")=="bigmouth","first recruit target still uses original stable action ID",h)
		var visible:String=guide.guide_words(str(h.get("copy","")))
		check(visible=="先选菜叶柯基，它会自动攻击。","G001 uninterrupted first hint text",visible)
		check(m.definition("bigmouth").name=="菜叶柯基","normal recruit model name",m.definition("bigmouth").name)
		var reach:String=m.reach_hint()
		check(reach.contains("柯基") and not reach.contains("大嘴"),"treasure contact hint",reach)
		for id in ["bigmouth","healer","fog","bell","mushroom","longneck","deepseek","claude"]:
			check(m.can_hunt(id),"live treasure eligibility "+str(id))
		for id in ["claude_fold","claude_trap","bigmouth_bump","mushroom_burst"]:
			var route:Dictionary=m.route_info(id)
			var v:=str(route.get("base",""))+" "+str(route.get("up",""))
			check(not v.strip_edges().is_empty() and not v.contains("大嘴") and not v.contains("纸盾") and not v.contains("纸带"),"picked-route display "+str(id),v)
		guide.free()
		host.free()
	var outpost:=ThemeData.objective("G041")
	check(outpost.contains("1000金币") and not outpost.contains("模拟"),"real G041 goal copy",outpost)
	var s:Dictionary={"hp":6,"max_hp":10,"rest_hp":2,"reward":1000,"alive":true,"claimed":false,"pending":0}
	var banner:=Words.outpost_banner(s)
	check(banner.size()==4 and banner[2].contains("1000金币") and not banner[2].contains("已获"),"not promising reward before win",banner)
	var cases:Array=[
		["direct",1000,0,"谢礼到账1000金币"],
		["partial",3,997,"到账3金币，另有997金币待领"],
		["full wallet",0,1000,"1000金币待领"]]
	for r:Array in cases:
		var receipt:Dictionary={"parts":{"outpost":{"quoted":1000,"applied":r[1],"pending":r[2]}}}
		var note:=Words.outpost_result(true,receipt,s)
		check(note.contains(r[3]),r[0],note)
	s.claimed=true
	var replay:=Words.outpost_result(true,{"parts":{}},s)
	check(replay.contains("不重复发放"),"replay not credited",replay)
	var loss:=Words.outpost_result(false,{"parts":{"outpost":{"applied":1000,"pending":0}}},s)
	check(loss.contains("没有前哨谢礼"),"loss cannot claim older award",loss)
	s.pending=87
	var owed:=Words.outpost_banner(s)
	check(owed[0].contains("待领87"),"pending before historical claimed",owed)
	s.claimed=false;s.pending=0;s.alive=false;s.hp=0
	var defeated:=Words.outpost_banner(s)
	check(defeated[2].contains("仍可过关"),"outpost fell not a main failure",defeated)
	var costs:Array=[]
	var combat:Dictionary={"tree":["commands"],"tool_events":[],"phase":"battle","food":10}
	costs.append(Skill.cost(combat))
	for i in 5:
		combat.tool_events.append({"id":i})
		costs.append(Skill.cost(combat))
	check(costs==[1,2,2,2,2,2] and Skill.ready(combat) and Skill.price_note(combat).contains("不限次数"),"active skills semantic contract",costs)
	print("M15_PLAYER_COPY ",JSON.stringify({"scope":"actual formal G001 model, live guide method before layout; controlled receipt text, not real transactions; no window or user save","checks":checks,"failed":failed}))
	quit(0 if failed.is_empty() else 1)
