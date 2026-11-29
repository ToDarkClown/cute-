extends RefCounted
const Limits := preload("res://scripts/garden_guard/s5_arcade_limits.gd")
## Version 4 arcade transactions. Presentation consumes numbered events only.
const KINDS=["play_pea","play_ball","play_bubble","play_marble","play_pinball"]
const PATH=[Vector2(35,85),Vector2(435,85),Vector2(435,155),Vector2(55,155),Vector2(55,225),Vector2(390,225)]
const Pinball = preload("res://scripts/garden_guard/s5_pinball.gd")
const Breakout = preload("res://scripts/garden_guard/breakout_rules.gd")
const Bubble = preload("res://scripts/garden_guard/s5_bubble_rules.gd")
const Marble = preload("res://scripts/garden_guard/s5_marble.gd")
const Seed = preload("res://scripts/garden_guard/s5_seed_rules.gd")
const SeedCatalog = preload("res://scripts/garden_guard/s5_seed_catalog.gd")
const OLD_SERVE_DURATION := .73
static func emit(a: Dictionary,kind: String,p: Vector2=Vector2.ZERO,color: int=0,value: int=0,balls: Array=[]) -> void:
	a.event_seq+=1;a.events.append({"seq":a.event_seq,"kind":kind,"x":p.x,"y":p.y,"color":color,"value":value,"balls":balls});a.events=a.events.slice(-24)
static func random(a: Dictionary,n: int) -> int:
	var x=int(a.rng);x=((x^(x<<13))^(x>>17))&0xffffffff;a.rng=(x^(x<<5))&0xffffffff;return a.rng%maxi(1,n)
static func new_game(kind: String,seed_value: int,easy: bool,starting_stage: int = 1, modern_bubble: bool = true, world_seed: int = 0) -> Dictionary:
	var a={"version":4,"kind":kind,"elapsed":0.0,"duration":SeedCatalog.DURATION if kind == "play_pea" else 0.0,"score":0,"paused":false,"easy":easy,"rng":seed_value,"aim":[240.0,90.0],"shot":{},"color":0,"next":1,"cooldown":0.0,"feedback":"","feedback_for":0.0,"ended":false,"won":false,"shots":0,"misses":0,"stage":1,"ready_for":1.5,"stage_wait":0.0,"end_for":0.0,"event_seq":0,"events":[],"next_id":1,"combo":0,"best_combo":0,"lives":3,"await_launch":false}
	if kind in ["play_bubble", "play_marble", "play_ball"]:
		a.cleared_count = 0
	if kind=="play_bubble":
		# 泡泡龙 is an endless ladder too: five handcrafted boards, then generated
		# ones forever. `starting_stage` is the development entry point.
		a.stage = clampi(starting_stage, 1, Bubble.MAX_STAGE)
		if modern_bubble: Bubble.start(a, world_seed)
		else: bubble_board(a)
	elif kind=="play_marble":
		a.chain=[];a.chain_ids=[];a.progress=0.0;a.world_seed=world_seed;a.level=1
		Marble.start(a,starting_stage)
	elif kind=="play_pinball":
		Pinball.prepare(a)
	elif kind=="play_ball":
		# Endless ladder: five handcrafted boards, then generated ones forever.
		a.stage = clampi(starting_stage, 1, Breakout.Data.MAX_STAGE)
		a.level_seed = int(seed_value)
		Breakout.prepare(a)
	else:
		a.lives=5
		Seed.start(a)
	emit(a,"stage",Vector2(240,180),0,a.stage);return a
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
	Marble.board(a)
static func brick_board(a: Dictionary) -> void:
	a.bricks=[]
	a.powerups=[]
	for row in range(4):
		for col in range(6):
			if a.stage%3==2 and row in [1,2] and col in [2,3]:continue
			var hp=mini(3,1+int(a.stage/2)) if row<2 else 1
			a.bricks.append({"id":id(a),"x":37+col*68,"y":79+row*25,"hp":hp,"max_hp":hp,"color":(row+a.stage-1)%4})
static func active_colors(a: Dictionary) -> Array:
	if a.kind=="play_marble" and a.has("marble"):
		return Marble.active_colors(a)
	var result=[]
	for color in a.chain if a.kind=="play_marble" else a.grid.map(func(b):return b.color):
		if not color in result:result.append(color)
	return result if not result.is_empty() else [0,1,2,3]
static func feedback(a: Dictionary,text: String) -> void:a.feedback=text;a.feedback_for=1.25
static func add_score(a: Dictionary,points: int,p: Vector2) -> void:
	a.score=mini(Limits.SCORE,a.score+points);emit(a,"score",p,0,points)
