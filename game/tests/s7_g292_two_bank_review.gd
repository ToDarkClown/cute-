extends "res://tests/s7_g292_rhythm_probe.gd"
# Separate access to both tactical lanes from the price/number of guardians.
# A fixed-bank coach receives the exact same recruit order and prep operations.
var doctrine := "split"
func prepare(m,b:Dictionary,style:int)->Array:
	var both := super.prepare(m,b,style)
	if doctrine=="split":return both
	var side := 0 if doctrine=="north" else 1
	var near := point_samples(m,b,side)
	var opposite := point_samples(m,b,1-side)
	var result:Array=[]
	var used:={}
	for wish in both:
		var actor:String=wish[0]
		var r:=float(m.stats(actor).get("radius",80.0))
		var best:=-1
		var score:=-99999.0
		for i in b.route.pads.size():
			if used.has(i):continue
			var pos:Vector2=m.pad_position(i)
			var n:=coverage(pos,near,r)
			var s:=coverage(pos,opposite,r)
			var v:=n-s*.18
			if actor=="healer":
				for other in result:
					if pos.distance_to(m.pad_position(other[1]))<=r:v+=2.0
			if actor=="bigmouth":v+=pos.x*.001
			if v>score:score=v;best=i
		if best>=0:result.append([actor,best]);used[best]=true
	return result

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args or args.size()<3:quit(2);return
	var use_draft:bool=args[2]=="draft"
	if use_draft:
		var raw:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(args[1]))
		draft={"G292":raw["wide-only"]}
	var cases:Array=[]
	for cfg in [["",0,"split"],["",1,"split"],["C",0,"split"],["C",1,"split"],["D",0,"split"],["D",1,"split"],["D",0,"north"],["D",0,"south"],["E",0,"split"],["E",1,"split"],["G",0,"split"],["G",0,"north"],["G",0,"south"]]:
		doctrine=cfg[2]
		var result:=run_match("G292",cfg[1],cfg[0],use_draft)
		result["doctrine"]=doctrine
		cases.append(result)
		print(cfg," ",str([result.phase,result.warehouse_hp,result.guard_losses,result.ticks]))
	doctrine="split"
	var pass_log:=flight("G292",2)
	var m=stage("G292","",use_draft)
	ck(int(m.state.battle.balance_level.content_revision)==5,"real source/trial is target revision and not predecessor")
	ck(Gate.automatic(m.state.battle),"automatic gate activated")
	# An unpublished candidate intentionally cannot pass the production allow-list.
	if not use_draft:
		ck(Gate.allowed_auto(m.state.battle.balance_level) and Gate.valid_level(m.state.battle.balance_level,m.state.battle.balance_level.recipe.variants[0].paths),"installed gate is allow-listed and its real layout is legal")
	ck(cases[0].phase=="defeat" and cases[1].phase=="defeat","both zero-growth formations lose naturally")
	ck(cases.slice(2,6).all(func(x):return x.phase=="victory"),"both normal and high-investment formations clear")
	ck(cases[10].phase=="victory" and cases[10].warehouse_hp>cases[11].warehouse_hp and cases[10].warehouse_hp>cases[12].warehouse_hp,"same maximum-growth roster saves warehouse HP on both banks versus either fixed-bank priority")
	ck(pass_log.counts.all(func(t):return t[0]>0 and t[1]>0) and pass_log.continued_pre_switch_steps>0,"each real entrance supplies both W3 branches, committed enemies continue")
	var refs:={}
	if use_draft:
		for id in ["G291","G293"]:
			refs[id]=[run_match(id,0,"D",false),run_match(id,1,"D",false)]
	var f:=FileAccess.open(args[0],FileAccess.WRITE);f.store_string(JSON.stringify({"checks":checks,"failures":failures,"draft":use_draft,"cases":cases,"growth":growth_info,"traffic":pass_log,"neighbors":refs},"  "));f.close()
	quit(0 if failures.is_empty() else 1)
