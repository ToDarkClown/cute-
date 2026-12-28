extends Node2D
## Generated M13 runtime projection; source of truth: tests/m9_evolution_ink.gd
## Locally drawn accents for paid evolutions only. Eight distinct silhouettes.
const PALETTE={
	"bigmouth":["914829","f69d39","fff3a4"], "healer":["357450","8cdb57","fff7bd"],
	"fog":["397fae","56cfe8","f4ffef"], "bell":["a46c2e","ffbe45","fff4b4"],
	"deepseek":["9c4527","ff8e37","fff1a6"], "claude":["af392c","ff7932","fff19d"],
	"longneck":["39734f","7ec95b","fff3a7"], "mushroom":["ac5268","f593af","fff4c3"]}
var kind: String
var tier: int
var t := 0.0
var calm := false
var front := false
var left := false
var colors: Array=[]
var branch_sign := 1.0

func init(actor:String,stage:int,is_front:bool,rid:String)->void:
	kind=actor;tier=stage;front=is_front
	for c in PALETTE.get(kind,PALETTE.bigmouth):colors.append(Color(c))
	branch_sign=-1. if rid in ["bigmouth_cover","healer_leaf","fog_runner","bell_watch","deepseek_pool","claude_trap","longneck_snipe","mushroom_mat"] else 1.

func poly(points:Array,col:Color)->void:
	if col.a<=.015:return
	draw_colored_polygon(PackedVector2Array(points),col)

func line(points:Array,col:Color,width:float)->void:
	if col.a<=.015:return
	draw_polyline(PackedVector2Array(points),col,width,true)

# A tapered quadratic ribbon with non-self-intersecting sides. Earlier the
# tangent-normal offset folded over itself whenever the ground sweep first
# began to expand (a and c almost coincident, control point behind a). Work
# in a monotonic chord frame: keep the bend's normal component, constrain
# its along-chord control coordinate and extrude both sides in that frame.
# Shared tips occur once, with ordered projections, so the two sides cannot
# cross even for a deeply bent arc or the first fraction of the impact.
static func ribbon(a:Vector2,b:Vector2,c:Vector2,width:float)->PackedVector2Array:
	var chord:=c-a
	var length:=chord.length()
	if length<=.001 or width<=.001:return PackedVector2Array()
	var axis:=chord/length
	var normal:=axis.orthogonal()
	var control:=a+axis*clampf((b-a).dot(axis),length*.19,length*.81)+normal*(b-a).dot(normal)
	var upper:=PackedVector2Array([a]);var lower:=PackedVector2Array()
	for i in range(1,10):
		var u:=float(i)/10.
		var at:=a.lerp(control,u).lerp(control.lerp(c,u),u)
		var thick:float=sin(PI*u)*width
		upper.append(at+normal*thick)
		lower.append(at-normal*thick)
	upper.append(c)
	lower.reverse()
	upper.append_array(lower)
	return upper

func swoosh(a:Vector2,b:Vector2,c:Vector2,width:float,col:Color)->void:
	if width<.06 or col.a<.015:return
	var contour:=ribbon(a,b,c,width)
	if not contour.is_empty():draw_colored_polygon(contour,col)

func almond(p:Vector2,angle:float,r:float,col:Color,bright:Color)->void:
	var d:=Vector2.from_angle(angle)*r;var n:=d.orthogonal()*.46
	var outline:Array=[p-d,p-d*.47+n*.70,p+n,p+d*.55+n*.65,p+d,p+d*.40-n*.65,p-n,p-d*.58-n*.58]
	poly(outline,col)
	outline.append(outline[0])
	line(outline,Color(colors[0],col.a*.95),1.15)
	line([p-d*.72,p,p+d*.61],bright,maxf(.9,r*.16))

