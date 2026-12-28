extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m11_attack_brush.gd
## Board-scale choreography for the 40 source silhouettes in the hand-authored atlas.
## All paths and plants here are illustration, never a second gameplay resolver.
const Ink=preload("res://scripts/garden_guard/m13/generated/core/rework_t10_fx_first.gd")
const Warm=Color("ffe8b1")
const Rim=Color("73523f")
const Palette=[Color("eaae71"),Color("8bbe91"),Color("85b8ce"),Color("ebbd66"),Color("ea9256"),Color("dd784b"),Color("91b36a"),Color("d67e73")]
const BRACKET=Color("ebc477")
const Moss=Color("8caa71")

static func line(c,ps:Array,col:Color,w:float)->void:
	if ps.size()>1:c.draw_polyline(PackedVector2Array(ps),col,maxf(.55,w),true)

static func hoop(c,p:Vector2,r:float,aspect:float,col:Color,w:float,start:=0.,sweep:=TAU,slant:=0.)->void:
	if r<.25 or col.a<=.005:return
	var out:=PackedVector2Array()
	for i in 21:
		var a:=start+sweep*i/20.
		out.append(p+Vector2(cos(a)*r,sin(a)*r*aspect).rotated(slant))
	c.draw_polyline(out,col,w,true)

static func stamp(c,tex:Texture2D,idx:int,v:int,p:Vector2,angle:float,box:float,opacity:=1.)->void:
	var cell:=Vector2(tex.get_size())/Vector2(5.,8.)
	c.draw_set_transform(p,angle,Vector2.ONE)
	c.draw_texture_rect_region(tex,Rect2(-Vector2.ONE*box*.5,Vector2.ONE*box),Rect2(Vector2(v,idx)*cell,cell),Color(1.,1.,1.,opacity))
	c.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)

static func jaw(c,tex:Texture2D,p:Vector2,d:Vector2,t:float,calm:bool)->void:
	# One pair of jaws, independently hinged around one actual bite. Cell 2
	# has a clean top and bottom half. There is never a second victim.
	var cell:=Vector2(tex.get_size())/Vector2(5.,8.)
	var box:=40.
	var gape:float=sin(PI*clampf(t*.97,0.,1.))*9.
	if t<.19:gape=2.+9.*smoothstep(0.,.19,t)
	if calm:gape*=.58
	var swivel:=sin(PI*t)*.16
	for side in [-1.,1.]:
		var q:=p+Vector2(0.,float(side)*gape).rotated(d.angle())
		var y:float=0. if side<0. else cell.y*.5
		c.draw_set_transform(q,d.angle()+float(side)*swivel,Vector2.ONE)
		c.draw_texture_rect_region(tex,Rect2(-box*.5,-box*.5 if side<0. else 0.,box,box*.5),Rect2(2.*cell.x,y,cell.x,cell.y*.5))
	c.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)

static func scoring_sight(c,p:Vector2,r:float,alpha:float,d:Vector2)->void:
	# Windup only: two short chevrons. Full radial sight is reserved for a
	# committed interruption, not prediction or an ordinary follow-up.
	var n:=d.orthogonal()
	for side in [-1.,1.]:
		var s:=float(side)
		var q:=p+n*s*r
		line(c,[q-d*3.+n*s*2.,q,q+d*3.+n*s*2.],Color(BRACKET,alpha),1.35)

static func crosshair(c,p:Vector2,r:float,alpha:float,double:bool)->void:
	for i in 4:
		var d:=Vector2.RIGHT.rotated(i*PI*.5+.785)
		var h:=d.orthogonal()
		var tip:=p+d*r
		line(c,[tip+h*2.8,tip+d*3.8,tip-h*2.8],Color(BRACKET,alpha),1.6)
		if double:line(c,[tip+d*6.,tip+d*8.],Color(Rim,alpha*.7),1.15)

static func trail(c,a:Vector2,b:Vector2,t:float,h:float,n:Vector2,wave:float,col:Color)->void:
	var ps:Array=[]
	for k in 7:
		var u:=clampf(t-(6-k)*.045,0.,1.)
		ps.append(Ink.curve(a,b,u,h)+n*sin(u*TAU*1.5)*wave)
	if ps[0].distance_squared_to(ps[-1])<.25:return
	line(c,ps,Color(col,.44),3.5)
	line(c,ps.slice(3),Color(Warm,.8),1.35)