static func launch(a: Dictionary) -> bool:
	if a.paused or a.ended or a.ready_for>0 or a.kind not in ["play_ball", "play_pinball"]:return false
	if a.kind == "play_ball" and a.has("breakout"):
		return Breakout.launch(a)
	if a.kind == "play_pinball":
		Pinball.prepare(a)
		if not a.await_launch:return false
		Pinball.launch(a)
		return true
	if not a.await_launch:return false
	a.await_launch=false
	a.ball=[a.pet_x,296.0];a.velocity=[125.0,-225.0]
	emit(a,"launch",Vector2(a.ball[0],a.ball[1]));return true
static func input(a: Dictionary,p: Vector2,fire: bool=false,swap: bool=false) -> bool:
	if a.kind == "play_pea": return Seed.input(a, p, fire, swap)
	if a.has("bubble"): return Bubble.input(a, p, fire, swap)
	if a.has("marble"): return Marble.input(a, p, fire, swap)
	if a.paused or a.ended:return false
	if a.kind == "play_ball" and a.has("breakout"):
		Breakout.move(a, p.x)
		return Breakout.launch(a) if fire else true
	if a.kind in ["play_pea","play_ball"]:
		a.pet_x=clampf(p.x,54,426)
		if a.kind=="play_ball" and fire:return launch(a)
		if a.kind=="play_pea" and fire:a.color=1-int(a.color)
		return true
	a.aim=[clampf(p.x,20,460),clampf(p.y,60,314)]
	if a.kind=="play_pinball":
		Pinball.prepare(a)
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
	if not a.has("marble"):return
	Marble.insert(a, index, color)
