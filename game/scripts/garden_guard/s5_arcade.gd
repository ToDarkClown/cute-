extends RefCounted
const Limits := preload("res://scripts/garden_guard/s5_arcade_limits.gd")
const Deluxe=preload("res://scripts/garden_guard/s5_arcade_deluxe.gd")
const SeedCatalog=preload("res://scripts/garden_guard/s5_seed_catalog.gd")
const Slots=preload("res://scripts/garden_guard/s5_slot_rules.gd")
## Independent rules for the three aiming/physics games. No rewards in rendering.
const KINDS=["play_bubble","play_marble","play_pinball"]
const NAMES={"play_pea":"接种子","play_ball":"弹球消砖","play_bubble":"田园泡泡龙","play_marble":"连珠小径","play_pinball":"花园弹珠台"}
const GOALS={"play_pea":SeedCatalog.COIN_GOALS,"play_ball":[30,60],"play_bubble":[90,180],"play_marble":[90,180],"play_pinball":[50,150]}
const PATH=[Vector2(35,85),Vector2(435,85),Vector2(435,155),Vector2(55,155),Vector2(55,225),Vector2(390,225)]
static func reward_rank(kind: String, score: int) -> int:
	var rank := 0
	for threshold in GOALS[kind]:
		rank += int(score >= threshold)
	return rank

static func new_game(kind: String,seed_value: int,easy: bool,starting_stage: int = 1, world_seed: int = 0) -> Dictionary:
	return Deluxe.new_game(kind,seed_value,easy,starting_stage,true,world_seed)
static func is_modern(a: Dictionary) -> bool:return a.get("version")==4 or a.get("kind") in KINDS
static func legacy_new_game(kind: String,seed_value: int,easy: bool) -> Dictionary:
	var a={"version":3,"kind":kind,"elapsed":0.0,"duration":0.0,"score":0,"paused":false,"easy":easy,"rng":seed_value,"aim":[240.0,90.0],"shot":{},"color":0,"next":1,"cooldown":0.0,"feedback":"","feedback_for":0.0,"ended":false,"won":false,"shots":0,"misses":0}
	if kind=="play_bubble":
		a.grid=[]
		for row in range(4):
			for col in range(11):a.grid.append({"row":row,"col":col,"color":int(col/2+row)%4})
	elif kind=="play_marble":
		a.chain=[];a.progress=540.0
		for i in range(18):a.chain.append(int(i/2)%4)
	else:a.ball=[390.0,285.0];a.velocity=[-110.0,-240.0];a.lives=3;a.flipper=0.0;a.left_for=0.0;a.right_for=0.0;a.bumper_cd=[0.0,0.0,0.0];a.color=0
	return a
static func random_color(a: Dictionary,colors: Array) -> int:
	if colors.is_empty():return 0
	var x=int(a.rng);x=((x^(x<<13))^(x>>17))&0xffffffff;a.rng=(x^(x<<5))&0xffffffff
	return colors[a.rng%colors.size()]
static func colors(a: Dictionary) -> Array:
	var result=[]
	for color in a.chain if a.kind=="play_marble" else a.grid.map(func(b):return b.color):
		if not color in result:result.append(color)
	return result
static func feedback(a: Dictionary,message: String) -> void:a.feedback=message;a.feedback_for=.8
static func input(a: Dictionary,p: Vector2,fire: bool=false,swap: bool=false) -> bool:
	if a.get("version")==4:return Deluxe.input(a,p,fire,swap)
	if a.paused or a.ended:return false
	a.aim=[clampf(p.x,20,460),clampf(p.y,55,318)]
	if swap:var c=a.color;a.color=a.next;a.next=c;return true
	if not fire:return true
	if a.kind=="play_pinball":
		a.flipper=.2
		if p.x<=240:a.left_for=.2
		if p.x>=240:a.right_for=.2
		return true
	if not a.shot.is_empty() or a.cooldown>0:return false
	var origin=Vector2(240,330);var direction=(Vector2(a.aim[0],a.aim[1])-origin).normalized()
	if direction.y>-.15:direction=Vector2(direction.x,-.15).normalized()
	a.shot={"x":origin.x,"y":origin.y,"vx":direction.x*460,"vy":direction.y*460,"color":a.color};a.shots+=1
	a.color=a.next;a.next=random_color(a,colors(a));a.cooldown=.15;return true
