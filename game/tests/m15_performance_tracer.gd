extends "res://scripts/garden_guard/m14/generated/core/m10_combat.gd"
## Optional, separately identified diagnostic. Every entry delegates to the
## unchanged real method once. Nested times overlap; never score this tracer.
var totals:Dictionary={}
var rows:Array=[]
var on:=false
func meter(key:String,a:int)->void:
	var v:Array=totals.get_or_add(key,[0,0])
	v[0]+=1;v[1]+=Time.get_ticks_usec()-a

func tick()->void:
	totals={};on=true
	var a:=Time.get_ticks_usec();super.tick();meter("whole_combat",a);on=false
	rows.append([m.state.battle.tick,m.state.battle.enemies.size(),totals])

func move_enemies()->void:
	if not on:super.move_enemies();return
	var a:=Time.get_ticks_usec();super.move_enemies();meter("move_enemies",a)

func block_enemies()->void:
	if not on:super.block_enemies();return
	var a:=Time.get_ticks_usec();super.block_enemies();meter("block_enemies",a)

func valid_enemies(g:Dictionary)->Array:
	if not on:return super.valid_enemies(g)
	var a:=Time.get_ticks_usec();var result:Array=super.valid_enemies(g);meter("valid_enemies",a);return result

func guardians(attacks:Array,heals:Array)->void:
	if not on:super.guardians(attacks,heals);return
	var a:=Time.get_ticks_usec();super.guardians(attacks,heals);meter("guardians",a)

func rebuild_values()->void:
	if not on:super.rebuild_values();return
	var a:=Time.get_ticks_usec();super.rebuild_values();meter("rebuild_values",a)

func settle_heals(heals:Array)->void:
	if not on:super.settle_heals(heals);return
	var a:=Time.get_ticks_usec();super.settle_heals(heals);meter("settle_heals",a)

func apply_attack(a_:Dictionary,chains:Dictionary)->int:
	if not on:return super.apply_attack(a_,chains)
	var a:=Time.get_ticks_usec();var result:int=super.apply_attack(a_,chains);meter("apply_attack",a);return result

func fog_fields()->void:
	if not on:super.fog_fields();return
	var a:=Time.get_ticks_usec();super.fog_fields();meter("fog_fields",a)

func objectives()->void:
	if not on:super.objectives();return
	var a:=Time.get_ticks_usec();super.objectives();meter("objectives",a)

func support_casts(heals:Array)->void:
	if not on:super.support_casts(heals);return
	var a:=Time.get_ticks_usec();super.support_casts(heals);meter("support_casts",a)

func speed(e:Dictionary)->float:
	if not on:return super.speed(e)
	var a:=Time.get_ticks_usec();var result:float=super.speed(e);meter("speed",a);return result

func pad(g:Dictionary)->Vector2:
	if not on:return super.pad(g)
	var a:=Time.get_ticks_usec();var result:Vector2=super.pad(g);meter("pad",a);return result

func pos(e:Dictionary)->Vector2:
	if not on:return super.pos(e)
	var a:=Time.get_ticks_usec();var result:Vector2=super.pos(e);meter("pos",a);return result

func eta(e:Dictionary)->float:
	if not on:return super.eta(e)
	var a:=Time.get_ticks_usec();var result:float=super.eta(e);meter("eta",a);return result
