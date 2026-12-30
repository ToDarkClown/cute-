extends RefCounted
## Runtime presentation only. Never schedules a hit, push, shield or timer in the combat model.
const ATTACKS := ["m16_shoulder","m16_charge_wave","m16_shield_bash","m16_heavy_bash"]
const E0_BATTLE_SCALE := 1.15
static var bank:Dictionary={}
static var switches_read:=false
static var historical:=false
static var isolated_visual:=false
static func active()->bool:
	if not switches_read:
		var args:=OS.get_cmdline_user_args()
		historical="--m12-art-v1" in args
		isolated_visual="--test-user" in args and "--m16r-visual" in args
		switches_read=true
	return not historical and (Engine.get_meta("garden_guard_player",false)==true or isolated_visual)

static func owns(kind:String)->bool:
	return kind in ATTACKS or kind in ["m16_guard_absorb","m16_ally_cover"]

static func sound(kind:String)->AudioStreamWAV:
	if bank.has(kind):return bank[kind]
	# Original short non-musical foley: paw-on-earth / padded shield on wood.
	# Two resonant membranes, a band-limited impact and a gentle tapered release.
	var metal:=kind in ["m16_shield_bash","m16_heavy_bash","m16_guard_absorb","m16_ally_cover"]
	var heavy:=kind in ["m16_charge_wave","m16_heavy_bash"]
	var duration:=.195 if heavy else .116
	if kind=="m16_guard_absorb":duration=.095
	var rate:=24000
	var count:=ceili(duration*rate)
	var data:=PackedByteArray();data.resize(count*2)
	var rng:=RandomNumberGenerator.new();rng.seed=90317
	var lp:=0.;var phase:=0.
	for i:int in count:
		var t:=float(i)/rate
		lp=lerpf(lp,rng.randf_range(-1.,1.),.34 if metal else .16)
		phase+=TAU*(74.+61.*exp(-37.*t) if heavy else 122.+85.*exp(-42.*t))/rate
		var sample:=.38*sin(phase)*exp(-19.*t)+.17*sin(phase*1.63)*exp(-30.*t)+.36*lp*exp(-61.*t)
		if metal:sample+=.15*sin(TAU*747.*t)*exp(-43.*t)+.09*sin(TAU*1315.*t)*exp(-53.*t)
		if kind=="m16_ally_cover":sample+=.13*sin(TAU*983.*t)*exp(-56.*t)
		# The hollow body of the heavy shield and the rearward thump sound different.
		elif heavy:sample+=.09*sin(phase*.59)*exp(-13.*t)
		var env:=smoothstep(0.,.002,t)*(1.-smoothstep(duration*.70,duration,t))
		data.encode_s16(i*2,roundi(clampf(sample*env,-.90,.90)*32767.))
	var stream:=AudioStreamWAV.new();stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.stereo=false;stream.mix_rate=rate;stream.data=data
	bank[kind]=stream
	return stream

static func xy(v:Variant)->Vector2:
	if v is Vector2:return v
	if v is Vector2i:return Vector2(v)
	if v is Array and v.size()>=2:return Vector2(float(v[0]),float(v[1]))
	return Vector2.INF

static func local_points(values:Variant,origin:Vector2)->PackedVector2Array:
	var out:=PackedVector2Array()
	if values is Array or values is PackedVector2Array:
		for q in values:
			var v:=xy(q)
			if v.is_finite():out.append(v-origin)
	return out

static func sample_path(path:PackedVector2Array,t:float)->Dictionary:
	var total:=0.
	for i in range(1,path.size()):total+=path[i].distance_to(path[i-1])
	var left:=total*clampf(t,0.,1.)
	for i in range(1,path.size()):
		var v:=path[i]-path[i-1];var length:=v.length()
		if length<.001:continue
		if left<=length or i==path.size()-1:return {"p":path[i-1]+v*clampf(left/length,0.,1.),"dir":v/length}
		left-=length
	return {}

static func ward(c:CanvasItem,side:float,heavy:bool,alpha:float,extent:float=1.,location:Vector2=Vector2.INF)->void:
	var anchor:=location if location.is_finite() else Vector2(side*17.,-18.)
	var width:=7.5 if heavy else 5.8;var height:=12.5 if heavy else 10.
	var ribbon:=PackedVector2Array()
	for i in 7:
		var angle:float=lerpf(-1.20,1.20,i/6.)
		ribbon.append(anchor+Vector2(side*cos(angle)*width,sin(angle)*height)*extent)
	var jade:=Color("64cbb4");jade.a=alpha
	c.draw_polyline(ribbon,Color(.12,.38,.34,alpha*.82),3.,true)
	c.draw_polyline(ribbon,jade,1.5,true)
	if heavy:
		var a:=ribbon[3]+Vector2(side*2.,0.)
		c.draw_colored_polygon(PackedVector2Array([a+Vector2(0,-3.2),a+Vector2(2.4,0),a+Vector2(0,3.2),a-Vector2(2.4,0)]),Color(.93,.85,.52,alpha))

