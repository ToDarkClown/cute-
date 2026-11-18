extends RefCounted
## Version 4 arcade transactions. Presentation consumes numbered events only.
const KINDS=["play_pea","play_ball","play_bubble","play_marble","play_pinball"]
const SEED_STREAK_TARGET := 5
const SEED_FRENZY_DURATION := 5.0
const PATH=[Vector2(35,85),Vector2(435,85),Vector2(435,155),Vector2(55,155),Vector2(55,225),Vector2(390,225)]
const BUMPERS=[Vector2(151,139),Vector2(280,130),Vector2(231,191)]
const LANTERNS=[Vector2(113,85),Vector2(185,77),Vector2(262,77),Vector2(336,85)]
const PIVOTS=[Vector2(114,304),Vector2(366,304)]
const FLIPPER_LENGTH=96.0
const FLIPPER_UPSTROKE_BOOST := 1.35
const PINBALL_MAX_SPEED := 650.0
const SHOOTER=Vector2(423,307)
const SERVE_DURATION := .73
const SHOOTER_GATE=[Vector2(396,124),Vector2(446,103)]
const PINBALL_RAILS=[
	[Vector2(31,240),Vector2(31,111),Vector2(51,83),Vector2(101,64),Vector2(347,64),Vector2(401,81),Vector2(448,118),Vector2(448,331)],
	[Vector2(31,240),PIVOTS[0]],
	[Vector2(398,124),Vector2(398,238),PIVOTS[1]],
	[Vector2(398,238),Vector2(398,331)],
]
static func emit(a: Dictionary,kind: String,p: Vector2=Vector2.ZERO,color: int=0,value: int=0,balls: Array=[]) -> void:
	a.event_seq+=1;a.events.append({"seq":a.event_seq,"kind":kind,"x":p.x,"y":p.y,"color":color,"value":value,"balls":balls});a.events=a.events.slice(-24)
static func random(a: Dictionary,n: int) -> int:
	var x=int(a.rng);x=((x^(x<<13))^(x>>17))&0xffffffff;a.rng=(x^(x<<5))&0xffffffff;return a.rng%maxi(1,n)
static func new_game(kind: String,seed_value: int,easy: bool) -> Dictionary:
	var a={"version":4,"kind":kind,"elapsed":0.0,"duration":120.0,"score":0,"paused":false,"easy":easy,"rng":seed_value,"aim":[240.0,90.0],"shot":{},"color":0,"next":1,"cooldown":0.0,"feedback":"","feedback_for":0.0,"ended":false,"won":false,"shots":0,"misses":0,"stage":1,"ready_for":1.5,"stage_wait":0.0,"end_for":0.0,"event_seq":0,"events":[],"next_id":1,"combo":0,"best_combo":0,"lives":3,"await_launch":false}
	if kind=="play_bubble":a.grid=[];bubble_board(a)
	elif kind=="play_marble":a.chain=[];a.chain_ids=[];a.progress=540.0;marble_board(a)
	elif kind=="play_pinball":
		a.ball=[SHOOTER.x,SHOOTER.y];a.velocity=[0.0,0.0];a.flipper=0.0;a.left_for=0.0;a.right_for=0.0;a.bumper_cd=[0.0,0.0,0.0];a.targets=[false,false,false,false];a.multiplier=1;a.save_for=0.0;a.await_launch=true;a.flipper_angles=[.32,.32];a.flipper_speeds=[0.0,0.0]
	elif kind=="play_ball":
		a.pet_x=240.0;a.ball=[240.0,302.0];a.velocity=[140.0,-210.0];a.bricks=[];a.powerups=[];a.wide_for=0.0;a.slow_for=0.0;a.shield=0;a.await_launch=true;brick_board(a)
	else:
		a.pet_x=240.0;a.seeds=[];a.spawn_in=.35;a.spawn=0;a.streak=0;a.catches=0;a.lives=5
		a.color=1
		a.frenzy_for=0.0
	emit(a,"stage",Vector2(240,180),0,1);return a
static func id(a: Dictionary) -> int:var n=a.next_id;a.next_id+=1;return n
static func bubble_position(b: Dictionary) -> Vector2:return Vector2(39+b.col*36+(18 if b.row%2 else 0),84+b.row*31)
static func bubble_board(a: Dictionary) -> void:
	a.grid=[];a.misses=0
	var rows=mini(5,3+int(a.stage/2))
	for row in range(rows):
		for col in range(11):
			if a.stage%3==2 and row>0 and col in [3,7]:continue
			var color=int(col/2+row+a.stage-1)%4
			if a.stage%3==0:color=int(col/3+row/2+a.stage)%4
			a.grid.append({"id":id(a),"row":row,"col":col,"color":color})
	a.color=0;a.next=1
