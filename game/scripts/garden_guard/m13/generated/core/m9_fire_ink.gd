extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m9_fire_ink.gd
## M9 only. One original atlas for flame, hot carrot, sparks and soft light; geometry and time
## come from the actual field. Never changes combat, creates units, or draws a HUD label.
const ATLAS := "res://tests/m9_fire/fire_atlas.svg"
static var texture:Texture2D
static var attempted:=false

static func sheet()->Texture2D:
	if texture!=null or attempted:return texture
	attempted=true
	# Isolated checkout also works before the editor builds an import cache.
	if ResourceLoader.exists(ATLAS):texture=ResourceLoader.load(ATLAS) as Texture2D
	if texture==null:
		var im:=Image.new()
		if im.load_svg_from_string(FileAccess.get_file_as_string(ATLAS))==OK:
			texture=ImageTexture.create_from_image(im)
	if texture==null:push_error("M9 fire atlas failed to load: "+ATLAS)
	return texture

static func tile(c:CanvasItem,index:int,row:int,at:Vector2,size:Vector2,alpha:float=1.,angle:float=0.,anchor:Vector2=Vector2(.5,.5))->void:
	if alpha<=.002 or sheet()==null:return
	var src:=Rect2(index*64,row*64,64,64)
	var tint:=Color(1,1,1,clampf(alpha,0,1))
	if is_zero_approx(angle):
		c.draw_texture_rect_region(texture,Rect2(at-size*anchor,size),src,tint,false,true);return
	c.draw_set_transform(at,angle)
	c.draw_texture_rect_region(texture,Rect2(-size*anchor,size),src,tint,false,true)
	c.draw_set_transform(Vector2.ZERO)

static func flame(c:CanvasItem,p:Vector2,h:float,w:float,age:float,seed:int,fork:bool,alpha:float,tilt:float=0.)->void:
	var phase:=posmod(floori(age*1.18)+seed,8)
	tile(c,phase,int(fork),p,Vector2(w,h),alpha,tilt,Vector2(.5,.86))

static func trail_pos(a:Vector2,b:Vector2,t:float,calm:bool)->Vector2:
	var lift:=clampf(a.distance_to(b)*.28,15.,52.)*(.62 if calm else 1.)
	return a.lerp(b,t)-Vector2(0,4.*lift*t*(1.-t))

static func flight(c:CanvasItem,a:Vector2,b:Vector2,t:float,calm:bool,seed:int)->void:
	var p:=trail_pos(a,b,t,calm)
	var dir:=(trail_pos(a,b,minf(1,t+.025),calm)-trail_pos(a,b,maxf(0,t-.025),calm)).normalized()
	var phi:=dir.angle()
	var plume:=PackedVector2Array()
	for i in 7:
		var v:=maxf(0.,t-float(6-i)*.035)
		plume.append(trail_pos(a,b,v,calm))
	if plume[0].distance_squared_to(plume[-1])>.5:
		c.draw_polyline(plume,Color(.84,.22,.10,.46),7.,true)
		c.draw_polyline(plume,Color(1.,.66,.18,.90),3.,true)
	# Two curls of flame peel off behind the root as the vegetable itself tumbles.
	var rot:=phi-PI*.5
	flame(c,p-dir*7.,15.,14.,t*15,seed,false,.98,rot)
	flame(c,plume[2],9.,10.,t*13,seed+3,true,.77,rot+.13)
	tile(c,0,2,p,Vector2(31.,31.),1.,a.direction_to(b).angle()+t*TAU*(.5 if calm else 1.20))
	if not calm:
		for i in 3:
			var off:=maxf(0.,t-(.105+i*.04))
			var sp:=trail_pos(a,b,off,calm)+dir.orthogonal()*sin(t*21.+i*2.37)*(i+1)*1.4
			tile(c,3,2,sp,Vector2(4,6),.82,phi+.8)

static func shadow(c:CanvasItem,fx:Dictionary)->void:
	var t:=clampf(float(fx.age)/float(fx.flight),0,1)
	var dist:=sin(PI*t)
	tile(c,2,2,Vector2(fx.from).lerp(Vector2(fx.to),t),Vector2(18.-3.*dist,6.-dist),.61-.13*dist)

