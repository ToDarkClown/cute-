extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m10_burn_state.gd
## M10 visual projection ONLY. One enemy can have one body presentation, even if many
## sources touch it. All eligible states and pulses originate from live M8/M9 fire
## instances and their committed native HP receipts. Never writes combat state.
const Field=preload("res://scripts/garden_guard/m13/generated/core/m8_fire_field.gd")
const PULSE_TICKS:=5
var world:Dictionary={}
var old_tick:=-1
var cursor:=-1
var receipts:Dictionary={} # target -> (owner, throw serial) -> latest authentic injury
var rows:Dictionary={} # target -> body flags + latest one-shot injury

func clear()->void:
	world={};old_tick=-1;cursor=-1;receipts.clear();rows.clear()

static func collect_sources(m)->Dictionary:
	var live:Dictionary={}
	for g:Dictionary in m.state.battle.guardians:
		if g.hp>0 and g.actor=="claude":
			var st:Dictionary=m.route_runtime_view(g.id)
			if st.has("m8_fire") or not st.get("m8_embers",[]).is_empty():live[g.id]=st
	return live

func consume(m)->void:
	var wave:int=int(m.state.battle.wave)+1
	for i in range(m.route_events.size()-1,-1,-1):
		var ev:Dictionary=m.route_events[i]
		if int(ev.seq)<=cursor:break
		if int(ev.wave)!=wave:continue
		if ev.kind not in ["fire_impact","fire_tick"] or not ev.has("m10_fire_serial") or float(ev.amount)<=0 or int(ev.target)<0:continue
		var by:Dictionary=receipts.get_or_add(int(ev.target),{})
		var key:=Vector2i(int(ev.id),int(ev.m10_fire_serial))
		if not by.has(key) or int(by[key].seq)<int(ev.seq):
			by[key]={"seq":int(ev.seq),"tick":int(ev.tick),"leg":str(ev.get("m8_leg","fire_direct")),"amount":int(ev.amount)}
	if not m.route_events.is_empty():cursor=int(m.route_events.back().seq)

func row_for(e:Dictionary)->Dictionary:
	return rows.get_or_add(int(e.id),{"actor":e.actor,"boss":e.has("boss"),"burn":false,"ember":false,
		"source_ids":{},"pulse_tick":-100000,"pulse_seq":-1,"pulse_leg":"","pulse_amount":0})

func steady(e:Dictionary,owner:int,kind:String)->void:
	var row:=row_for(e)
	row[kind]=true
	row.source_ids[owner]=true

func injury(e:Dictionary,_owner:int,receipt:Dictionary)->void:
	var row:=row_for(e)
	if int(receipt.seq)>int(row.pulse_seq):
		row.pulse_tick=receipt.tick
		row.pulse_seq=receipt.seq
		row.pulse_leg=receipt.leg
		row.pulse_amount=receipt.amount

func sync(m,live:Dictionary)->Dictionary:
	var b:Dictionary=m.state.battle
	if not m.has_method("m10_active") or not m.m10_active() or b.get("phase","")!="battle":
		clear();return rows
	if not is_same(b,world) or int(b.tick)<old_tick:
		clear();world=b
	if int(b.tick)==old_tick:return rows
	old_tick=int(b.tick)
	rows.clear()
	consume(m)
	if receipts.is_empty() and live.is_empty():return rows
	# Single ID index per real simulation tick, no per-guard all-enemy scan.
	var enemies:Dictionary={}
	for e:Dictionary in b.enemies:
		if e.hp>0 and m.targetable(e):enemies[e.id]=e
	# A recipient must still be alive/visible. A ground flame only marks
	# a victim actually hurt by the SAME active throw, while inside its
	# real path scope. Merely passing through an occupied zone is not a hit.
	for id in receipts.keys():
		if not enemies.has(id):
			receipts.erase(id);continue
		var e:Dictionary=enemies[id]
		var records:Dictionary=receipts[id]
		for key:Vector2i in records.keys():
			var rec:Dictionary=records[key]
			var delta:=old_tick-int(rec.tick)
			var recent:=delta>=0 and delta<=PULSE_TICKS
			var source:Dictionary=live.get(key.x,{})
			var fire:Dictionary=source.get("m8_fire",{})
			var same_field:=not fire.is_empty() and int(fire.v.serial)==key.y
			var ground_receipt:bool=rec.leg in ["fire_direct","fire_ground","fire_ember"]
			if recent:injury(e,key.x,rec)
			if same_field and ground_receipt and Field.inside(b,fire,e):
				steady(e,key.x,"burn")
			if not recent and not same_field:records.erase(key)
		if records.is_empty():receipts.erase(id)
	# Live carried effects are authoritative even between real injury ticks.
	# A replacement can leave the old throw's regular carrier ticks pending.
	# Expiry/replacement on its own must never draw a departure ember.
	for owner in live:
		for h:Dictionary in live[owner].get("m8_embers",[]):
			if h.done or not enemies.has(h.target):continue
			var age:=old_tick-int(h.born)
			var pending:bool=age<20 or (not h.jump and h.tier>=1 and h.left and age<30)
			if not pending:continue
			var e:Dictionary=enemies[h.target]
			steady(e,int(owner),"ember" if h.left or h.jump else "burn")
	for id in rows:
		var row:Dictionary=rows[id]
		row.mode="mixed" if row.burn and row.ember else ("burn" if row.burn else ("ember" if row.ember else "pulse"))
	return rows