static func marble_board(a: Dictionary) -> void:
	a.chain=[];a.chain_ids=[];a.progress=540.0
	for i in range(mini(36,16+a.stage*2)):a.chain.append(int(i/2+a.stage-1)%4);a.chain_ids.append(id(a))
static func brick_board(a: Dictionary) -> void:
	a.bricks=[]
	a.powerups=[]
	for row in range(4):
		for col in range(6):
			if a.stage%3==2 and row in [1,2] and col in [2,3]:continue
			var hp=mini(3,1+int(a.stage/2)) if row<2 else 1
			a.bricks.append({"id":id(a),"x":37+col*68,"y":79+row*25,"hp":hp,"max_hp":hp,"color":(row+a.stage-1)%4})
static func active_colors(a: Dictionary) -> Array:
	var result=[]
	for color in a.chain if a.kind=="play_marble" else a.grid.map(func(b):return b.color):
		if not color in result:result.append(color)
	return result if not result.is_empty() else [0,1,2,3]
static func feedback(a: Dictionary,text: String) -> void:a.feedback=text;a.feedback_for=1.25
static func add_score(a: Dictionary,points: int,p: Vector2) -> void:
	a.score=mini(10000,a.score+points);emit(a,"score",p,0,points)
static func launch(a: Dictionary) -> bool:
	if a.paused or a.ended or a.ready_for>0 or not a.await_launch:return false
	a.await_launch=false
	if a.kind=="play_pinball":a.shots+=1;serve_pinball(a);a.save_for=3.0
	else:a.ball=[a.pet_x,296.0];a.velocity=[125.0,-225.0]
	emit(a,"launch",Vector2(a.ball[0],a.ball[1]));return true
static func input(a: Dictionary,p: Vector2,fire: bool=false,swap: bool=false) -> bool:
	if a.paused or a.ended:return false
	if a.kind in ["play_pea","play_ball"]:
		a.pet_x=clampf(p.x,54,426)
		if a.kind=="play_ball" and fire:return launch(a)
		if a.kind=="play_pea" and fire:a.color=1-int(a.color)
		return true
	a.aim=[clampf(p.x,20,460),clampf(p.y,60,314)]
	if a.kind=="play_pinball":
		if fire:
			if a.await_launch:return launch(a)
			if p.x<=240:a.left_for=.12
			if p.x>=240:a.right_for=.12
		return true
	if swap:
		var previous=a.color;a.color=a.next;a.next=previous;emit(a,"swap",Vector2(240,330));return true
	if not fire:return true
	if a.ready_for>0 or a.stage_wait>0 or not a.shot.is_empty() or a.cooldown>0:return false
	var origin=Vector2(240,330);var direction=(Vector2(a.aim[0],a.aim[1])-origin).normalized()
	if direction.y>-.15:direction=Vector2(direction.x,-.15).normalized()
	a.shot={"x":origin.x,"y":origin.y,"vx":direction.x*490,"vy":direction.y*490,"color":a.color};a.shots+=1
	a.color=a.next;var options=active_colors(a);a.next=options[random(a,options.size())];a.cooldown=.2;emit(a,"shoot",origin,a.shot.color);return true
static func component(a: Dictionary,start: Array,same: bool) -> Array:
	var seen=start.duplicate();var cursor=0
	while cursor<seen.size():
		var current=seen[cursor];var p=bubble_position(a.grid[current])
		for i in range(a.grid.size()):
			if not i in seen and (not same or a.grid[i].color==a.grid[current].color) and p.distance_squared_to(bubble_position(a.grid[i]))<38*38:seen.append(i)
		cursor+=1
	return seen
static func bubble_images(a: Dictionary,indexes: Array) -> Array:
	var result=[]
	for index in indexes:
		var b=a.grid[index];var p=bubble_position(b);result.append({"x":p.x,"y":p.y,"color":b.color})
	return result
static func clear_stage(a: Dictionary) -> void:
	emit(a,"clear",Vector2(240,175),0,a.stage)
	if a.stage>=3:
		feedback(a,"三关全清！")
		end(a,true)
	else:
		a.stage_wait=1.15
		feedback(a,"清空！准备下一关")
static func end(a: Dictionary,won: bool=false) -> void:
	if a.ended:return
	a.ended=true;a.won=won;a.end_for=1.1;emit(a,"finish",Vector2(240,180),0,a.score)