static func bubble_position(b: Dictionary) -> Vector2:return Vector2(39+b.col*36+(18 if b.row%2 else 0),84+b.row*31)
static func bubble_neighbours(a: Dictionary,index: int,same: bool) -> Array:
	var result=[];var b=a.grid[index];var p=bubble_position(b)
	for i in range(a.grid.size()):
		if i!=index and (not same or a.grid[i].color==b.color) and bubble_position(a.grid[i]).distance_squared_to(p)<38*38:result.append(i)
	return result
static func component(a: Dictionary,start: Array,same: bool) -> Array:
	var seen=start.duplicate();var cursor=0
	while cursor<seen.size():
		for next in bubble_neighbours(a,seen[cursor],same):
			if not next in seen:seen.append(next)
		cursor+=1
	return seen
static func attach_bubble(a: Dictionary,p: Vector2,color: int) -> void:
	if a.get("version")==4:Deluxe.attach_bubble(a,p,color);return
	var best={};var distance=INF
	for row in range(8):
		for col in range(11):
			var b={"row":row,"col":col,"color":color}
			if a.grid.any(func(item):return item.row==row and item.col==col):continue
			var q=bubble_position(b);var anchored=row==0 or a.grid.any(func(item):return bubble_position(item).distance_to(q)<38)
			if anchored and p.distance_squared_to(q)<distance:distance=p.distance_squared_to(q);best=b
	if best.is_empty():a.ended=true;return
	a.grid.append(best);var matched=component(a,[a.grid.size()-1],true)
	if matched.size()>=3:
		matched.sort();matched.reverse()
		for index in matched:a.grid.remove_at(index)
		var roots=[]
		for i in range(a.grid.size()):
			if a.grid[i].row==0:roots.append(i)
		var connected=component(a,roots,false);var dropped=0
		for i in range(a.grid.size()-1,-1,-1):
			if not i in connected:a.grid.remove_at(i);dropped+=1
		var points=matched.size()*10+dropped*20;a.score=mini(Limits.SCORE,a.score+points);a.misses=0;feedback(a,"+%d · 消除%d  掉落%d" % [points,matched.size(),dropped])
	else:
		a.misses+=1;feedback(a,"连上3个同色即可消除")
		if a.misses>=4:
			for b in a.grid:b.row+=1
			for col in range(11):a.grid.append({"row":0,"col":col,"color":random_color(a,[0,1,2,3])})
			a.misses=0
	if a.grid.is_empty():a.ended=true;a.won=true;feedback(a,"清空啦！")
	elif a.grid.any(func(b):return b.row>=7):a.ended=true;feedback(a,"泡泡到达警戒线")
	var active=colors(a)
	if not a.color in active:a.color=random_color(a,active)
	if not a.next in active:a.next=random_color(a,active)
static func path_length() -> float:
	var result=0.0
	for i in range(1,PATH.size()):result+=PATH[i-1].distance_to(PATH[i])
	return result
static func path_point(distance: float) -> Vector2:
	var left=maxf(0,distance)
	for i in range(1,PATH.size()):
		var length=PATH[i-1].distance_to(PATH[i])
		if left<=length:return PATH[i-1].lerp(PATH[i],left/length)
		left-=length
	return PATH[-1]