static func crest(c,p:Vector2,d:Vector2,col:Color,u:float,scale_:float)->void:
	var n:=d.orthogonal()
	for i in 5:
		var f:=float(i-2)/2.
		var axis:Vector2=(d*.78+n*f*.84).normalized()
		var at:=p+axis*(4.+u*(11.+(1.-absf(f))*8.))*scale_
		line(c,[at-axis*(3.+5.*(1.-u))*scale_,at],Color(col,(1.-u)*.9),1.8)
	if u<.49:Ink.star(c,p,(2.+5.*sin(PI*u/.49))*scale_,Color(Warm,1.-u),d.angle())

static func paint(c,tex:Texture2D,e:Dictionary,t:float,calm:bool)->void:
	var i:=int(e.who);var v:=int(e.variant)
	var paid:=0 if v==0 else (1 if v in [1,3] else 2)
	var alt:=v>=3
	var a:Vector2=e.a;var b:Vector2=e.b
	var d:=a.direction_to(b)
	if d.length_squared()<.01:d=Vector2.RIGHT
	var n:=d.orthogonal()
	var col:Color=Palette[i]
	if e.phase=="cast":
		flight(c,tex,e,i,v,paid,alt,t,a,b,d,n,col,calm)
	else:
		contact(c,tex,e,i,v,paid,alt,t,a,b,d,n,col,calm)