static func attach_bubble(a: Dictionary,p: Vector2,color: int) -> void:
	var best={};var distance=INF
	for row in range(8):
		for col in range(11):
			var b={"id":a.next_id,"row":row,"col":col,"color":color};var q=bubble_position(b)
			if a.grid.any(func(item):return item.row==row and item.col==col):continue
			if (row==0 or a.grid.any(func(item):return bubble_position(item).distance_to(q)<38)) and p.distance_squared_to(q)<distance:distance=p.distance_squared_to(q);best=b
	if best.is_empty():end(a);return
	id(a);a.grid.append(best);emit(a,"attach",bubble_position(best),color)
	var matched=component(a,[a.grid.size()-1],true)
	if matched.size()>=3:
		emit(a,"pop",p,color,matched.size(),bubble_images(a,matched));matched.sort();matched.reverse()
		for index in matched:a.grid.remove_at(index)
		var roots=[]
		for i in range(a.grid.size()):
			if a.grid[i].row==0:roots.append(i)
		var connected=component(a,roots,false);var falling=[]
		for i in range(a.grid.size()):
			if not i in connected:falling.append(i)
		if not falling.is_empty():emit(a,"fall",p,color,falling.size(),bubble_images(a,falling))
		falling.reverse()
		for i in falling:a.grid.remove_at(i)
		a.combo+=1;a.best_combo=maxi(a.best_combo,a.combo);a.misses=0
		var points=matched.size()*10+falling.size()*20;add_score(a,points,p);feedback(a,"消除%d · 掉落%d · 连击%d" % [matched.size(),falling.size(),a.combo])
	else:
		a.combo=0;a.misses+=1;feedback(a,"同色3连 · 再失误%d次下降" % (4-a.misses))
		if a.misses>=4:
			for b in a.grid:b.row+=1
			for col in range(11):a.grid.append({"id":id(a),"row":0,"col":col,"color":random(a,4)})
			a.misses=0;emit(a,"descend",Vector2(240,84));feedback(a,"花藤下降 · 留意警戒线")
	if a.grid.is_empty():clear_stage(a)
	elif a.grid.any(func(b):return b.row>=7):feedback(a,"泡泡到达警戒线");end(a)
	var options=active_colors(a)
	if not a.color in options:a.color=options[random(a,options.size())]
	if not a.next in options:a.next=options[random(a,options.size())]
static func path_length() -> float:
	var length=0.0
	for i in range(1,PATH.size()):length+=PATH[i-1].distance_to(PATH[i])
	return length
static func path_point(distance: float) -> Vector2:
	var remaining=maxf(0,distance)
	for i in range(1,PATH.size()):
		var length=PATH[i-1].distance_to(PATH[i])
		if remaining<=length:return PATH[i-1].lerp(PATH[i],remaining/length)
		remaining-=length
	return PATH[-1]
static func insert_marble(a: Dictionary,index: int,color: int) -> void:
	if a.chain_ids.size()!=a.chain.size():a.chain_ids=[];for_unused_ids(a)
	index=clampi(index,0,a.chain.size());a.chain.insert(index,color);a.chain_ids.insert(index,id(a))
	var center=index;var total=0;var chain_count=0
	emit(a,"attach",path_point(a.progress-index*30),color)
	while center>=0 and center<a.chain.size():
		var lo=center;var hi=center
		while lo>0 and a.chain[lo-1]==a.chain[center]:lo-=1
		while hi+1<a.chain.size() and a.chain[hi+1]==a.chain[center]:hi+=1
		if hi-lo+1<3:break
		var images=[]
		for i in range(lo,hi+1):
			var p=path_point(a.progress-i*30);images.append({"x":p.x,"y":p.y,"color":a.chain[i]})
		var count=hi-lo+1;chain_count+=1;emit(a,"chain",path_point(a.progress-center*30),color,chain_count,images)
		for i in range(count):a.chain.remove_at(lo);a.chain_ids.remove_at(lo)
		total+=count;a.progress=maxf(0,a.progress-count*30)
		if lo>0 and lo<a.chain.size() and a.chain[lo-1]==a.chain[lo]:center=lo
		else:break
	if total>0:
		a.combo=chain_count;a.best_combo=maxi(a.best_combo,chain_count);add_score(a,total*10,path_point(a.progress));feedback(a,"消除%d颗 · %d重连锁" % [total,chain_count])
	else:a.combo=0;feedback(a,"插入完成 · 同色3连消除")
	if a.chain.is_empty():clear_stage(a)
	elif a.chain.size()>=75:
		feedback(a,"珠链过长，试试瞄准连续同色珠")
		end(a)
	var options=active_colors(a)
	if not a.color in options:a.color=options[random(a,options.size())]
	if not a.next in options:a.next=options[random(a,options.size())]