static func tick(a: Dictionary,dt: float) -> void:
	if a.kind == "play_pea":
		Seed.tick(a, dt)
		return
	if a.has("bubble"):
		Bubble.tick(a, dt)
		return
	if a.has("marble"):
		Marble.tick(a, dt)
		return
	if a.kind == "play_ball" and a.has("breakout"):
		Breakout.tick(a, dt)
		return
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
	if a.kind == "play_pinball":
		Pinball.prepare(a)
		Pinball.tick(a, maxf(0.0, dt))
		if a.lives <= 0:
			end(a)
		return
	if a.await_launch:return
	var remaining=maxf(0,dt)
	while remaining>0 and not a.ended and a.stage_wait<=0 and not a.await_launch:
		var step=minf(remaining,1.0/120);remaining-=step;Limits.advance(a,step);a.cooldown=maxf(0,a.cooldown-step);a.feedback_for=maxf(0,a.feedback_for-step)
		match a.kind:
			"play_pea":seed_step(a,step)
			"play_ball":brick_step(a,step)
			_:shoot_step(a,step)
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
	Seed.advance(a, step)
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
static func finite(value: Variant,lo: float,hi: float) -> bool:return (value is int or value is float) and is_finite(value) and value>=lo and value<=hi
static func integer(value: Variant,lo: int,hi: int) -> bool:return finite(value,lo,hi) and value==int(value)
static func valid(a: Dictionary) -> bool:
	if a.get("version")!=4 or not a.get("kind") in KINDS:return false
	var garden_bubble: bool = a.kind == "play_bubble" and a.has("bubble")
	var marble: bool = a.kind == "play_marble" and a.has("marble")
	if a.has("bubble") and not garden_bubble:return false
	if a.has("marble") and not marble:return false
	var allowed_colors: Array = [0,1,2,3]
	if garden_bubble:
		allowed_colors = [0,1,2,3,4,5,Bubble.BOMB,Bubble.RAINBOW]
	elif marble:
		allowed_colors = [0,1,2,3,4,5]
	elif a.kind == "play_pea":
		allowed_colors = [0,1,2,3,4]
	if a.has("serve_time") and (a.kind!="play_pinball" or not finite(a.serve_time,0.0,OLD_SERVE_DURATION)):return false
	for key in ["paused","easy","ended","won","await_launch"]:
		if not a.get(key) is bool:return false
	var endless: bool = a.kind == "play_ball" and a.has("breakout")
	var timed: bool = a.kind == "play_pea"
	# Historical saves may still carry a duration. Only seed rules use it.
	if timed:
		if a.get("duration") != SeedCatalog.DURATION:return false
	elif not finite(a.get("duration"), 0, 330):return false
	var elapsed_limit: float = SeedCatalog.DURATION if timed else Limits.ELAPSED
	var stage_limit: int = Breakout.Data.MAX_STAGE if endless else (4 if marble else (Bubble.MAX_STAGE if garden_bubble else 100))
	for spec in [["elapsed",0,elapsed_limit],["score",-1000 if timed else 0,10000 if timed else Limits.SCORE],["rng",0,4294967295],["shots",0,Limits.COUNTER],["misses",0,Bubble.MISSES_TO_PRESS if garden_bubble else 4],["stage",1,stage_limit],["ready_for",0,3.0 if a.kind=="play_pea" else 1.5],["stage_wait",0,1.15],["end_for",0,1.15 if marble else 1.1],["event_seq",0,Limits.COUNTER],["next_id",1,Limits.COUNTER],["combo",0,Limits.COUNTER],["best_combo",0,Limits.COUNTER],["lives",0,5],["cooldown",0,.3],["feedback_for",0,1.25]]:
		if not finite(a.get(spec[0]),spec[1],spec[2]):return false
	if not a.get("feedback") is String or a.feedback.length()>160 or not a.get("aim") is Array or a.aim.size()!=2:return false
	for key in ["score","shots","misses","stage","event_seq","next_id","combo","best_combo","lives","rng"]:
		if not integer(a[key],-1000 if key=="score" and timed else 0,Limits.COUNTER):return false
	if not integer(a.get("cleared_count", 0), 0, Limits.STAGE):return false
	if marble and (not integer(a.get("level",1),1,Limits.STAGE) or not integer(a.get("wave",a.stage),1,4)):
		return false
	for v in a.aim:
		if not finite(v,0,480):return false
	if not a.get("color") in allowed_colors or not a.get("next") in allowed_colors or not a.get("shot") is Dictionary:return false
	if not garden_bubble and not a.shot.is_empty():
		for key in ["x","y","vx","vy"]:
			if not finite(a.shot.get(key),-1000,1000):return false
		if not a.shot.get("color") in allowed_colors:return false
	if not a.get("events") is Array or a.events.size()>24:return false
	var previous=0
	for e in a.events:
		if not e is Dictionary or not integer(e.get("seq"),previous+1,a.event_seq) or not e.get("kind") in ["stage","clear","finish","score","pop","fall","chain","attach","shoot","swap","bounce","descend","miss","launch","catch","hurt","brick","paddle","shield","power","target","jackpot","bumper","flipper"] + (Pinball.HIT_EVENTS if a.kind == "play_pinball" else Bubble.EVENTS if garden_bubble else Marble.EVENTS if marble else Seed.EVENTS if a.kind == "play_pea" else []):return false
		previous=e.seq
		if not finite(e.get("x"),-500,1000) or not finite(e.get("y"),-500,1000) or not finite(e.get("value"),-10 if a.kind=="play_pea" else 0,Limits.COUNTER if e.kind in ["combo", "chain_bonus", "stage", "level", "level_clear", "clear"] or a.kind == "play_pinball" else Limits.SCORE) or not e.get("color") in allowed_colors + ([Bubble.GOLD] if garden_bubble else []) or not e.get("balls") is Array or e.balls.size()>100:return false
		for b in e.balls:
			if not b is Dictionary or not finite(b.get("x"),-500,1000) or not finite(b.get("y"),-500,1000) or not b.get("color") in allowed_colors:return false
	if garden_bubble:
		return Bubble.valid(a)
	if a.kind=="play_bubble":
		if not a.get("grid") is Array or a.grid.size()>100:return false
		var cells=[]
		var ids=[]
		for b in a.grid:
			if not b is Dictionary or not integer(b.get("id"),1,a.next_id-1) or not integer(b.get("row"),0,8) or not integer(b.get("col"),0,10) or not b.get("color") in [0,1,2,3] or [b.row,b.col] in cells or b.id in ids:return false
			cells.append([b.row,b.col])
			ids.append(b.id)
	elif a.kind=="play_marble":
		return Marble.valid(a)
	elif a.kind=="play_pea":
		return Seed.valid(a)
	elif a.kind == "play_ball" and a.has("breakout"):
		return Breakout.valid(a)
	else:
		for key in ["ball","velocity"]:
			if not a.get(key) is Array or a[key].size()!=2:return false
			var limit := Pinball.MAX_SPEED + 1.0 if key == "velocity" and a.kind == "play_pinball" else 500.0
			for v in a[key]:
				if not finite(v,-limit,limit):return false
		if a.kind=="play_ball":
			if not finite(a.get("pet_x"),54,426) or not finite(a.get("wide_for"),0,12) or not finite(a.get("slow_for"),0,10) or not a.get("shield") in [0,1] or not a.get("bricks") is Array or a.bricks.size()>24 or not a.get("powerups") is Array or a.powerups.size()>24:return false
			for b in a.bricks:
				if not b is Dictionary or not finite(b.get("id"),1,a.next_id-1) or not finite(b.get("x"),30,450) or not finite(b.get("y"),70,180) or not finite(b.get("hp"),0,3) or not finite(b.get("max_hp"),1,3) or b.hp>b.max_hp or not b.get("color") in [0,1,2,3]:return false
			for p in a.powerups:
				if not p is Dictionary or not finite(p.get("id"),1,a.next_id-1) or not finite(p.get("x"),20,460) or not finite(p.get("y"),0,340) or not p.get("kind") in [0,1,2]:return false
		elif a.has("pinball"):
			return Pinball.valid(a)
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