static func flight(c,tex:Texture2D,e:Dictionary,i:int,v:int,tier:int,alt:bool,t:float,a:Vector2,b:Vector2,d:Vector2,n:Vector2,col:Color,calm:bool)->void:
	var warmup:=.15
	var u:=clampf((t-warmup)/(1.-warmup),0.,1.)
	var distance:=a.distance_to(b)
	if t<.29:
		var f:=t/.29
		var s:=a-d*(4.*sin(PI*f)) if not calm else a
		hoop(c,s,3.+f*6.,.72,Color(col,(1.-f)*.85),1.55,d.angle()-.9,1.8)
		var fan:=d.rotated(-.58);line(c,[s-fan*6.,s-fan*2.],Color(Warm,1.-f),1.4)
	var h:=0.;var sway:=0.;var angle:=d.angle();var box:=32.;var eased:=u
	match i:
		0: # Bite, jaw compression -> short fight-distance lunge, never an arrow across the lane.
			eased=smoothstep(0.,1.,u);box=36.+tier
			if tier==2 and not alt:
				# Wind back then snap forward. The real contact time and position
				# stay unchanged; only illustration compresses near the mouth.
				eased=pow(u,1.8)
			if alt:
				eased=clampf(u*1.85,0.,1.)*.75;angle=d.angle()*.18
			else:
				sway=-2.*sin(PI*u);angle+=sin(u*PI)*.15
		1: # Pollen dew follows a high sloping arc; banked leaf is plucked from its stalk.
			h=minf(distance*.19,23.);sway=3.4 if not alt else -3.2
			angle=sin(u*TAU)*.3;box=32.+tier
		2: # Cloud gathers at owner and rolls out towards the selected crowd.
			h=clampf(distance*.11,6.,15.);sway=1.7 if alt else 0.
			eased=smoothstep(0.,1.,u);angle=.07*sin(u*TAU);box=39.+tier
			if tier>0:
				if alt:
					# Wind-runner: gathered spiral banks high then sinks.
					h=clampf(distance*.19,9.,25.);sway=5.+tier*1.4
					angle=.36*sin(u*PI*2.);box=41.
				else:
					# Rain-belt: a horizontal two-deck canopy stabilizes midway.
					h=clampf(distance*.07,4.,9.);angle=0.;sway=0.;box=40.+tier*2.
		3: # Pair of dotted score staves / singular brass ward.
			h=8.;sway=(5.+tier) if not alt else -2.;box=32.+tier;angle=.14*sin(u*TAU)
		4: # Round ball actually rolls; pool branch keeps the flatter skid.
			h=minf(distance*(.075 if alt else .20),9. if alt else 30.);box=38.+tier
			angle=(1. if b.x>=a.x else -1.)*u*(1.4 if alt else 1.8)*PI
		5: # Root and crown face travel direction, never a recoloured generic ember.
			h=minf(distance*.16,25.);box=40.+tier
			angle=d.angle()+.26*sin(PI*(u*2.-1.));sway=2. if alt else 0.
			if tier==2:
				if alt:
					# Round coal tumbles end over end instead of a second comet.
					h=minf(distance*.27,35.);angle=d.angle()+TAU*u;sway=4.
				else:
					# A plough-shaped root pulls a shallow directional wall of fire.
					h=minf(distance*.095,15.);angle=d.angle()+.08*sin(u*TAU);eased=pow(u,.82)
		6: # Pierce is a helical spear. Snipe is a deliberately still straight thrust.
			h=1.;box=45. if tier==2 else 41.
			if alt:
				if bool(e.get("aiming",false)):scoring_sight(c,b,lerpf(13.,5.,u),.9-u*.25,d)
				eased=pow(u,1.4)
			elif tier>0:
				sway=1.6;angle+=.26*sin(u*TAU*2.)
		7: # Ballistic cap fuse, summit and shadow visible even at base.
			h=minf(distance*.25,42.);box=39.+tier*1.5
			angle=(1. if b.x>=a.x else -1.)*(u-.4)*1.6
	if calm:sway*=.42
	var p:=Ink.curve(a,b,eased,h)+n*sway*sin(eased*TAU*1.5)
	if i in [4,7] and u>0.:
		var floor_point:=a.lerp(b,eased)+Vector2(0,8)
		Ink.shadow(c,floor_point,4.+6.*absf(2.*u-1.),2.+absf(2.*u-1.),.14)
	if u>0. and i not in [0,2]:
		trail(c,a,b,eased,h,n,sway,col)
	if i==6 and tier>0 and not alt:
		for k in tier:
			var x:=maxf(0.,u-.12*(k+1))
			var q:=a.lerp(b,x)
			hoop(c,q,n.distance_to(Vector2.ZERO)*4.+2.*sin(x*PI),.40,Color(Warm,.67-k*.14),1.2,0.,PI*1.7,d.angle()+PI*.5)
	if i==3 and tier>0 and not alt:
		var q:=Ink.curve(a,b,eased,8.)-n*sway*sin(eased*TAU*1.5)
		stamp(c,tex,3,0,q,.18,17.,.8)
	if i==1 and tier>0 and not alt:
		for k in (2 if tier==2 else 1):
			var th:float=u*TAU*(1. if calm else 1.6)+k*PI
			var orbit:=Vector2(cos(th)*6.,sin(th)*3.)
			Ink.leaf(c,p+orbit,Vector2.from_angle(th+.7),3.+tier,Color(Moss,.88))
	if i==2 and tier>0:
		if alt:
			# Wind revolves around the concentrated rain nucleus, not an AOE.
			var sweep:=u*TAU*(1. if calm else 1.9)
			hoop(c,p,10.+tier*1.6,.62,Color(Color("d1f1e7"),.82),1.65,sweep,2.35,.36)
			if tier==2:hoop(c,p,8.,.55,Color(col,.75),1.3,sweep+PI,2.2,-.28)
		else:
			# Two parallel ribbons stay under the broad single rain vessel.
			for k in tier+1:
				var q:=p+Vector2(-4.,5.+k*2.)
				line(c,[q-Vector2(10.,1.),q-Vector2(5.,0.),q+Vector2(6.,0.),q+Vector2(11.,-1.)],Color(col,.72-k*.13),1.2)
	if i==5 and tier==0:
		var wick:=p-d*7.+n*3.
		Ink.star(c,wick,3.2+.6*sin(u*TAU*3.),Color("ffb25e"),u*2.)
	if i==5 and tier==2:
		if alt:
			var orbit:=u*TAU*1.7
			if not calm:
				hoop(c,p,7.,.6,Color(Color("ffd58d"),.8),1.5,orbit,2.8,d.angle())
			var ember:=p+Vector2(cos(orbit)*7.,sin(orbit)*4.)
			c.draw_circle(ember,1.8,Color(Warm,.9),true,-1,true)
		else:
			# Coherent fan from the root crown; no independently-targeted sparks.
			for sign_ in [-1.,1.]:
				var back:=p-d*(5.+11.*sin(u*PI))+n*float(sign_)*(2.+5.*sin(u*PI))
				line(c,[back,p-d*6.+n*float(sign_)*4.,p-d*2.],Color(Color("f68f4c"),.85),2.4)
	if i==5 and tier>0:
		for k in tier+1:
			var u2:=maxf(0.,eased-.05*(k+1))
			var q:=Ink.curve(a,b,u2,h)
			var size_:=maxf(1.,3.-k*.55)
			Ink.star(c,q+n*(3.+(k%2)*2.)*(1 if k%2==0 else -1),size_,Color(Warm,.9-k*.16),u2*3.)
	if i==2 and tier>0 and u>.55:
		for k in tier+1:
			var rain:=p+Vector2((k-tier*.5)*5.,8.+fmod(u*16.+k*4.,9.))
			line(c,[rain-Vector2(-1.,3.),rain],Color(col,.85),1.4)
	if i==0 and alt:
		stamp(c,tex,0,v,a-d*2.,d.angle()*.07,18.+tier*2.,.72)
		hoop(c,p,8.+tier*1.9,.52,Color(Warm,.7),1.5,d.angle()-1.,2.6,d.angle()*.4)
	if i==0 and v==2:jaw(c,tex,p,d,t,calm)
	else:stamp(c,tex,i,(0 if i==0 and alt else v),p,angle,box)

