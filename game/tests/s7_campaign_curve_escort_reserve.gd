extends "res://tests/s7_campaign_curve_escort_guard.gd"
## Same budget and gear as baseline. Only use the public enemy/wave preview to reserve the single cast for the heavier second ambush.
func cast_curve(m,acts:Array,lengths:Array)->void:
	var b:Dictionary=m.state.battle
	if not responding or b.level!="G269" or b.wave!=2:return super.cast_curve(m,acts,lengths)
	if b.tick>264:return super.cast_curve(m,acts,lengths)
	for e in b.enemies:
		if e.hp<=0 or not e.get("cart_hunter",false) or e.actor!="shell_slime" or not m.targetable(e) or fired.has(e.id):continue
		var before:int=b.food;var hp:int=e.hp;var at:Vector2=m.enemy_position(e)
		if m.use_tool("whistle_focus",at,e.id):
			log_action(b,acts,"tool",{"tool":"whistle_focus","target":e.id},before)
			fired[e.id]=true;audit_log.append(["warned_heavy_aim",b.wave+1,b.tick,e.actor,at.x,at.y,hp,e.hp,before,b.food]);return
		if b.tick<155:audit_log.append(["legitimate_cast_refused",b.wave+1,b.tick,e.actor,b.food,b.commands_left,m.last_error])