static func for_unused_ids(a: Dictionary) -> void:
	for _i in a.chain:a.chain_ids.append(id(a))
static func tick(a: Dictionary,dt: float) -> void:
	if a.paused:return
	if a.ended:a.end_for=maxf(0,a.end_for-dt);return
	if a.ready_for>0:a.ready_for=maxf(0,a.ready_for-dt);return
	if a.stage_wait>0:
		a.stage_wait=maxf(0,a.stage_wait-dt)
		if a.stage_wait==0:
			a.stage+=1
			if a.kind=="play_bubble":bubble_board(a)
			elif a.kind=="play_marble":marble_board(a)
			elif a.kind=="play_ball":brick_board(a);a.await_launch=true
			emit(a,"stage",Vector2(240,180),0,a.stage)
		return
	if a.await_launch:return
	var remaining=minf(maxf(0,dt),a.duration-a.elapsed)
	while remaining>0 and not a.ended and a.stage_wait<=0 and not a.await_launch:
		var step=minf(remaining,1.0/120);remaining-=step;a.elapsed+=step;a.cooldown=maxf(0,a.cooldown-step);a.feedback_for=maxf(0,a.feedback_for-step)
		match a.kind:
			"play_pea":seed_step(a,step)
			"play_ball":brick_step(a,step)
			"play_pinball":pinball_step(a,step)
			_:shoot_step(a,step)
	if a.elapsed>=a.duration-.00001:
		a.elapsed=a.duration
		end(a,a.kind in ["play_pea","play_pinball"])
static func shoot_step(a: Dictionary,step: float) -> void:
	if a.kind=="play_marble":
		a.progress+=(7+mini(10,a.stage*2))*(.75 if a.easy else 1.0)*step
		if a.progress>=path_length():a.progress=path_length();feedback(a,"珠链进入终点");end(a);return
	if a.shot.is_empty():return
	var s=a.shot;s.x+=s.vx*step;s.y+=s.vy*step
	if s.x<23 or s.x>457:s.x=clampf(s.x,23,457);s.vx=-s.vx;emit(a,"bounce",Vector2(s.x,s.y),s.color)
	if a.kind=="play_bubble":
		if s.y<=84 or a.grid.any(func(b):return bubble_position(b).distance_to(Vector2(s.x,s.y))<33):attach_bubble(a,Vector2(s.x,s.y),s.color);a.shot={}
	else:
		for i in range(a.chain.size()):
			var p=path_point(a.progress-i*30)
			if Vector2(s.x,s.y).distance_to(p)<28:
				insert_marble(a,i if (Vector2(s.x,s.y)-p).dot(path_point(a.progress-i*30+2)-p)>0 else i+1,s.color);a.shot={};break
		if not a.shot.is_empty() and s.y<46:a.shot={};emit(a,"miss",Vector2(s.x,60),s.color)
static func seed_step(a: Dictionary,step: float) -> void:
	var frenzy: bool = a.get("frenzy_for", 0.0) > 0.0
	a.spawn_in=maxf(0.0,a.spawn_in-step)
	if a.spawn_in<=0 and a.seeds.size()<(32 if frenzy else 8):
		a.spawn+=1
		a.seeds.append({"id":id(a),"x":float(40+random(a,400)),"y":64.0,
			"vx":float(random(a,61)-30),"kind":2 if frenzy else random(a,2)})
		a.spawn_in=.13 if frenzy else maxf(.33,.85-a.stage*.07)
	var frenzy_started := false
	var fall_speed: float = (235.0 if frenzy else 100.0+a.stage*10)*(.8 if a.easy else 1.0)
	for i in range(a.seeds.size()-1,-1,-1):
		var seed: Dictionary = a.seeds[i]
		seed.y+=fall_speed*step
		seed.x=clampf(seed.x+seed.vx*step,28,452)
		if seed.y>=290 and seed.y<=317 and absf(seed.x-a.pet_x)<(48 if a.easy else 37):
			var p := Vector2(seed.x,302)
			if frenzy or int(seed.kind==1)==a.color:
				a.catches+=1
				add_score(a,2 if frenzy else 1,p)
				if not frenzy:
					a.streak+=1
					a.best_combo=maxi(a.best_combo,a.streak)
					if a.streak>=SEED_STREAK_TARGET:
						a.streak=0
						a.frenzy_for=SEED_FRENZY_DURATION
						a.duration=maxf(a.duration,a.elapsed+SEED_FRENZY_DURATION)
						a.spawn_in=0.0
						frenzy=true
						frenzy_started=true
						emit(a,"jackpot",Vector2(240,179))
				emit(a,"catch",p,int(a.color),a.streak)
			else:
				add_score(a,-1,p)
				emit(a,"hurt",p)
				a.streak=0
			a.seeds.remove_at(i)
		elif seed.y>335:
			a.streak=0
			a.seeds.remove_at(i)
	if frenzy_started:
		for seed in a.seeds:seed.kind=2
	elif frenzy:
		a.frenzy_for=maxf(0.0,a.frenzy_for-step)
		if a.frenzy_for<=0.00001:
			a.frenzy_for=0.0
			a.seeds=a.seeds.filter(func(seed):return seed.kind!=2)
	var stage=1+int(a.catches/12)
	if stage!=a.stage:a.stage=stage;emit(a,"stage",Vector2(240,180),0,stage)