func star(p:Vector2,s:float,col:Color)->void:
	if s<.22:return
	poly([p+Vector2(0,-s),p+Vector2(s*.24,-s*.22),p+Vector2(s*.75,0),p+Vector2(s*.22,s*.23),p+Vector2(0,s),p+Vector2(-s*.24,s*.24),p+Vector2(-s*.75,0),p+Vector2(-s*.24,-s*.24)],col)

func glyph(p:Vector2,angle:float,s:float,a:float,i:int)->void:
	var dark:=Color(colors[0],a);var mid:=Color(colors[1],a);var lite:=Color(colors[2],a)
	var dx:=Vector2.from_angle(angle);var dy:=dx.orthogonal()
	match kind:
		"bigmouth":
			var q:=p+dx*s
			line([q-dy*s*.8,p-dx*s*.45,p-dx*s*.12+dy*s*.10,p-dx*s*.65+dy*s*.7],dark,2.7)
			line([q-dy*s*.8,p-dx*s*.45,p-dx*s*.12+dy*s*.10],mid,1.5)
			poly([q,q+dx*s*.38+dy*s*.38,q+dy*s*.63,q-dx*s*.28+dy*s*.26],lite)
		"healer":
			almond(p,angle,s,mid,lite)
			if i%2==0:almond(p-dx*s*.65,angle-1.25,s*.70,dark,mid)
		"fog":
			var up:=Vector2(.15,-1.).normalized()
			poly([p+up*s,p+Vector2(s*.48,-s*.06),p+Vector2(s*.42,s*.4),p+Vector2(0,s*.65),p+Vector2(-s*.48,s*.34),p+Vector2(-s*.46,0)],mid)
			draw_circle(p+Vector2(-s*.17,.02*s),maxf(.75,s*.15),lite,true,-1,true)
			if i%2==0:swoosh(p+Vector2(-s*1.8,-s*.6),p+Vector2(-s*.55,-s*1.35),p+Vector2(s*.65,-s*.85),.85,mid)
		"bell":
			var tip:=p+Vector2(s*.38,-s*1.35)
			draw_circle(p,s*.37,mid,true,-1,true)
			line([p+Vector2(s*.24,0),tip,tip+Vector2(s*.63,s*.22)],dark,1.8)
			if i%2==0:
				line([tip+Vector2(s*.63,s*.22),tip+Vector2(s*.60,s*.92)],mid,1.3)
				draw_circle(tip+Vector2(s*.47,s*.93),s*.28,mid,true,-1,true)
		"deepseek":
			var r:=s*.73
			draw_circle(p,r,dark,true,-1,true);draw_circle(p,r*.84,mid,true,-1,true)
			line([p-dx*r*.82,p+dx*r*.82],dark,1.0)
			line([p-dy*r*.72,p+dx*r*.24,p+dy*r*.72],dark,1.0)
			swoosh(p-dx*s*.8,p-dx*s*1.55+dy*s*.16,p-dx*s*2.2+dy*s*.47,1.0,lite)
		"claude":
			var up:=Vector2(sin(angle)*.45,-1.).normalized()
			var n:=up.orthogonal()
			poly([p+up*s*1.35,p+n*s*.12+up*s*.3,p+n*s*.65+up*s*.64,p+n*s*.60-up*s*.21,p-up*s*.68,p-n*s*.49-up*s*.3,p-n*s*.49+up*s*.23],dark)
			poly([p+up*s*.94,p+n*s*.38-up*s*.12,p-up*s*.50,p-n*s*.39-up*s*.11],mid)
			almond(p-up*s*.11,up.angle(),s*.34,lite,lite)
		"longneck":
			almond(p,angle,s*1.18,mid,lite);line([p-dx*s*2.8,p-dx*s*1.35],dark,1.3)
			poly([p+dx*s*.81+dy*s*.19,p+dx*s*1.8,p+dx*s*.82-dy*s*.17],lite)
		"mushroom":
			var n:=Vector2(.10,-1.).rotated(sin(angle)*.45)
			var d:=n.orthogonal()
			poly([p-d*s*.92,p-d*s*.7+n*s*.65,p-d*s*.2+n*s*.88,p+d*s*.46+n*s*.74,p+d*s*.94,p+d*s*.40-n*s*.16,p-d*s*.46-n*s*.15],mid)
			line([p,p-n*s*.62],lite,2.3)
			draw_circle(p-d*s*.30+n*s*.43,s*.16,lite,true,-1,true)
			draw_circle(p+d*s*.48-n*s*.66,s*.17,mid,true,-1,true)