static func ground(c:CanvasItem,fx:Dictionary,calm:bool)->void:
	var pts:PackedVector2Array=fx.points
	if pts.size()<2:return
	var seed:int=fx.seed
	var age:=float(fx.age)
	var life:=clampf((26.-age)/4.,0.,1.)
	var emerald:bool=fx.route=="claude_trap"
	var fold:bool=fx.route=="claude_fold"
	var ignition:=clampf((age+1.)/3.,0.,1.)
	var opacity:=life*(.65+.35*ignition)
	var full_length:=pts.size()-1
	if fold:
		# Let the flame front run backward from the true impact, never across bends.
		# The second committed pulse ignites its new upstream leg in three short beats.
		var first:=clampf((age+1.)/6.,0.,1.)
		var head:=maxf(0.,float(fx.origin_fraction)*(1.-first))
		if fx.tier>=2 and age>=20.:head=maxf(head,28./float(fx.span)*(1.-clampf((age-19.)/4.,0.,1.)))
		var initial_idx:=clampi(roundi(head*full_length),0,full_length-1)
		if initial_idx>0:pts=pts.slice(initial_idx)
	var length:=pts.size()-1
	# Make the bed readable from the exposed roadside, not on top of actors.
	# The warm footprint is transverse art only. Neither its width nor its
	# animation participates in the original lane/arclength damage test.
	c.draw_polyline(pts,Color(.45,.24,.14,.19*opacity),33.,true)
	c.draw_polyline(pts,Color(.45,.24,.14,.43*opacity),23.,true)
	c.draw_polyline(pts,Color(.76,.32,.09,.54*opacity),14.,true)
	c.draw_polyline(pts,Color(1.,.65,.16,.72*opacity),6.,true)
	var clock:=age*.53 if calm else age
	for i in pts.size():
		var ratio:=float(i)/float(length)
		var rim:=.67+.33*sin(PI*ratio)
		var side:=(pts[mini(i+1,length)]-pts[maxi(0,i-1)]).normalized().orthogonal()
		var variation:=sin(float(seed%73)*.23+i*2.39)
		var p:=pts[i]+side*(1.3*variation)
		if i%2==0:
			# Rose-gold tint fades to transparency at the edges; never a hard
			# ellipse stamped across the verge. Adjacent samples overlap.
			tile(c,1,2,p,Vector2(40.,31.)*rim,opacity*.81)
		# Separate tongues on the exposed sides make the ground burning readable
		# even under a packed column of broad monsters, without an air/actor pass.
		var lh:=.72+.28*sin(clock*.48+seed*.41+i*1.81)
		var rh:=.76+.24*sin(clock*.39+seed*.63+i*2.13+2.6)
		var edge:=12.7*rim
		flame(c,p+side*edge,20.*rim*lh,20.3*rim,clock+2.,i*3+seed,true,opacity)
		flame(c,p-side*edge,17.5*rim*rh,22.1*rim,clock,seed+i*7,false,opacity)
		if i%2==0:
			var h:=(27. if i%4==0 else 20.)*rim*(.8+.2*variation)*(1.07 if emerald else 1.)
			if fold and fx.tier>=2 and age>=20. and i<3:h*=1.28
			flame(c,p,h,25.*rim,clock,i*5+seed,i%4==2,opacity)
		if not calm and (i+seed)%4==1:
			var rise:=fposmod(clock*.113+i*.372+seed*.177,1.)
			tile(c,3,2,p+side*7.+Vector2(3.*sin(rise*PI),-6.-12.*rise),Vector2(3.,5.),opacity*(1.-rise))
	if age<5.:
		# Real impact point, not the midpoint of an upstream-extended furrow.
		burst(c,fx.point,age/5.,calm)
	if fold and fx.tier>=2 and age>=20. and age<=24.:
		var v:=int(round((1.-(age-20.)/5.)*mini(3,length)))
		tile(c,1,2,pts[v],Vector2(42.,26.),.8)
		flame(c,pts[v],22.,22.,clock,17,true,life)

static func burst(c:CanvasItem,b:Vector2,t:float,calm:bool)->void:
	var u:=clampf(t,0.,1.)
	var opacity:=1.-u
	tile(c,1,2,b,Vector2(34.+35.*u,19.+18.*u),opacity)
	tile(c,1,2,b,Vector2(20.+17.*u,12.+10.*u),opacity*.9)
	var count:=5 if calm else 8
	for i in count:
		var theta:=TAU*i/count+.23
		var dir:=Vector2(cos(theta),.48*sin(theta))
		var p:=b+dir*(9.+18.*u)
		flame(c,p,10.+(1.-u)*(11.+4.*(i%3)),17.5,8.*u,i*2,true,opacity,dir.x*.42)
		if not calm and i%2==0:
			tile(c,3,2,b+dir*(7.+20.*u)-Vector2(0,3.*sin(u*PI)),Vector2(3.,6.),opacity,dir.angle()+.7)

static func foot(c:CanvasItem,b:Vector2,t:float,calm:bool)->void:
	# Only a realized damage event paints contact. The fight remains visible above the fire.
	var alpha:=1.-t
	for sign_ in [-1.,1.]:
		var p:=b+Vector2(sign_*(4.+3.*t),-1.-(1. if calm else 4.)*t)
		tile(c,3,2,p,Vector2(3.8,6.8),alpha,sign_*.48)

static func ember(c:CanvasItem,fx:Dictionary,calm:bool)->void:
	var p:Vector2=fx.points[0]+Vector2(4.,-1.)
	flame(c,p,8.6,7.,0. if calm else fx.age,fx.seed,true,.87,-.22)

static func ember_arc(a:Vector2,b:Vector2,t:float,calm:bool)->Vector2:
	var axis:=a.direction_to(b)
	var side:=axis.orthogonal() if axis.length_squared()>.1 else Vector2.RIGHT
	# For a horizontal road, arc toward the feet/front; for a vertical road,
	# arc to the side of the target. The spark remains local and never paints
	# a new firefield over the heads. Start and end stay at the actual receipts.
	if absf(side.x)<.45:
		if side.y<0:side=-side
	elif side.x<0:side=-side
	var bow:float=(14. if calm else 23.)*sin(PI*t)
	return a.lerp(b,t)+side*bow

static func relay(c:CanvasItem,a:Vector2,b:Vector2,t:float,calm:bool)->void:
	var p:=ember_arc(a,b,t,calm)
	var trail:=PackedVector2Array()
	for i in 7:trail.append(ember_arc(a,b,maxf(0.,t-(6.-float(i))*.042),calm))
	var prev:=trail[5]
	var fade:=1.-.3*t
	if trail[0].distance_squared_to(p)>.4:
		c.draw_polyline(trail,Color(.74,.26,.12,.73*fade),4.2,true)
		c.draw_polyline(trail,Color(1.,.73,.24,.96*fade),2.1,true)
		c.draw_polyline(trail.slice(3),Color(1.,.94,.69,.98*fade),.85,true)
	tile(c,3,2,p,Vector2(13.,16.)*(1.-.15*t),fade,(p-prev).angle()+.82)
	if not calm:
		tile(c,3,2,trail[2],Vector2(5.,7.),.78*fade,.5)
		tile(c,3,2,trail[0]+Vector2(1.,2.),Vector2(3.,4.),.55*fade,-.12)

