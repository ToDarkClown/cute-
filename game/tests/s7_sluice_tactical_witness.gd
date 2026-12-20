extends "res://tests/s7_sluice_branch_acceptance.gd"

func marked_score(m,b:Dictionary,pad:int,actor:String,side:int)->float:
	var p:Vector2=m.pad_position(pad)
	var r:=float(m.stats(actor).get("radius",80))
	if pad==b.route.highground_pad and "highground" in b.balance_level.enabled_terrain and actor in ["longneck","mushroom"]:r+=32
	var own:=point_samples(m,b,side);var opp:=point_samples(m,b,1-side)
	var v:=coverage(p,own,r)-coverage(p,opp,r)*.12
	if actor=="bigmouth":v*=1.4
	if actor=="mushroom" and side==1 and not b.route.wetland_cells.is_empty():
		var xy:Array=b.route.wetland_cells[0]
		v+=maxf(0.,1.-p.distance_to(Vector2(60+56*xy[0],88+56*xy[1]))/145.)*3.
	return v

func best_move(m,b:Dictionary,omit:Dictionary)->Array:
	var side:int=Gate.destination(b);var phase:Dictionary=Gate.schedule(b)
	if phase.has("switch_tick"):return []
	var taken:={}
	for g in b.guardians:taken[int(g.pad)]=true
	var max_gain:=1.2;var chosen:=[]
	for g in b.guardians:
		if g.actor not in ["bigmouth","longneck","mushroom"] or omit.has(g.id):continue
		var before:=marked_score(m,b,g.pad,g.actor,side)
		for i in b.route.pads.size():
			if taken.has(i) or m.GrainPads.blocked(b,i):continue
			var gain:=marked_score(m,b,i,g.actor,side)-before
			if gain>max_gain:
				max_gain=gain;chosen=[int(g.id),int(g.pad),i,g.actor]
	return chosen

func mobile(id:String,style:int,allow_moves:int)->Dictionary:
	var m=make(id,"C",mode!="official")
	var b:Dictionary=m.state.battle;var plan:=prepare(m,b,style)
	var changes:Array=[];var last:Array=[];var purchases:Array=[];var deaths:={}
	var ticks:=0;var end_wave:Array=[];var prev_w:=0
	for it in 12500:
		if b.phase in ["victory","defeat"]:break
		match b.phase:
			"prep":
				if prev_w!=b.wave:end_wave.append([prev_w+1,b.hp]);prev_w=b.wave
				# Put previous temporary move(s) back only to keep purchase order identical.
				for k in range(last.size()-1,-1,-1):m.swap_guardian(last[k][0],last[k][1])
				last.clear()
				for i in b.plots.size():
					if m.mature(i):m.farm(i)
					if b.plots[i]<0:m.farm(i)
				for wish in plan:
					if m.GrainPads.blocked(b,wish[1]):m.GrainPads.buy(m,wish[1])
					if m.place(wish[0],wish[1]):purchases.append([b.wave+1,wish[0],wish[1]])
				var moved:={}
				for i in allow_moves:
					var pick:=best_move(m,b,moved)
					if pick.is_empty():break
					if m.swap_guardian(pick[0],pick[2]):
						moved[pick[0]]=true;last.append(pick);changes.append([b.wave+1,pick])
					else:break
				if not m.start_wave():break
			"battle":
				var alive:={}
				for g in b.guardians:alive[g.id]=true
				m.tick();ticks+=1
				for g in b.guardians:
					alive.erase(g.id)
					if g.hp<=0:deaths[g.id]=true
				for k in alive:deaths[k]=true
			"reward":
				if not m.choose_upgrade(b.candidates[0],b.reward_queue[0].source):break
			_:break
	end_wave.append([b.wave+1,b.hp])
	return {"phase":b.phase,"hp":b.hp,"ticks":ticks,"deaths":deaths.size(),"purchases":purchases,"moves":changes,"wave_hp":end_wave,"style":style,"max_new_moves_per_prep":allow_moves}

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args or args.size()<5:quit(2);return
	trial_dir=args[2];mode=args[3]
	for id in String(args[1]).split(","):
		var input:=trial_dir.path_join(id+"-candidate.json")
		draft[id]=JSON.parse_string(FileAccess.get_file_as_string(input));sigs[id]=FileAccess.get_sha256(input)
		var cases:=[]
		for style in ([1] if mode=="official" else [0,1]):
			for moves in [0,1,2]:
				var res:=mobile(id,style,moves);cases.append(res)
				print("TACTIC ",id," style ",style," moves ",moves," : ",res.phase," ",res.hp," ",res.deaths)
		data[id]=cases;store_report(args[0])
	quit(0 if failures.is_empty() else 1)