# Outer saturated contour -> colored body -> luminous fine core. Keeps the
# action legible against both pale summer grass and dark wet roads.
func energy(a:Vector2,b:Vector2,c:Vector2,w:float,alpha:float)->void:
	swoosh(a,b,c,w,Color(colors[0],alpha*.79))
	swoosh(a,b,c,w*.74,Color(colors[1],alpha*.94))
	swoosh(a,b,c,w*.32,Color(colors[2],alpha))

func arc_ribbon(center:Vector2,r:float,flat:float,start:float,end:float,w:float,alpha:float)->void:
	var points:=PackedVector2Array()
	for i in 19:
		var theta:=lerpf(start,end,float(i)/18.)
		points.append(center+Vector2(cos(theta)*r,sin(theta)*r*flat))
	draw_polyline(points,Color(colors[0],alpha*.79),w+1.8,true)
	draw_polyline(points,Color(colors[1],alpha*.96),w,true)
	draw_polyline(points,Color(colors[2],alpha),maxf(1.,w*.35),true)

func bloom(p:Vector2,r:float,a:float)->void:
	# Three translucent light layers, not a washed-out full-screen flash.
	draw_circle(p,r,Color(colors[1],a*.13),true,-1,true)
	draw_circle(p,r*.74,Color(colors[1],a*.18),true,-1,true)
	draw_circle(p,r*.38,Color(colors[2],a*.25),true,-1,true)