static func insert_marble(a: Dictionary,index: int,color: int) -> void:
	if a.get("version")==4:Deluxe.insert_marble(a,index,color);return
	index=clampi(index,0,a.chain.size());a.chain.insert(index,color)
	var center=index;var total=0
	while center>=0 and center<a.chain.size():
		var lo=center;var hi=center
		while lo>0 and a.chain[lo-1]==a.chain[center]:lo-=1
		while hi+1<a.chain.size() and a.chain[hi+1]==a.chain[center]:hi+=1
		if hi-lo+1<3:break
		var removed=hi-lo+1
		for i in range(removed):a.chain.remove_at(lo)
		total+=removed;a.progress=maxf(0,a.progress-removed*30)
		if lo>0 and lo<a.chain.size() and a.chain[lo-1]==a.chain[lo]:center=lo
		else:break
	if total>0:a.score=mini(Limits.SCORE,a.score+total*10);feedback(a,"+%d · 连珠消除" % (total*10))
	else:feedback(a,"插入完成 · 凑齐3个同色")
	if a.chain.is_empty():a.ended=true;a.won=true;feedback(a,"小径清空啦！")
	var active=colors(a)
	if not a.color in active:a.color=random_color(a,active)
	if not a.next in active:a.next=random_color(a,active)
static func tick(a: Dictionary,dt: float) -> void:
	if a.get("version")==4:Deluxe.tick(a,dt);return
	if a.paused or a.ended:return
	var remaining := maxf(0.0, dt)
	while remaining>0:
		var step=minf(remaining,1.0/120);remaining-=step;Limits.advance(a,step);a.feedback_for=maxf(0,a.feedback_for-step);a.cooldown=maxf(0,a.cooldown-step)
		if a.kind=="play_pinball":pinball_step(a,step)
		else:
			if a.kind=="play_marble":
				a.progress+=(6 if a.easy else 9)*step
				if a.progress>=path_length():a.ended=true;feedback(a,"珠链到达终点")
			if not a.shot.is_empty():
				var s=a.shot;s.x+=s.vx*step;s.y+=s.vy*step
				if s.x<23 or s.x>457:s.x=clampf(s.x,23,457);s.vx=-s.vx
				if a.kind=="play_bubble":
					if s.y<=84 or a.grid.any(func(b):return bubble_position(b).distance_to(Vector2(s.x,s.y))<33):attach_bubble(a,Vector2(s.x,s.y),s.color);a.shot={}
				else:
					for i in range(a.chain.size()):
						var p=path_point(a.progress-i*30)
						if Vector2(s.x,s.y).distance_to(p)<28:
							var forward=path_point(a.progress-i*30+2)-p;var offset=Vector2(s.x,s.y)-p
							insert_marble(a,i if offset.dot(forward)>0 else i+1,s.color);a.shot={};break
					if not a.shot.is_empty() and s.y<45:a.shot={}
		if a.ended:break
static func pinball_step(a: Dictionary,step: float) -> void:
	a.flipper=maxf(0,a.flipper-step);a.left_for=maxf(0,a.left_for-step);a.right_for=maxf(0,a.right_for-step)
	var p=Vector2(a.ball[0],a.ball[1]);var v=Vector2(a.velocity[0],a.velocity[1]);var old=p;v.y+=(220 if a.easy else 260)*step;p+=v*step
	if a.easy and p.y>285:
		if p.x<240:a.left_for=maxf(a.left_for,.1)
		else:a.right_for=maxf(a.right_for,.1)
	if p.x<32 or p.x>448:p.x=clampf(p.x,32,448);v.x=-v.x
	if p.y<63:p.y=63;v.y=absf(v.y)
	var centers=[Vector2(155,135),Vector2(325,135),Vector2(240,205)]
	for i in range(3):
		a.bumper_cd[i]=maxf(0,a.bumper_cd[i]-step)
		var delta=p-centers[i]
		if delta.length()<30:
			var normal=delta.normalized() if delta.length()>.01 else Vector2.UP;p=centers[i]+normal*30;v=v.bounce(normal).normalized()*300
			if a.bumper_cd[i]<=0:a.score=mini(Limits.SCORE,a.score+10);a.bumper_cd[i]=.15;feedback(a,"+10 · 弹跳！")
	# Slingshots guide the ball towards the flippers. The center gap drains it.
	if p.y>270 and p.x<140 and v.x<0:v.x=absf(v.x)+20
	if p.y>270 and p.x>340 and v.x>0:v.x=-absf(v.x)-20
	if v.y>0 and old.y<=310 and p.y>=310:
		if (p.x>=120 and p.x<=220) or (p.x>=260 and p.x<=360):
			if (a.left_for>0 if p.x<240 else a.right_for>0):p.y=307;v=Vector2(160 if p.x<240 else -160,-365);feedback(a,"挡板击球")
			else:v.y=-absf(v.y)*.55;v.x+=(45 if p.x<240 else -45)
	if p.y>355:
		a.lives-=1;p=Vector2(400,290);v=Vector2(-140,-290);feedback(a,"落球 · 剩%d次" % a.lives)
		if a.lives<=0:a.ended=true
	a.ball=[p.x,p.y];a.velocity=[clampf(v.x,-440,440),clampf(v.y,-440,440)]
