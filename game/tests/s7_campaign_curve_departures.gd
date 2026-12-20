extends "res://tests/s7_campaign_curve_audit.gd"
## Observe the existing combat departure event after the original handler validates it.
class Departures extends "res://scripts/garden_guard/s5_combat_v2.gd":
	var births:Dictionary={}
	var rows:Array=[]
	func born(b:Dictionary,e:Dictionary):
		if b.wave<2:births[int(e.id)]={"actor":str(e.actor),"id":int(e.id),"lane":int(e.lane),"wave":int(b.wave)+1,"birth_tick":int(b.tick),"elite":bool(e.get("elite",false))}
	func departures()->void:
		var b:Dictionary=m.state.battle
		if b.wave>=2:super.departures();return
		var captured:Dictionary={}
		for e in b.enemies:
			if not births.has(int(e.id)):continue
			var length:float=m.path_length(e.lane)
			if e.hp>0 and e.distance<length:continue
			var record:Dictionary=births[int(e.id)].duplicate()
			record.end_tick=int(b.tick)
			record.road_end=length
			record.distance=float(e.distance)
			record.progress=minf(1.0,float(e.distance)/maxf(1.,length))
			record.end_hp=int(e.hp)
			record.guard_target=int(e.target)
			captured[int(e.id)]=record
		var cutoff:int=m.events.size()
		super.departures()
		for event in m.events.slice(cutoff):
			var kind:String=event.get("kind","")
			if kind not in ["retreat","leak"]:continue
			var id:int=int(event.get("enemy_id",event.get("id",-1)))
			if not captured.has(id):continue
			var row:Dictionary=captured[id]
			row.outcome="leaked" if kind=="leak" else "killed"
			rows.append(row)
			captured.erase(id)
var observer:Departures
func build_model(id:String,profile:String):
	var model=super.build_model(id,profile)
	if model==null:return null
	observer=Departures.new(model)
	observer.spawn_observer=observer.born
	model.combat=observer
	return model
func audit(id:String,profile:String,variant:int)->Dictionary:
	var d:=super.audit(id,profile,variant)
	if observer!=null:
		d["actual_departures"]=observer.rows.duplicate(true)
		observer.spawn_observer=Callable()
		observer=null
	return d
