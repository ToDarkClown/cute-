extends "res://tests/s5_balance_skills_test.gd"
const BattleFX=preload("res://scripts/garden_guard/s5_battle_fx.gd")
const Origins=preload("res://scripts/garden_guard/s7_cast_origins.gd")

func expect_case(mode: String) -> void:
	var m=fresh("G022")
	var b: Dictionary=m.state.battle
	b.wave=1
	# Reuse two adjacent real pads and the real beetle cast resolver; no artificial range.
	var g1=guard(m,"healer",0)
	var g2=guard(m,"bigmouth",adjacent_pad(m,0))
	sandbox(m)
	var common:=-1;var near:=-1.
	var radius: float=m.definition("brass_beetle",false).cast.range
	for lane in m.map_data().paths.size():
		for dist in range(0,int(m.path_length(lane)),2):
			var pos: Vector2=m.enemy_position({"lane":lane,"distance":dist})
			if pos.distance_to(m.pad_position(g1.pad))<=radius and pos.distance_to(m.pad_position(g2.pad))<=radius:
				common=lane;near=dist;break
		if common>=0:break
	check(common>=0,"nearby pair for "+mode)
	if common<0:return
	var beetle=unit(m,"brass_beetle",near,common);b.tick=beetle.cast_ready
	var cast: Dictionary=m.definition("brass_beetle",false).cast
	var base:=[m.effective_interval(g1),m.effective_interval(g2)]
	m.events=[];m.combat.support_casts([])
	check(m.events.size()==1,"exactly one warning "+mode)
	if m.events.is_empty():return
	var evt: Dictionary=m.events.back()
	check(evt.kind=="s5_support_warning" and evt.get("actor")=="brass_beetle" and evt.get("source_id")==beetle.id,"explicit source")
	check(evt.get("target_ids",[]).size()==2 and evt.get("targets",[]).size()==2,"two actual locks")
	check(beetle.cast_at-b.tick==int(cast.windup) and not g1.has("attack_slow_until"),"no early effect")
	var fx=Origins.new();var node:=Node2D.new();fx.actor_nodes[beetle.id]=node
	check(fx.ingest(evt,b) and fx.cues[beetle.id].phase=="warn","source-mark on")
	fx.reset();fx.restore(beetle,b,cast.windup)
	check(fx.cues[beetle.id].ids==beetle.cast_targets,"resume recovers actual target locks")
	if mode=="interrupt":
		beetle.quiet_until=b.tick+20;m.events=[];m.combat.support_casts([])
		evt=m.events.back()
		check(evt.kind=="s5_support_interrupt" and evt.source_id==beetle.id,"actual interrupted cast")
		check(fx.ingest(evt,b) and fx.cues[beetle.id].phase=="cancel" and fx.cues[beetle.id].ids.is_empty(),"cancel erases every projected target")
		check(not g1.has("attack_slow_until") and not g2.has("attack_slow_until"),"canceled cast changes no interval")
		fx.advance(.32,true);check(fx.cues.is_empty(),"cancel has bounded real-time lifetime")
	else:
		if mode=="partial":g2.hp=0
		if mode=="empty":g1.hp=0;g2.hp=0
		b.tick=beetle.cast_at
		g1.cooldown=20;g2.cooldown=20
		m.events=[];m.combat.support_casts([]);evt=m.events.back()
		var ids: Array=evt.get("target_ids",[])
		var count:=2 if mode=="hit" else (1 if mode=="partial" else 0)
		check(evt.kind=="s5_support_cast" and ids.size()==count and evt.targets.size()==count,"only confirmed living targets "+mode)
		check(fx.ingest(evt,b),"confirmed cast consumed")
		if mode!="empty":
			check(fx.cues[beetle.id].phase=="cast" and fx.cues[beetle.id].ids==ids,"drawing uses confirmed targets")
			check(g1.cooldown==26 and m.effective_interval(g1)==roundi(base[0]*1.3) and g1.attack_slow_until-b.tick==cast.duration,"real heal interval +30% at hit")
			if mode=="hit":check(g2.cooldown==26 and m.effective_interval(g2)==roundi(base[1]*1.3),"real attack interval +30% at hit")
			else:check(not g2.has("attack_slow_until") and not g2.id in ids,"dead target receives neither mark nor slow")
			fx.advance(.19,true);check(fx.cues.has(beetle.id),"reduced/3x uses readable real-time tail")
			fx.advance(.36,true);check(fx.cues.is_empty(),"cast tail ends without gameplay hold")
			b.tick=g1.attack_slow_until
			check(m.effective_interval(g1)==base[0] and "attack_down" not in BattleFX.statuses(g1,b.tick),"same expiry tick for badge and heal interval")
		else:check(not fx.cues.has(beetle.id) or (fx.cues[beetle.id].phase=="cancel" and fx.cues[beetle.id].ids.is_empty()),"no effect fanout on total miss")
	fx.free();node.free()

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args:quit(2);return
	for mode in ["hit","partial","empty","interrupt"]:expect_case(mode)
	check(not Origins.pilot({"level":"G023","wave":1},"brass_beetle"),"neighbor unaffected")
	check(not Origins.pilot({"level":"G022","wave":0},"brass_beetle"),"other wave unaffected")
	check(not Origins.pilot({"level":"G022","wave":1},"frost_moth"),"other species unaffected")
	var file:=FileAccess.open(args[0],FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":assertions,"failures":failures},"\t"));file.close()
	quit(0 if failures.is_empty() else 1)