static func brick_step(a: Dictionary,step: float) -> void:
	a.wide_for=maxf(0,a.wide_for-step);a.slow_for=maxf(0,a.slow_for-step)
	var p=Vector2(a.ball[0],a.ball[1]);var v=Vector2(a.velocity[0],a.velocity[1]);var old=p;p+=v*step*(.75 if a.easy or a.slow_for>0 else 1.0)
	if p.x<28 or p.x>452:p.x=clampf(p.x,28,452);v.x=-v.x;emit(a,"bounce",p)
	if p.y<70:p.y=70;v.y=absf(v.y);emit(a,"bounce",p)
	for brick in a.bricks:
		if brick.hp<=0 or not Rect2(brick.x-7,brick.y-7,68,33).has_point(p):continue
		brick.hp-=1
		if old.y<=brick.y-7 or old.y>=brick.y+26:
			p.y=brick.y-7.01 if v.y>0 else brick.y+26.01
			v.y=-v.y
		else:
			p.x=brick.x-7.01 if v.x>0 else brick.x+61.01
			v.x=-v.x
		add_score(a,5 if brick.hp==0 else 2,Vector2(brick.x+28,brick.y));emit(a,"brick",Vector2(brick.x+28,brick.y+9),brick.color,brick.hp)
		if brick.hp==0 and random(a,5)==0:a.powerups.append({"id":id(a),"x":float(brick.x+28),"y":float(brick.y),"kind":random(a,3)})
		break
	var half=57 if a.wide_for>0 else 47 if a.easy else 37
	if v.y>0 and old.y<=301 and p.y>=301 and absf(p.x-a.pet_x)<half+6:
		# Paddle bounce speed increases as in mads-fs/godot-breakout (MIT).
		var angle=clampf((p.x-a.pet_x)/half,-1,1)*1.05;var speed=clampf(v.length()*1.05,255,390)
		p.y=300;v=Vector2(sin(angle),-cos(angle))*speed;emit(a,"paddle",p)
	if p.y>335:
		if a.shield>0:a.shield-=1;p.y=328;v.y=-absf(v.y);emit(a,"shield",p)
		else:a.lives-=1;a.await_launch=true;p=Vector2(a.pet_x,296);v=Vector2(125,-225);emit(a,"hurt",p);feedback(a,"点击场地或按 Enter 重新发球")
	for i in range(a.powerups.size()-1,-1,-1):
		var power=a.powerups[i];power.y+=85*step
		if power.y>290 and absf(power.x-a.pet_x)<half+10:
			if power.kind==0:a.wide_for=12
			elif power.kind==1:a.slow_for=10
			else:a.shield=1
			emit(a,"power",Vector2(power.x,294),power.kind);feedback(a,["挡板变宽12秒","慢速球10秒","获得一次护底"][power.kind]);a.powerups.remove_at(i)
		elif power.y>340:a.powerups.remove_at(i)
	a.ball=[p.x,p.y];a.velocity=[v.x,v.y]
	if a.lives<=0:end(a)
	elif a.bricks.all(func(b):return b.hp<=0):clear_stage(a)
static func pinball_flipper_tip(side: int, angle: float) -> Vector2:
	var direction=Vector2(cos(angle)*(-1.0 if side==1 else 1.0),sin(angle))
	return PIVOTS[side]+direction*FLIPPER_LENGTH

