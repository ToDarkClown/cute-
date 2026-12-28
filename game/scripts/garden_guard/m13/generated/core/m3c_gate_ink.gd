extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m3c_gate_ink.gd
## Direction art reads actual physical starting cells and path tangents; all marks
## render below actor_layer. Never write to the queue, clock or enemy position.
const Art=preload("res://scripts/garden_guard/m13/generated/core/m3c_art.gd")
const THEMES=["","spring","summer","autumn","forest","snow","ancient"]
const PREFIX="02_spawn/"
const LANE_INK=[Color("#69362b"),Color("#24534d"),Color("#59416b"),Color("#64471f")]
const CARD=Vector2(25,25)
static func rect(p:Vector2,size:Vector2,anchor:=Vector2(.5,.5))->Rect2:
	return Rect2(p-size*anchor,size)

static func mark(n:CanvasItem,tex:Texture2D,area:Rect2,tint:=Color.WHITE)->void:
	if tex:n.draw_texture_rect(tex,area,false,tint)

static func geometry(lay:Dictionary,theme_id:String="")->Array:
	var seen:Dictionary={};var ports:Array=[]
	var theme:String=theme_id if not theme_id.is_empty() else THEMES[int(lay.get("zone",3))]
	for i in lay.lane_meta.size():
		var r:Dictionary=lay.lane_meta[i];var c:Vector2i=r.start_cell
		if seen.has(c):
			ports[int(seen[c])].lanes.append(i)
			continue
		var p:=Vector2(60+56*c.x,88+56*c.y)
		var d:=Vector2(r.first_dir).normalized()
		var side:String=r.entrance;var inner:=side=="interior"
		var index:=ports.size()
		# Set sign and inline numeral on the approach-side shoulder, outside the
		# 54 px carriageway. Internal caves are ground marks rather than walls.
		var normal:=Vector2(-1.,0.) if side=="north" or side=="south" else Vector2(0.,-1.)
		var foot:=p-d*18.+normal*38.
		# P06's automatic sluice already labels both inlets above the road.
		# Use the opposite shoulder, with the entire sign clear of the road.
		if lay.get("sample","")=="P06" or lay.get("special",{}).get("kind","")=="sluice":foot=p-d*18.+Vector2(0,61)
		var body:=rect(p,Vector2(48,44),Vector2(.5,.54)) if inner else rect(foot,Vector2(36,36),Vector2(.50,.86))
		var badge:=foot+Vector2(-18,0) if side=="north" or side=="south" else foot+Vector2(20,-14)
		if inner:
			# The projected 25px number must stay off the actor's standing body;
			# on P07 both northbound tunnel badges sit to their right, not overhead.
			badge=p+Vector2(38,3) if absf(d.y)>.5 else p+Vector2(-d.x*22.,32.)
		# Stay inside the preview viewport including the southeast edge.
		badge=badge.clamp(Vector2(14,14),Vector2(946,526))
		var stem:=PREFIX+"interior/spawn_interior_"+theme if inner else PREFIX+"edge/"+theme+"/spawn_edge_"+theme+"_"+side
		var one:={"number":index+1,"cell":c,"point":p,"dir":d,"mouth":inner,"body":body,"plate":rect(badge,CARD),"marker":p+d*18.0,
			"lanes":[i],"art":stem,"idle":stem if inner else stem+"_dormant"}
		seen[c]=index;ports.append(one)
	return ports

static func _ports(v,lay:Dictionary)->Array:
	var memo=v.m3_base_marks
	if not is_instance_valid(memo):return []
	if not memo.has_meta("m3c_gate_row") or memo.get_meta("m3c_gate_rev","")!=str(lay.revision):
		memo.set_meta("m3c_gate_row",geometry(lay,v.m3c_region()));memo.set_meta("m3c_gate_rev",str(lay.revision))
	return memo.get_meta("m3c_gate_row")

static func live_port(r:Dictionary,live:PackedInt32Array)->bool:
	for i:int in r.lanes:
		if i in live:return true
	return false

# The queue cursor belongs to the real battle. Only the past 0.6s of that
# queue is relevant for a ground ripple. Special mid-road ambushes are not
# physically born from a gate.
static func recent(v,r:Dictionary)->int:
	var b:Dictionary=v.app.model.state.battle
	if b.phase!="battle":return -1
	var now:int=b.tick
	for i in range(mini(int(b.spawn_cursor),v.m3_queue.size())-1,-1,-1):
		var row:Dictionary=v.m3_queue[i]
		var dt:=now-int(row.at_tick)
		if dt>11:break
		if dt>=0 and int(row.lane) in r.lanes and not row.has("ambush_progress"):return dt
	return -1

static func paint(n:CanvasItem,v,lay:Dictionary,live:PackedInt32Array,pulse:float,static_pass:bool)->void:
	var quiet:bool=v.app.model.state.settings.reduced_motion
	var combat:bool=v.app.model.state.battle.phase=="battle"
	var frame:int=int(v.app.model.state.battle.tick)/2 if combat else floori(pulse*14.5)
	for r:Dictionary in _ports(v,lay):
		var lit:=live_port(r,live)
		var p:Vector2=r.point;var d:Vector2=r.dir
		if not static_pass:
			var since:=recent(v,r)
			if since>=0:
				var rip:Texture2D=Art.frame(PREFIX+"spawn_active_flow_sheet",0 if quiet else since/2)
				mark(n,rip,rect(p,Vector2(62,55)),Color(1,1,1,.9))
			elif lit:
				var tex:Texture2D=Art.tex(PREFIX+"spawn_warn_ring") if quiet else Art.frame(PREFIX+"spawn_warn_pulse_sheet",posmod(frame,8))
				mark(n,tex,rect(p,Vector2(58,51)),Color(1,1,1,.96))
			continue
		mark(n,Art.tex(r.art if lit else r.idle),r.body)
		if r.mouth and not lit:mark(n,Art.tex(PREFIX+"spawn_state_dormant_veil"),r.body,Color(1,1,1,.58))
		if r.mouth:
			# Upright roof does not spin on the ground; this exits the real
			# tunnel in first_dir and is independent of the actor graphic.
			n.draw_set_transform(r.marker,d.angle())
			mark(n,Art.tex(PREFIX+"spawn_dir_marker"),rect(Vector2.ZERO,Vector2(17,17)),Color(1,1,1,1.0 if lit else .63))
			n.draw_set_transform(Vector2.ZERO)
		var id:int=r.number
		var token:=PREFIX+("spawn_plate_lane_%d"%id if lit else "spawn_plate_dormant")
		mark(n,Art.tex(token),r.plate)
		var color:Color=LANE_INK[(id-1)%4] if lit else Color("#605c55")
		var pt:Vector2=r.plate.position+Vector2(0,18)
		n.draw_string(v.app.ui_theme.default_font,pt,str(id),HORIZONTAL_ALIGNMENT_CENTER,CARD.x,14,color)