func _draw()->void:
	if colors.is_empty() or t>=1. or t<=0.:return
	var heavy:=tier==2
	# Distinct readable beats at 0.14 / 0.39 / 0.55 / 0.82 in a live capture.
	var gather:=smoothstep(.01,.12,t)*(1.-smoothstep(.33,.47,t))
	var rise:=smoothstep(.10,.31,t)*(1.-smoothstep(.62,.78,t))
	var flash:=smoothstep(.35,.47,t)*(1.-smoothstep(.62,.73,t))
	var impact:=smoothstep(.64,.73,t)*(1.-smoothstep(.86,.98,t))
	var land:=clampf((t-.65)/.35,0.,1.)
	var scale_:float=(1.16 if heavy else 1.)*(.76 if calm else 1.)
	var field:float=maxf(gather,maxf(rise,impact))
	var strength:float=.84 if calm else (1.0 if heavy else .90)
	if not front:
		bloom(Vector2(0,-23)*scale_,29.*scale_,maxf(rise*.9,flash)*strength)
		# Feet shine before the body leaves the ground. Both broken arcs are
		# wide enough to read at the actual 1280×720 target.
		if gather>.01 or impact>.01:
			var radius:=lerpf(28.,16.,smoothstep(.13,.35,t))*scale_ if t<.62 else lerpf(17.,32.,land)*scale_
			var power:=maxf(gather,impact)*strength
			arc_ribbon(Vector2(0,1),radius,.33,PI*.04,PI*.92,3.0*scale_,power)
			arc_ribbon(Vector2(0,1),radius,.33,PI*1.08,PI*1.96,2.5*scale_,power*.87)
			if heavy:arc_ribbon(Vector2(0,1),radius+5.,.30,-.12,PI*.65,1.6,power*.8)
		# Twin curved streams flow outside the silhouette. At the peak their
		# warm or cool solid colors emerge beyond the head and shoulders.
		if rise>.02:
			for side in [-1.,1.]:
				var shoulder:=Vector2(side*(21.+5.*sin(t*5.)), -24.)*scale_
				var tip:=Vector2(side*17.,-72. if heavy else -66.)*scale_
				energy(Vector2(side*12.,3.),shoulder+Vector2(side*22.,-12.),tip,(4.8 if heavy else 4.0)*scale_,rise*strength)
				if heavy:
					energy(Vector2(side*24.,-4.)*scale_,Vector2(side*34.,-45.)*scale_,Vector2(side*7.,-80.)*scale_,2.7*scale_,rise*.80)
		# Fire, snow/rain, leaf, and rock silhouettes all break the same
		# prop-friendly scale; the shared focal star is behind the real body.
		if flash>.02:
			var locus:=Vector2(0,-32.)*scale_
			star(locus,22.*scale_,Color(colors[1],flash*.75))
			star(locus,18.*scale_,Color(colors[2],flash*.95))
		if impact>.02:
			for side in [-1.,1.]:
				var x:=lerpf(19.,37.,land)*scale_
				energy(Vector2(side*3,4),Vector2(side*x*.56,-10.),Vector2(side*x,1.),4.*scale_*(1.-land*.5),impact*strength)
				energy(Vector2(side*8.,3.),Vector2(side*14.,-20.)*scale_,Vector2(side*x,-7.),2.8*scale_,impact*.8)
		return
	# Foreground signature. Larger symbols sit at the shoulders or above the
	# silhouette, visible on the dense board without washing out another actor.
	# Motion shifts from side-gathering, ascent and crown orbit to landing.
	var count:=3 if calm else (6 if heavy else 4)
	var u:=smoothstep(.18,.62,t)
	for i in count:
		var phase:=TAU*float(i)/float(count)+.60+branch_sign*t*1.45
		var side:=1. if cos(phase)>=0. else -1.
		var gather_pos:=Vector2(side*(27.+4.*sin(phase)), -7.+8.*sin(phase))*scale_
		var rise_pos:=Vector2(side*(25.+4.*sin(phase)), -39.-24.*absf(sin(phase)))*scale_
		var pos:=gather_pos.lerp(rise_pos,u)
		if land>0.:
			var burst_pos:=Vector2(cos(phase)*(27.+12.*land),-5.-absf(sin(phase))*30.*(1.-land))*scale_
			pos=pos.lerp(burst_pos,smoothstep(.65,.86,t))
		var shape_s:float=(6.9 if heavy else 6.0)*scale_*(.84+.22*absf(sin(phase+1.)))
		if i%2==0:shape_s*=1.24
		var power:float=field*strength*(.85+.15*absf(cos(phase)))
		if power<.02:continue
		bloom(pos,shape_s*1.22,power*.65)
		glyph(pos,phase,shape_s,power,i)
		if heavy and rise>.12:
			star(pos+Vector2(side*5.,-8.),2.8*rise,Color(colors[2],rise*.96))
	# Pick out the midpoint as a crisp local transformation, not a tint-only
	# replacement. Small luminous diagonal veins cross alongside the atlas wipe.
	if flash>.06:
		for side in [-1.,1.]:
			var c:=Vector2(side*21.,-30.)*scale_
			energy(c+Vector2(side*8.,4),c+Vector2(-side*8.,-19),c+Vector2(-side*12.,-27),2.8*scale_,flash*.86)
			star(c+Vector2(side*5.,-15.),5.*scale_,Color(colors[2],flash*.94))
	if impact>.02:
		var power:=impact*strength
		for side in [-1.,1.]:
			star(Vector2(side*lerpf(15.,31.,land),-5.-(1.-land)*11.)*scale_,5.2*scale_,Color(colors[2],power))
			# Signed accent breaks outward along the ground at the end.
			energy(Vector2(side*11.,2.),Vector2(side*22.,-5.)*scale_,Vector2(side*37.,-1.)*scale_,2.4*scale_,power)
		if heavy:
			arc_ribbon(Vector2(0,4.),34.*scale_,.28,PI*.16,PI*.84,2.3,power*.85)