static func pinball_contact(p: Vector2, v: Vector2, from: Vector2, to: Vector2, radius: float, restitution: float, angular_speed: float = 0.0) -> Array:
	var contact=Geometry2D.get_closest_point_to_segment(p,from,to)
	var offset=p-contact
	if offset.length_squared()>=radius*radius:return [p,v,false]
	var normal=offset.normalized() if offset.length_squared()>.0001 else (to-from).orthogonal().normalized()
	var surface_velocity=(from-contact).orthogonal()*angular_speed
	var relative=v-surface_velocity
	var closing=relative.dot(normal)
	var bounced=closing<0.0
	if bounced:v-=normal*closing*(1.0+restitution)
	return [contact+normal*radius,v,bounced]

static func advance_pinball_flippers(a: Dictionary, step: float) -> void:
	# The rotational spring/solenoid calculation is adapted from Pinhead's
	# SolenoidSpring.gd (MIT). Integrate torque in the saved 2D table state.
	var angles: Array=a.get("flipper_angles",[.32,.32])
	var speeds: Array=a.get("flipper_speeds",[0.0,0.0])
	a.left_for=maxf(0,a.left_for-step)
	a.right_for=maxf(0,a.right_for-step)
	a.flipper=maxf(a.left_for,a.right_for)
	for side in range(2):
		var powered=a.left_for>0 if side==0 else a.right_for>0
		if a.easy and a.ball[1]>246 and a.ball[1]<310 and a.velocity[1]>0:
			var on_side=a.ball[0]<240 if side==0 else a.ball[0]>=240
			powered=powered or on_side
		var spring_displacement=angles[side]-.32
		var spring_torque=-340.0*spring_displacement
		var solenoid_torque=-400.0 if powered else 0.0
		speeds[side]=clampf(speeds[side]+(spring_torque+solenoid_torque-22.0*speeds[side])*step,-15.0,15.0)
		var angle=angles[side]+speeds[side]*step
		angles[side]=clampf(angle,-.40,.32)
		if angle!=angles[side]:speeds[side]=0.0
	a.flipper_angles=angles
	a.flipper_speeds=speeds

static func pinball_step(a: Dictionary, step: float) -> void:
	advance_pinball_flippers(a,step)
	a.save_for=maxf(0,a.save_for-step)
	var p=Vector2(a.ball[0],a.ball[1])
	var v=Vector2(a.velocity[0],a.velocity[1])
	# Migrate a ball caught behind the old shooter rail on its next tick.
	if not a.has("serve_time") and p.x>410 and p.y>115 and a.shots>0:serve_pinball(a)
	if a.get("serve_time",0.0)>0:
		a.serve_time=maxf(0.0,a.serve_time-step)
		var time := 1.0-float(a.serve_time)/SERVE_DURATION
		var exit_y := 104.0+4.0*posmod(a.shots,3)
		p=SHOOTER.lerp(Vector2(SHOOTER.x,exit_y),minf(time/.70,1.0))
		p.x-=105.0*pow(clampf((time-.70)/.30,0.0,1.0),2)
		a.ball=[p.x,p.y]
		if a.serve_time==0.0:a.velocity=[-285.0, -52.0+24.0*posmod(a.shots,3)]
		return
	v.y+=335.0*step
	p+=v*step
	for rail_index in range(PINBALL_RAILS.size()):
		var rail=PINBALL_RAILS[rail_index]
		for segment in range(1,rail.size()):
			var result=pinball_contact(p,v,rail[segment-1],rail[segment],10.5,.82)
			p=result[0];v=result[1]
			var sling=rail_index==1 or (rail_index==2 and segment==2)
			if result[2] and sling and p.y<290.0 and v.length()>135.0:
				v+=Vector2(170.0 if rail_index==1 else -170.0,-155.0)
			if result[2] and v.length()>150.0:emit(a,"bounce",p)
	# A one-way wire gate lets the plunger send a ball up the lane and
	# deflects a returning ball back toward the playfield.
	if v.y>20.0 and p.x>403.0 and p.y<127.0:
		var gate=pinball_contact(p,v,SHOOTER_GATE[0],SHOOTER_GATE[1],8.0,.88)
		if gate[2]:
			p=gate[0];v=gate[1]
			emit(a,"bounce",p)
	for i in range(LANTERNS.size()):
		if p.distance_squared_to(LANTERNS[i])>18.0*18.0 or a.targets[i]:continue
		a.targets[i]=true
		add_score(a,15*a.multiplier,p)
		emit(a,"target",p,i)
		if a.targets.all(func(on):return on):
			add_score(a,75*a.multiplier,Vector2(240,112))
			a.targets=[false,false,false,false]
			a.multiplier=mini(3,a.multiplier+1)
			emit(a,"jackpot",Vector2(240,165),0,a.multiplier)
			feedback(a,"花灯全亮！得分倍率 ×%d" % a.multiplier)
	for i in range(BUMPERS.size()):
		a.bumper_cd[i]=maxf(0,a.bumper_cd[i]-step)
		var offset=p-BUMPERS[i]
		if offset.length_squared()>=32.0*32.0:continue
		var normal=offset.normalized() if offset.length_squared()>.001 else Vector2.UP
		p=BUMPERS[i]+normal*32.0
		if v.dot(normal)>=0:continue
		v=v.bounce(normal)+normal*185.0
		if a.bumper_cd[i]<=0:
			add_score(a,10*a.multiplier,p)
			a.bumper_cd[i]=.16
			emit(a,"bumper",BUMPERS[i],i)
	for side in range(2):
		var powered=a.left_for>0 if side==0 else a.right_for>0
		var angle: float=a.flipper_angles[side]
		var stroke_speed: float = a.flipper_speeds[side]
		var angular_speed := stroke_speed * (-1.0 if side == 1 else 1.0)
		var impact_speed := angular_speed * FLIPPER_UPSTROKE_BOOST if stroke_speed < 0.0 else angular_speed
		var result=pinball_contact(p,v,PIVOTS[side],pinball_flipper_tip(side,angle),13.0,.65,impact_speed)
		p=result[0];v=result[1]
		if result[2] and (powered or a.easy) and absf(angular_speed)>1.5:
			emit(a,"flipper",p)
	if p.y>351.0 or p.x<12.0 or p.x>468.0:
		if a.save_for>0.0:
			serve_pinball(a)
			a.save_for=0.0
			emit(a,"shield",SHOOTER)
			feedback(a,"发球保护")
			return
		a.lives-=1
		a.await_launch=true
		p=SHOOTER
		v=Vector2.ZERO
		a.multiplier=1
		emit(a,"hurt",p)
		feedback(a,"落球 · Enter 再发球")
	v=v.limit_length(PINBALL_MAX_SPEED)
	a.ball=[p.x,p.y]
	a.velocity=[v.x,v.y]
	if a.lives<=0:end(a)