static func draw_receipt(c:CanvasItem,fx:Dictionary,u:float,reduced:bool)->void:
	var kind:=str(fx.k)
	if kind=="m16_ally_cover":
		var friend:Vector2=fx.get("friend",Vector2.INF);var plate:Vector2=fx.get("src",Vector2.ZERO)
		if not friend.is_finite():return
		# Telegraph a real interception, with two leaves converging onto the
		# protector's plate. Do not suggest that the original ally took damage.
		var length:=friend.distance_to(plate)
		for i in (1 if reduced else 2):
			var t:=clampf(u*1.35-i*.13,0.,1.)
			var leaf:=friend.lerp(plate,t)-Vector2(0,sin(PI*t)*minf(12.,length*.12))
			var axis:=(plate-friend).normalized()
			if axis==Vector2.ZERO:axis=Vector2.RIGHT
			var cross:=axis.orthogonal()
			c.draw_colored_polygon(PackedVector2Array([leaf-axis*3.8,leaf-cross*2.2,leaf+axis*3.8,leaf+cross*2.2]),Color(.55,.84,.72,1.-u*.78))
		ward(c,float(fx.get("face",1.)),true,1.-u,1.+.13*u,plate)
		return
	var ward_hit:=kind=="m16_guard_absorb"
	var shield:=kind in ["m16_shield_bash","m16_heavy_bash"] or ward_hit
	var heavy:=kind in ["m16_charge_wave","m16_heavy_bash"]
	var a:=clampf(1.-u,0.,1.)
	var p:Vector2=fx.p
	var dir:Vector2=fx.get("dir",Vector2.RIGHT)
	var n:=dir.orthogonal()
	var ink:=Color("407969") if shield else Color("986641")
	var light:=Color("b8f5df") if shield else Color("ffe1a0")
	ink.a=.88*a;light.a=a
	var r:=3.+(9. if reduced else (23. if heavy else 15.))*ease(u,.47)
	if ward_hit:
		ward(c,float(fx.get("face",1.)),true,.75*a,1.+.16*u,fx.get("src",Vector2.INF))
	elif shield:
		var plate:Vector2=fx.get("src",p)
		# Briefly light the actual shield face on the contact frame; the target
		# crescent is separate, so side-facing gear never flashes at the mouth.
		if u<.5:
			var glint:float=1.-u*2.
			c.draw_line(plate-n*3.3,plate+n*3.3,Color(.94,1.,.88,glint),1.6,true)
			c.draw_line(plate-dir*2.,plate+dir*2.,Color(.85,1.,.89,glint),1.,true)
		# Concave shield rim, in the actual world contact direction.
		var rim:=PackedVector2Array()
		for j in 11:
			var t:float=lerpf(-1.22,1.22,j/10.)
			rim.append(p+dir*cos(t)*r*.72+n*sin(t)*r)
		c.draw_polyline(rim,ink,3.2,true);c.draw_polyline(rim,light,1.3,true)
	else:
		# Short shoulder wake, from the actual body contact origin toward the target.
		var base:Vector2=fx.get("src",p-dir*16.)
		var length:=minf(28.,base.distance_to(p))
		for j in [-1.,1.]:
			var edge:=PackedVector2Array([p-dir*length+n*j*4.,p-dir*length*.32+n*j*(2.8+4.*a),p-dir*1.7+n*j*2.])
			c.draw_polyline(edge,ink,2.8*a+.4,true);c.draw_polyline(edge,light,1.,true)
	for j in (2 if reduced else 4):
		var d:=dir.rotated(lerpf(-1.02,1.02,(float(j)+.5)/(2. if reduced else 4.)))
		var q:=p+d*r
		c.draw_line(q,q+d*(1.4+3.*a),light,1.5,true)
	if kind!="m16_charge_wave":return
	var path:PackedVector2Array=fx.get("path",PackedVector2Array())
	if path.size()<2:return
	# A curved polyline from combat, not a circle which implies damage on adjacent lanes.
	for j in (1 if reduced else 3):
		var t:=u*1.21-float(j)*.11
		if t<0. or t>1.:continue
		var s:=sample_path(path,t)
		if s.is_empty():continue
		var forward:Vector2=s.dir;var across:=forward.orthogonal();var pos:Vector2=s.p
		var width:float=(3.0+sin(PI*t)*4.2)*(1.-float(j)*.14)
		var front:=PackedVector2Array([pos-forward*4.-across*width,pos,pos-forward*4.+across*width])
		c.draw_polyline(front,ink,3.,true);c.draw_polyline(front,light,1.25,true)
	# Only actual secondary hits receive an impact glint, never the empty end of the wave.
	for q:Vector2 in fx.get("rear",PackedVector2Array()):
		if u>.33 and u<.83:c.draw_arc(q,2.+u*4.,-.6,2.4,7,light,1.,true)
