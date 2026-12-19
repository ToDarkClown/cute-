extends "res://tests/s7_sluice_phase2_model.gd"
# Project test profile only. Simulations use original campaign unlocks, waves and real placement costs.
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args or args.size()<3:quit(2);return
	var raw:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	var mode:=String(args[2])
	var keys:Array=raw.keys()
	for key in keys:
		var level_data:Dictionary=raw[key]
		var id:=str(level_data.id)
		var rows:={}
		data[key]=rows
		draft={id:level_data} if mode!="formal" else {}
		if mode=="search":
			rows.sim=[]
			for i in 2:rows.sim.append(simulate(id,i))
			if str(key).ends_with("confluence"):
				rows.base_zero=[simulate(id,0,"",false),simulate(id,1,"",false)]
			print("SEARCH ",key," zero ",rows.sim.map(func(x):return [x.phase,x.warehouse_hp]))
		elif mode=="qualify" or mode=="formal":
			var m=make(id)
			if m==null:continue
			var b:Dictionary=m.state.battle
			if mode=="formal":
				ck(Gate.valid_level(b.balance_level,b.balance_level.recipe.variants[0].paths) and Gate.automatic(b),id+" installed entry is valid by production allowlist")
				ck(int(b.balance_level.content_revision)==int(level_data.content_revision),id+" installed revision")
			rows.sim=[];rows.baseline=[]
			if mode=="qualify":
				for group in ["","B","C"]:
					for i in 2:
						rows.sim.append(simulate(id,i,group))
				for i in 2:rows.baseline.append(simulate(id,i,"",false))
			else:
				for i in 2:rows.sim.append(simulate(id,i,"B"))
			rows.flights=[]
			for wi in b.balance_level.sluice_waves.size():
				if b.balance_level.sluice_waves[wi].has("switch_tick"):rows.flights.append(flight(id,wi))
			var low:Array=rows.sim.filter(func(x):return x.growth=="B")
			ck(low.size()==2 and low.all(func(x):return x.phase=="victory" and x.warehouse_hp>0), id+" both actual low growth formations keep warehouse")
			ck(low.size()==2 and low[0].deployed!=low[1].deployed,id+" alternative teams actually deployed")
			print("QUALIFY ",id," ",rows.sim.map(func(x):return [x.growth,x.style,x.phase,x.warehouse_hp]))
		else:ck(false,"unknown probe mode")
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":failures,"mode":mode,"cases":data},"  "));f.close()
	quit(0 if failures.is_empty() else 1)