static func serve_pinball(a: Dictionary) -> void:
	a.ball=[SHOOTER.x,SHOOTER.y]
	a.velocity=[0.0,-420.0]
	a.serve_time=SERVE_DURATION

static func finite(value: Variant,lo: float,hi: float) -> bool:return (value is int or value is float) and is_finite(value) and value>=lo and value<=hi
static func integer(value: Variant,lo: int,hi: int) -> bool:return finite(value,lo,hi) and value==int(value)
static func valid(a: Dictionary) -> bool:
	if a.get("version")!=4 or not a.get("kind") in KINDS:return false
	if a.has("serve_time") and (a.kind!="play_pinball" or not finite(a.serve_time,0.0,SERVE_DURATION)):return false
	for key in ["paused","easy","ended","won","await_launch"]:
		if not a.get(key) is bool:return false
	for spec in [["elapsed",0,125 if a.kind=="play_pea" else 120],["duration",120,125 if a.kind=="play_pea" else 120],["score",-1000 if a.kind=="play_pea" else 0,10000],["rng",0,4294967295],["shots",0,10000],["misses",0,4],["stage",1,100],["ready_for",0,1.5],["stage_wait",0,1.15],["end_for",0,1.1],["event_seq",0,1000000],["next_id",1,1000000],["combo",0,1000],["best_combo",0,1000],["lives",0,5],["cooldown",0,.3],["feedback_for",0,1.25]]:
		if not finite(a.get(spec[0]),spec[1],spec[2]):return false
	if not a.get("feedback") is String or a.feedback.length()>160 or not a.get("aim") is Array or a.aim.size()!=2:return false
	for key in ["score","shots","misses","stage","event_seq","next_id","combo","best_combo","lives","rng"]:
		if not integer(a[key],-1000 if key=="score" and a.kind=="play_pea" else 0,4294967295):return false
	for v in a.aim:
		if not finite(v,0,480):return false
	if not a.get("color") in [0,1,2,3] or not a.get("next") in [0,1,2,3] or not a.get("shot") is Dictionary:return false
	if not a.shot.is_empty():
		for key in ["x","y","vx","vy"]:
			if not finite(a.shot.get(key),-1000,1000):return false
		if not a.shot.get("color") in [0,1,2,3]:return false
	if not a.get("events") is Array or a.events.size()>24:return false
	var previous=0
	for e in a.events:
		if not e is Dictionary or not finite(e.get("seq"),previous+1,a.event_seq) or not e.get("kind") in ["stage","clear","finish","score","pop","fall","chain","attach","shoot","swap","bounce","descend","miss","launch","catch","hurt","brick","paddle","shield","power","target","jackpot","bumper","flipper"]:return false
		previous=e.seq
		if not finite(e.get("x"),-500,1000) or not finite(e.get("y"),-500,1000) or not finite(e.get("value"),-1 if a.kind=="play_pea" and e.kind=="score" else 0,10000) or not e.get("color") in [0,1,2,3] or not e.get("balls") is Array or e.balls.size()>100:return false
		for b in e.balls:
			if not b is Dictionary or not finite(b.get("x"),-500,1000) or not finite(b.get("y"),-500,1000) or not b.get("color") in [0,1,2,3]:return false
	if a.kind=="play_bubble":
		if not a.get("grid") is Array or a.grid.size()>100:return false
		var cells=[]
		var ids=[]
		for b in a.grid:
			if not b is Dictionary or not integer(b.get("id"),1,a.next_id-1) or not integer(b.get("row"),0,8) or not integer(b.get("col"),0,10) or not b.get("color") in [0,1,2,3] or [b.row,b.col] in cells or b.id in ids:return false
			cells.append([b.row,b.col])
			ids.append(b.id)
	elif a.kind=="play_marble":
		if not a.get("chain") is Array or a.chain.size()>80 or not a.get("chain_ids") is Array or a.chain_ids.size()!=a.chain.size() or not finite(a.get("progress"),0,path_length()):return false
		for c in a.chain:
			if not c in [0,1,2,3]:return false
		var ids=[]
		for n in a.chain_ids:
			if not finite(n,1,a.next_id-1) or n in ids:return false
			ids.append(n)
	elif a.kind=="play_pea":
		if not finite(a.get("frenzy_for",0.0),0,SEED_FRENZY_DURATION) or a.elapsed>a.duration or not a.color in [0,1]:return false
		if not finite(a.get("pet_x"),54,426) or not a.get("seeds") is Array or a.seeds.size()>(32 if a.get("frenzy_for",0.0)>0 else 8) or not finite(a.get("spawn_in"),-1,1) or not finite(a.get("streak"),0,1000) or not finite(a.get("catches"),0,1000) or not finite(a.get("spawn"),0,1000):return false
		for s in a.seeds:
			if not s is Dictionary or not finite(s.get("id"),1,a.next_id-1) or not finite(s.get("x"),0,480) or not finite(s.get("y"),0,340) or not finite(s.get("vx"),-100,100) or not s.get("kind") in [0,1,2]:return false
	else:
		for key in ["ball","velocity"]:
			if not a.get(key) is Array or a[key].size()!=2:return false
			var limit := PINBALL_MAX_SPEED + 1.0 if key == "velocity" and a.kind == "play_pinball" else 500.0
			for v in a[key]:
				if not finite(v,-limit,limit):return false
		if a.kind=="play_ball":
			if not finite(a.get("pet_x"),54,426) or not finite(a.get("wide_for"),0,12) or not finite(a.get("slow_for"),0,10) or not a.get("shield") in [0,1] or not a.get("bricks") is Array or a.bricks.size()>24 or not a.get("powerups") is Array or a.powerups.size()>24:return false
			for b in a.bricks:
				if not b is Dictionary or not finite(b.get("id"),1,a.next_id-1) or not finite(b.get("x"),30,450) or not finite(b.get("y"),70,180) or not finite(b.get("hp"),0,3) or not finite(b.get("max_hp"),1,3) or b.hp>b.max_hp or not b.get("color") in [0,1,2,3]:return false
			for p in a.powerups:
				if not p is Dictionary or not finite(p.get("id"),1,a.next_id-1) or not finite(p.get("x"),20,460) or not finite(p.get("y"),0,340) or not p.get("kind") in [0,1,2]:return false
		else:
			if not a.get("targets") is Array or a.targets.size()!=4 or not a.get("multiplier") in [1,2,3] or not finite(a.get("save_for"),0,3) or not finite(a.get("flipper"),0,.2) or not finite(a.get("left_for"),0,.2) or not finite(a.get("right_for"),0,.2) or not a.get("bumper_cd") is Array or a.bumper_cd.size()!=3:return false
			for spec in [["flipper_angles",-.4,.32],["flipper_speeds",-15.0,15.0]]:
				if not a.has(spec[0]):continue
				if not a[spec[0]] is Array or a[spec[0]].size()!=2:return false
				for value in a[spec[0]]:
					if not finite(value,spec[1],spec[2]):return false
			for target in a.targets:
				if not target is bool:return false
			for cd in a.bumper_cd:
				if not finite(cd,0,.2):return false
	return true