static func valid(a: Dictionary) -> bool:
	if a.get("version")==4:return Deluxe.valid(a)
	if not a.get("kind") in KINDS or a.get("version")!=3:return false
	for key in ["elapsed","duration","score","paused","easy","rng","aim","shot","color","next","cooldown","feedback","feedback_for","ended","won","shots","misses"]:
		if not a.has(key):return false
	for key in ["elapsed","score","rng","cooldown","feedback_for","shots","misses"]:
		if not (a.get(key) is float or a.get(key) is int) or not is_finite(a[key]) or a[key]<0:return false
	if a.elapsed>Limits.ELAPSED or (a.duration!=0 and a.duration!=60) or a.score>Limits.SCORE or a.shots>Limits.COUNTER or a.misses>4 or not a.get("feedback") is String:return false
	for key in ["paused","easy","ended","won"]:
		if not a.get(key) is bool:return false
	if not a.get("aim") is Array or a.aim.size()!=2 or not a.get("shot") is Dictionary:return false
	for v in a.aim:
		if not (v is int or v is float) or not is_finite(v) or v<0 or v>480:return false
	if not a.color in [0,1,2,3] or not a.next in [0,1,2,3]:return false
	if not a.shot.is_empty():
		for key in ["x","y","vx","vy"]:
			if not (a.shot.get(key) is float or a.shot.get(key) is int) or not is_finite(a.shot[key]) or absf(a.shot[key])>1000:return false
		if not a.shot.get("color") in [0,1,2,3]:return false
	if a.kind=="play_bubble":
		if not a.get("grid") is Array or a.grid.size()>100:return false
		var cells=[]
		for b in a.grid:
			if not b is Dictionary or not b.get("row") is int or not b.get("col") is int or b.row<0 or b.row>8 or b.col<0 or b.col>10 or not b.get("color") in [0,1,2,3] or [b.row,b.col] in cells:return false
			cells.append([b.row,b.col])
	elif a.kind=="play_marble":
		if not a.get("chain") is Array or a.chain.size()>100 or not (a.get("progress") is float or a.get("progress") is int) or not is_finite(a.progress) or a.progress<0 or a.progress>path_length()+2:return false
		for color in a.chain:
			if not color in [0,1,2,3]:return false
	else:
		if not a.get("lives") in [0,1,2,3] or not (a.get("flipper") is float or a.get("flipper") is int) or a.flipper<0 or a.flipper>.3 or not a.get("bumper_cd") is Array or a.bumper_cd.size()!=3:return false
		for key in ["ball","velocity"]:
			if not a.get(key) is Array or a[key].size()!=2:return false
			for v in a[key]:
				if not (v is int or v is float) or not is_finite(v) or absf(v)>500:return false
		for v in a.bumper_cd:
			if not (v is int or v is float) or not is_finite(v) or v<0 or v>.2:return false
		for key in ["left_for","right_for"]:
			if not (a.get(key) is int or a.get(key) is float) or not is_finite(a[key]) or a[key]<0 or a[key]>.2:return false
	return true
