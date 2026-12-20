extends "res://tests/s7_campaign_curve_audit.gd"
## Outside formal V2 scores. Same legal default C0 lineup/seed/budget; compare ordinary vs protecting the displayed ambush.
var responding:=false
var audit_log:Array=[]
var cur
var fired:Dictionary={}
func build_model(id:String,profile:String):
	cur=super.build_model(id,profile)
	return cur
func setup_guards(m:RefCounted,roster:Array,policy:String,history:Array,support:bool)->void:
	super.setup_guards(m,roster,policy,history,support)
	if not responding:return
	var b:Dictionary=m.state.battle
	if b.wave==0 or b.goal.kind!="escort":return
	var visible:=false
	for entry in m.wave_queue():
		if entry.has("ambush_progress"):visible=true
	if not visible:return
	var preferred:Array=([3,4] if b.wave==1 else [4,6]) if str(b.level)=="G242" else [7,11]
	var used:Dictionary={}
	for dest in preferred:
		if m.GrainPads.blocked(b,dest):continue
		var there:Dictionary={}
		for g in b.guardians:
			if g.pad==dest and g.hp>0:there=g;break
		if not there.is_empty() and str(there.actor) in ["mushroom","longneck","deepseek","claude","bigmouth"]:
			used[there.id]=true;continue
		for actor in ["mushroom","longneck","bigmouth","deepseek","claude"]:
			var moved:=false
			for g in b.guardians:
				if g.hp<=0 or g.actor!=actor or used.has(g.id) or g.pad in preferred:continue
				var old:int=g.pad;var before:int=b.food
				if m.swap_guardian(g.id,dest):
					log_action(b,history,"move",{"from":old,"to":dest,"actor":actor},before)
					audit_log.append(["prep_move",b.wave+1,actor,old,dest,before,b.food]);used[g.id]=true;moved=true;break
			if moved:break
func cast_curve(m,acts:Array,lengths:Array)->void:
	var b:Dictionary=m.state.battle
	if not responding:return super.cast_curve(m,acts,lengths)
	var visible:=false
	var warn_ids:Array=[]
	for s in m.level().waves[b.wave].spawns:
		if s.has("ambush_progress"):
			visible=true
			if b.tick>=s.at_tick-60 and b.tick<=s.at_tick+160:warn_ids.append(s.enemy)
	if not visible:return super.cast_curve(m,acts,lengths)
	for e in b.enemies:
		if e.hp<=0 or not e.get("cart_hunter",false) or not e.actor in warn_ids or not m.targetable(e) or fired.has(e.id):continue
		var before:int=b.food;var hb:int=e.hp;var xy:Vector2=m.enemy_position(e)
		if m.use_tool("whistle_focus",xy,e.id):
			log_action(b,acts,"tool",{"tool":"whistle_focus","target":e.id},before)
			fired[e.id]=true
			audit_log.append(["warned_aim",b.wave+1,b.tick,e.actor,xy.x,xy.y,hb,e.hp,before,b.food]);return
	if not warn_ids.is_empty():return
	super.cast_curve(m,acts,lengths)
func audit(id:String,profile:String,variant:int)->Dictionary:
	responding=variant==1;audit_log=[];fired={}
	var r:=super.audit(id,profile,0)
	r.style=variant
	r["ambush_counter"]={"responded":responding,"public_actions":audit_log.duplicate(true),"cart_hits":cur.state.battle.report.contacts.duplicate(true)}
	cur=null
	return r
