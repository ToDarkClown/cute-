extends "res://tests/treasure_test.gd"

var mode=""
var swap=false
var orders=false
var hits=[]
var waves=[]
var commands=[]

func before_waves(m):
	if mode!="original":m.enable({},mode=="splash")
	if swap:check(m.swap_guardian(3,3),"swap mushroom and healer")
	m.combat.observation={}

func before_step(m,ticks):
	var b=m.state.battle
	if orders and (ticks==0 or (b.wave==1 and ticks==330)):
		var key=["box","hay","vault","vault"][b.wave]
		commands.append([b.wave,ticks,key,click(m,key)])

func after_step(m):
	var b=m.state.battle
	for e in m.events:
		if e.kind=="hit" and e.from==3:
			hits.append([b.wave,b.tick,e.to,e.amount,e.get("splash_landed",false)])
	if b.phase!="battle":waves.append([m.left.duplicate(),b.report.damage,hits.size()])

func sample(kind,use_orders=false,move=false):
	mode=kind
	swap=move
	orders=use_orders
	hits=[]
	waves=[]
	commands=[]
	var m=Trial.new()
	replay(m,"reserve")
	var row=traces.back()
	row.merge({"mode":mode,"swap":swap,"orders":commands,"trial_waves":waves,"hits":hits,
		"history":m.history,"paid":m.paid,"observation":m.combat.observation})
	print(kind,orders,swap,waves,m.paid,commands)
	return row

# Boundary fixtures use the real attack builder, with controlled enemy distance / remaining durability.
func collision():
	var m=Trial.new()
	prepare(m,"G134")
	m.enable({"G017/hay":true},true)
	check(m.left.hay==24,"separate level keys")
	check(m.place("bigmouth",4) and m.place("mushroom",7) and m.start_wave(),"collision team")
	var b=m.state.battle
	var combat=m.combat
	combat.spawn({"enemy":"slime","lane":0,"distance":725.0})
	var target=b.enemies.back()
	target.distance=725.0
	var mushroom=b.guardians[1]
	var origin=combat.pos(target)
	var radius=m.guardian_stats(mushroom).splash_radius
	print("boundary ",origin,radius)
	check(origin.distance_to(m.points.hay)<=radius,"blast covers hay")
	m.left.hay=1
	check(click(m,"hay"),"last point")
	var attacks=[]
	combat.guardians(attacks,[])
	check(m.left.hay==1 and attacks.size()==1 and attacks[0].primary,"busy mushroom defends, bigmouth cannot mine")
	if attacks.is_empty():return
	check(combat.apply_attack(attacks[0],{})>0,"main damage")
	check(m.pending()==20 and m.history.filter(func(e):return e[2]=="splash").size()==1 and m.order=="","once only")
	# Another phase of this fixture isolates splash eligibility.
	b.tick+=1
	m.left.hay=4
	target.hp=10
	var shot=attacks[0].duplicate()
	shot.amount=1
	shot.primary=false
	combat.apply_attack(shot,{})
	shot.primary=true
	shot.kind="chain"
	combat.apply_attack(shot,{})
	shot.kind="normal"
	shot.to=-9
	combat.apply_attack(shot,{})
	check(m.left.hay==4,"secondary, chain and miss excluded")
	shot.to=target.id
	shot.amount=100
	combat.apply_attack(shot,{})
	check(target.hp==0 and m.left.hay==3,"lethal primary")
	m.blast(mushroom,origin,radius)
	check(m.left.hay==3,"same shot ignored")
	b.tick+=1
	combat.apply_attack(shot,{})
	check(m.left.hay==3,"no damage")
	traces.append({"boundary":m.history,"radius":radius,"origin":origin})

func run():
	if "--test-user" not in OS.get_cmdline_user_args():
		quit(2)
		return
	var base=sample("original")
	var passive=sample("splash")
	var a=sample("active",true)
	var c=sample("splash",true)
	var moved=sample("splash",false,true)
	for k in ["hits","waves","spawns","result","observation"]:
		check(base[k]==passive[k],"unmodified "+k)
		check(a[k]==c[k],"same active "+k)
	check(passive.trial_waves.back()[0]!=moved.trial_waves.back()[0],"placement changes splash")
	check(a.paid==0 and c.paid==0 and a.orders==c.orders,"no credit for partial treasure")
	check(a.trial_waves.back()[0].hay-c.trial_waves.back()[0].hay==8,"eight additional ranged hits")
	check(passive.hits.filter(func(h):return h[0]==0 and h[1]==362).size()>1 and passive.history.filter(func(e):return e[1]==361).size()==1,"many targets cost one point")
	collision()
	save_report()
