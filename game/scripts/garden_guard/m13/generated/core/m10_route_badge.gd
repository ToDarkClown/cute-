extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m10_route_badge.gd
## M10 visual-only route enamel. One cached art atlas for all actors and stages.
## Route and paid tier always come from the live instance; no gameplay mutation.
const ATLAS:="res://tests/m10_badges/route_badges.svg"
const ROUTES=["bigmouth_bump","bigmouth_cover","healer_relay","healer_leaf","fog_corridor","fog_runner","bell_duet","bell_watch",
	"deepseek_rebound","deepseek_pool","claude_fold","claude_trap","longneck_pierce","longneck_snipe","mushroom_burst","mushroom_mat"]
const ICONS={"bigmouth_bump":0,"bigmouth_cover":1,"healer_relay":2,"healer_leaf":3,"fog_corridor":4,"fog_runner":5,"bell_duet":6,"bell_watch":7,
	"deepseek_rebound":8,"deepseek_pool":9,"claude_fold":10,"claude_trap":11,"longneck_pierce":12,"longneck_snipe":13,"mushroom_burst":14,"mushroom_mat":15}
const INK=Color("79543a")
const IVORY=Color("fff0cf")
const GREEN=Color("71955e")
const GOLD=Color("eab65c")
static var attempted:=false
static var texture:Texture2D

static func enabled(m)->bool:
	return m.has_method("m10_active") and bool(m.m10_active())

static func sheet()->Texture2D:
	if texture!=null or attempted:return texture
	attempted=true
	# Keep isolated native fixtures operational without modifying existing import rules.
	if ResourceLoader.exists(ATLAS):texture=ResourceLoader.load(ATLAS) as Texture2D
	if texture==null:
		var image:=Image.new()
		if image.load_svg_from_string(FileAccess.get_file_as_string(ATLAS))==OK:
			texture=ImageTexture.create_from_image(image)
	if texture==null:push_error("M10 route enamel atlas failed: "+ATLAS)
	return texture

static func paint(c:CanvasItem,at:Vector2,rid:String,tier:int,diameter:float,stored:bool=false)->Rect2:
	if not ICONS.has(rid) or sheet()==null:return Rect2()
	var index:int=ICONS[rid]
	var box:=Rect2(at-Vector2.ONE*diameter*.5,Vector2.ONE*diameter)
	c.draw_texture_rect_region(texture,box,Rect2(float(index%8)*64.,float(floori(float(index)/8.))*64.,64,64),Color.WHITE,false,true)
	# One jade seed on first evolution, two amber seeds on super evolution.
	# Rank is readable by count, not by color, stage string or fake training.
	var r:=diameter*.5
	if tier>0:
		var dot:=at+Vector2(r*.81,r*.56)
		if tier==2:paint_rank_seed(c,dot-Vector2(5.5,-1.8),GOLD)
		paint_rank_seed(c,dot,GREEN if tier==1 else GOLD)
	# A truly stored healing leaf remains distinct from the paid rank.
	if stored:paint_rank_seed(c,at+Vector2(-r*.74,-r*.63),Color("b1d48a"))
	return box.grow(1.5)

static func paint_rank_seed(c:CanvasItem,p:Vector2,color:Color)->void:
	c.draw_circle(p,3.0,INK,true,-1,true)
	c.draw_circle(p,2.1,color,true,-1,true)
	c.draw_circle(p+Vector2(-.65,-.7),.72,IVORY,true,-1,true)

static func chevron(c:CanvasItem,at:Vector2,stage:int,affordable:bool)->void:
	for i in stage:
		var p:=at+Vector2(0,-1.+4.4*i)
		var v:=PackedVector2Array([p+Vector2(-3.8,2.),p+Vector2(0.,-2.),p+Vector2(3.8,2.)])
		c.draw_polyline(v,Color("fff3d5"),3.8,true)
		c.draw_polyline(v,(Color("8a642d") if stage==2 else Color("416c46")) if affordable else Color("99998b"),1.9,true)

static func foot_position(view,foot:Vector2,diameter:float,taken:Array,m)->Vector2:
	# Isolated guardians use the actual native bar at y+13..18. Prefer below
	# it, with side alternatives only if another badge/face/hud is in the way.
	var best:=Vector2.ZERO
	var score:=INF
	var extent:=Vector2.ONE*(diameter+5.)
	for delta:Vector2 in [Vector2(0,30),Vector2(-29,19),Vector2(29,19),Vector2(0,38),Vector2(-31,3),Vector2(31,3)]:
		var center:=foot+delta
		var point:=center.clamp(extent*.5+Vector2.ONE,view.board.size-extent*.5-Vector2.ONE)
		var r:=Rect2(point-extent*.5,extent)
		var cost:=point.distance_to(center)*4.+absf(delta.y-30.)*.55+absf(delta.x)*.12
		for q:Rect2 in taken:cost+=r.intersection(q).get_area()*8.
		for g:Dictionary in m.state.battle.guardians:
			if g.hp<=0:continue
			var heel:Vector2=m.pad_position(g.pad)
			var face:=Rect2(heel-Vector2(15,42),Vector2(30,25))
			if view.has_method("m2_actor_geometry"):
				var actual:Rect2=view.m2_actor_geometry(g.id).get("face",Rect2())
				if actual.has_area():face=actual
			cost+=r.intersection(face).get_area()*30.
			cost+=r.intersection(Rect2(heel+Vector2(-16,12),Vector2(32,7))).get_area()*40.
		if cost<score:score=cost;best=point
	taken.append(Rect2(best-extent*.5,extent))
	return best