static func contact(c,tex:Texture2D,e:Dictionary,i:int,v:int,tier:int,alt:bool,t:float,a:Vector2,b:Vector2,d:Vector2,n:Vector2,col:Color,calm:bool)->void:
	var p:=b
	var fade:=1.-t
	var leg:=str(e.leg)
	var ph:=str(e.phase)
	var r:=14.+tier*2.
	# Transferred/spent field/shield effects arrive ONLY via a real receipt.
	if ph=="secondary" and i in [1,5,6] and a.distance_squared_to(b)>9.:
		var f:=clampf(t/.57,0.,1.)
		var q:=Ink.curve(a,b,f,0. if i==6 else 11.)
		if t<.57:
			trail(c,a,b,f,0. if i==6 else 11.,n,0.,col)
			stamp(c,tex,i,v,q,d.angle() if i!=1 else -.14,33.)
			if i==6:
				# Pure follow-through on the actual line. Never a synthetic lock.
				line(c,[q-d*8.,q-d*3.],Color(Warm,.78),1.6)
			return
		t=(t-.57)/.43;fade=1.-t
	match i:
		0:
			if alt and (ph in ["shield","absorb","secondary"] or leg in ["cover","brace"]):
				# Scalloped bracer intercepts on the incoming side, flecks peel away.
				var facing:Vector2=(a-b).normalized()
				if facing.length_squared()<.01:facing=Vector2.LEFT
				var hub:=b+facing*(4.+sin(t*PI)*4.)
				hoop(c,hub,r+4.*t,.78,Color(Moss,.88*fade),2.7,facing.angle()-1.15,2.3)
				if tier==2:hoop(c,hub,r-3.,.77,Color(Warm,fade),1.4,facing.angle()-1.2,2.4)
				crest(c,hub,facing,Moss,t,.62)
			else:
				var gap:=7.*(1.-minf(t*3.,1.))
				for side in [-1.,1.]:
					var center:=b+n*float(side)*(2.+gap)
					line(c,[center-d*9.,center-d*3.+n*float(side)*2.,center+d*2.,center+d*6.-n*float(side)*2.],Color(col,fade),2.6)
				crest(c,b,d,col,t,.85+tier*.12)
				if tier==2:
					# One heavy bite closes visibly once; double arcs are the two
					# opposing jaws at the same impact, not two damage pulses.
					if not alt and t<.52:
						var q:=b-d*(3.*t)
						jaw(c,tex,q,d,1.,calm)
						for side in [-1.,1.]:
							var side_:=float(side)
							var crest_:=q+n*side_*(6.+3.*t)
							line(c,[crest_-d*10.,crest_-d*4.+n*side_*2.,crest_+d*3.+n*side_*1.8,crest_+d*8.],Color(Warm,fade),2.25)
					for side in [-1.,1.]:
						var dust:=b+Vector2(float(side)*(5.+10.*t),4.-4.*sin(PI*t))
						hoop(c,dust,1.5+3.*t,.53,Color(Rim,fade*.42),1.0,0.,PI)
				if ph=="secondary" or ph=="control":line(c,[b-d*(4.+13.*t),b-d*2.],Color(Warm,fade),2.)
		1:
			# No raised numbers; healed leaf unfolds at the actual recipient.
			var center:=p-Vector2(0.,3.*sin(PI*t))
			if alt and (ph in ["shield","absorb","secondary"] or leg in ["cover","brace"]):
				stamp(c,tex,1,v,center-Vector2(0.,t*8.),-.22*t,26.,fade)
				hoop(c,center,8.+6.*t,.87,Color(Moss,fade),1.8,PI*.67,PI*1.60)
			else:
				var petals:=2+tier
				for k in petals:
					var ax:=Vector2.UP.rotated((float(k)/maxf(1.,petals-1.)-.5)*1.75)
					Ink.leaf(c,center+ax*(4.+8.*t),ax,5.2+2.7*sin(PI*t),Color(col,fade))
				hoop(c,p+Vector2(0,4),5.+10.*t,.34,Color(Warm,fade),1.7)
		2:
			# Model supplies rain trail/control recipients. No lightning or fake DPS.
			var count:=4+tier*2
			for k in count:
				var fx:float=float(k)/float(count-1)-.5
				var f:=fmod(t*1.5+k*.21,1.)
				var x:=fx*(14. if alt else 26.+4.*tier)
				var q:=p+Vector2(x,-16.+f*18.)
				if alt:
					q+=Vector2(sin(f*TAU)*3.,0.)*float(tier)
					line(c,[q+Vector2(4.,-4.),q+Vector2(1.7,-1.5),q],Color(col,fade*(.75+.2*sin(f*PI))),1.55)
				else:
					line(c,[q-Vector2(-1.7,4.+tier),q],Color(col,fade*(.65+.25*sin(f*PI))),1.45)
			if alt:
				# Concentrate a visibly coiling rain funnel on the actual point.
				for k in (1+tier):
					hoop(c,p-Vector2(0.,(k+1)*4.*fade),3.+k*2.6+3.*t,.38,Color(col,fade),1.2,t*TAU+k*.7,PI*1.5,.18)
			else:
				for k in (1+tier):
					var q:=p+Vector2((k-1)*6.,3.+(k%2)*2.)
					hoop(c,q,2.+(5.+k)*t,.33,Color(col,fade),1.15)
			if ph in ["zone","secondary"] and tier>0 and not e.points.is_empty():
				for at:Vector2 in e.points:
					hoop(c,at,3.+6.*t,.35,Color(col,fade*.73),1.1)
		3:
			if alt and (ph in ["shield","absorb","secondary"] or leg in ["cover","brace"]):
				# Metal frame expands on grant, splits outward on actual absorption.
				var broken:=ph=="absorb"
				for side in [-1.,1.]:
					var q:=p+Vector2(side*(4.+(7.*t if broken else 1.)),0.)
					line(c,[q+Vector2(side*2.,-10.),q+Vector2(side*7.,-6.),q+Vector2(side*5.,4.),q+Vector2(0.,8.)],Color(col,fade),2.3)
				Ink.star(c,p,3.+3.*sin(t*PI),Color(Warm,fade))
			else:
				var beat:=1+tier
				for k in beat:
					var f:float=clampf((t-k*.11)/(1.-k*.11),0.,1.)
					if f>0.:hoop(c,p,4.+13.*f,.50,Color(col,(1.-f)*.85),1.7)
				stamp(c,tex,3,0,p-Vector2(0,5.+9.*t),-.2+t*.18,18.,fade)
		4:
			if alt:
				# Footprint is an ellipse nested in an ink-skid; no knockback chevrons.
				hoop(c,p,r*(.5+.5*t),.34,Color(col,fade),2.1,0.,TAU)
				line(c,[p-d*(4.+10.*t)-n*2.,p-d*2.,p+d*(3.+6.*t)],Color(Moss,fade),2.)
				if tier==2:hoop(c,p+Vector2(4.,1.),r*.62,.31,Color(Warm,fade),1.45)
			else:
				if t<.42:
					var rise:=sin(PI*t/.42)
					var q:=p-d*(1.+5.*rise)-Vector2(0.,2.*rise)
					stamp(c,tex,4,v,q,t*3.5,25.-3.*rise,.76*fade)
				crest(c,p,d,col,t,.86+tier*.15)
				for k in 1+tier:
					var q:=p+d*(5.+t*(9.+k*3.)-k*4.)
					line(c,[q-d*3.+n*3.,q,q-d*3.-n*3.],Color(Warm,fade),1.7)
		5:
			# M10 persistent terrain, burn body and received tick remain authoritative.
			# Only the committed throw landing gets this peeled root-crown accent.
			for k in (3+tier):
				var ax:=Vector2.UP.rotated((k-float(2+tier)/2.)*.46)
				var q:=p+ax*(3.+13.*t)+Vector2(0.,8.*t*t)
				Ink.star(c,q,maxf(.5,(3.4-k*.17)*fade),Color(Warm,fade),k*.74+t)
			if tier==2 and alt:
				# A compact glowing coal folds open / transfers at this recipient,
				# without a new ground zone or additional visual victims.
				stamp(c,tex,5,v,p-Vector2(0.,3.*sin(PI*t)),t*.6,25.,fade*.94)
				hoop(c,p,4.+6.*t,.75,Color(Warm,fade),1.65,.2,PI*1.65)
			elif tier==2:
				# Ridge burns out horizontally and hugs the committed ground.
				var spread:=3.+10.*t
				line(c,[p-Vector2(spread,0.),p+Vector2(-spread*.55,-3.*fade),p,p+Vector2(spread*.52,-4.*fade),p+Vector2(spread,0.)],Color(col,fade*.92),2.6)
				hoop(c,p,4.+11.*t,.27,Color(Warm,fade*.78),1.4)
			else:hoop(c,p,4.+11.*t,.35,Color(col,fade),1.7)
			if alt and ph=="secondary":hoop(c,p,4.+8.*t,.8,Color(Warm,fade),1.35,.2,4.8)
		6:
			if alt:
				if leg.contains("interrupt"):
					crosshair(c,p,3.+9.*t,fade,tier==2)
					if leg.contains("interrupt"):
						var shell:=Color("bb8b56") if e.get("enemy","")!="chestnut_slinger" else Color("a77558")
						for side in [-1.,1.]:
							var fl:=d.rotated(float(side)*1.05)
							var pos:=p+fl*(3.+11.*t)+Vector2(0.,6.*t*t)
							line(c,[pos-fl*2.4,pos+n*float(side)*1.5,pos+fl*1.6],Color(shell,fade),2.45)
					for sign_ in [-1.,1.]:
						var q:=p+n*float(sign_)*(4.+7.*t)
						line(c,[q-d*3.,q+d*3.-n*float(sign_)*3.],Color(col,fade),2.)
				elif ph=="secondary":crest(c,p,d,col,t,.80+.12*tier)
				else:crest(c,p,d,col,t,.67)
			else:
				crest(c,p,d,col,t,.8+.10*tier)
				if ph=="secondary":line(c,[a,b],Color(Warm,.45*fade),1.55)
			if t<.4:Ink.star(c,p,2.+3.*sin(PI*t/.4),Color(Warm,fade),d.angle())
		7:
			if alt and ph in ["zone","secondary","control"] and leg not in ["mature","aftershock","mat_aftershock","detonate","relay_blast"]:
				# Small fruiting bodies open in sequence on the committed mat/trigger.
				for k in 2+tier:
					var theta:=k*2.3999
					var f:=clampf((t-k*.09)*2.8,0.,1.)
					if f==0.:continue
					var q:=p+Vector2(cos(theta)*10.,sin(theta)*5.)*f
					line(c,[q+Vector2(0.,3.),q-Vector2(0.,3.*f)],Color(Moss,fade),1.5)
					hoop(c,q-Vector2(0.,3.*f),maxf(.45,3.8*f),.70,Color(col,fade),2.4,PI,PI)
				hoop(c,p,7.+10.*t,.45,Color(Moss,fade),1.5)
			else:
				var splash:=clampf(float(e.radius),16.,50.) if float(e.radius)>0. else 18.+tier*3.
				Ink.blast(c,p,t,splash,tier,ph=="secondary",calm)
				if tier==2 or leg in ["mature","aftershock"]:
					for k in 3:
						var ax:=Vector2.UP.rotated((k-1)*.78)
						var q:=p+ax*(7.+18.*t)+Vector2(0.,14.*t*t)
						line(c,[q-ax*2.,q],Color(col,fade),3.)
