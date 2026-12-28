extends Node2D
## M11 board-space attack pass. Receipts in, pixels out. No model and no input.
const Brush=preload("res://tests/m11_attack_brush.gd")
const ACTORS=["bigmouth","healer","fog","bell","deepseek","claude","longneck","mushroom"]
const BRANCHES=[
	["bigmouth_bump","bigmouth_cover"],["healer_relay","healer_leaf"],
	["fog_corridor","fog_runner"],["bell_duet","bell_watch"],
	["deepseek_rebound","deepseek_pool"],["claude_fold","claude_trap"],
	["longneck_pierce","longneck_snipe"],["mushroom_burst","mushroom_mat"]]
const PHASES=["cast","hit","secondary","heal","shield","absorb","zone","buff","control"]
const TRANSIT=[.22,.34,.43,.31,.35,.38,.24,.45]
const Capture=preload("res://tests/m11_attack_capture.gd")
var observer
var active:Array[Dictionary]=[]
var seen:Dictionary={}
var tombstone:Array[String]=[]
var clock:=0.
var speed:=1.
var calm:=false
var halted:=false
var manual:=false
var counters:Dictionary={}
var flights:Dictionary={}
static var shared_atlas:Texture2D

func _ready()->void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	prepare_atlas()
	if not manual and not OS.get_environment("M11_CAPTURE_ATTACK").is_empty():
		observer=Capture.new();observer.setup(self)
	set_process(not active.is_empty())

static func prepare_atlas()->Texture2D:
	if shared_atlas!=null:return shared_atlas
	var path:="res://tests/m11_fx/attack_atlas.svg"
	if ResourceLoader.exists(path,"Texture2D"):
		shared_atlas=load(path) as Texture2D
	if shared_atlas==null:
		var img:=Image.new()
		if img.load_svg_from_string(FileAccess.get_file_as_string(path))==OK:
			shared_atlas=ImageTexture.create_from_image(img)
	return shared_atlas

func set_motion(multiplier:float,reduced:bool)->void:
	speed=clampf(multiplier,.15,8.)
	calm=reduced

func set_battle_paused(on:bool)->void:
	halted=on
	set_process(not on and not manual and not active.is_empty())

func clear_events()->void:
	active.clear();seen.clear();tombstone.clear();flights.clear();counters.clear()
	clock=0.;queue_redraw();set_process(false)

static func xy(p)->Vector2:
	if p is Vector2:return p
	if p is Vector2i:return Vector2(p)
	if p is Array and p.size()>=2:return Vector2(float(p[0]),float(p[1]))
	return Vector2.INF

static func variant_for(index:int,route:String,tier:int)->int:
	if tier==0:return 0
	var branch:int=BRANCHES[index].find(route)
	if branch<0 or tier<1 or tier>2:return -1
	return tier+branch*2

func push_event(packet:Dictionary)->bool:
	var actor:=str(packet.get("actor",""))
	var who:int=ACTORS.find(actor)
	if who<0:return false
	var stage:=int(packet.get("tier",0))
	var variant:=variant_for(who,str(packet.get("route","")),stage)
	var phase:=str(packet.get("phase",""))
	if variant<0 or not PHASES.has(phase):return false
	var a:=xy(packet.get("origin"));var b:=xy(packet.get("target"))
	if not a.is_finite() or not b.is_finite():return false
	if not packet.has("event_id"):return false
	var origin_id:=str(packet.get("source_id",""))
	var victim:=str(packet.get("target_id",""))
	var key:="%s:%s:%s:%s:%s"%[actor,origin_id,str(packet.event_id),phase,victim]
	if seen.has(key):return false
	seen[key]=true;tombstone.append(key)
	if tombstone.size()>4096:
		for i in range(1024):seen.erase(tombstone[i])
		tombstone=tombstone.slice(1024)
	var dur:float=TRANSIT[who] if phase=="cast" else (.48 if phase in ["zone","shield","buff","heal"] else .32)
	if packet.has("duration"):dur=clampf(float(packet.duration),.065,1.25)
	var wait:=clampf(float(packet.get("delay",0.)),0.,1.25)
	var sync_key:=origin_id+":"+victim
	if phase=="cast":flights[sync_key]=clock+wait+dur
	elif phase in ["hit","heal","buff","shield","control"] and bool(packet.get("sync_cast",true)):
		wait=maxf(wait,clampf(float(flights.get(sync_key,clock))-clock,0.,1.25))
	# Route follow-ups/absorption are event-only. Never borrow another projectile's timer.
	var pts:Array[Vector2]=[]
	for pos in packet.get("points",[]):
		var p:=xy(pos)
		if p.is_finite():pts.append(p)
	var e:Dictionary={"who":who,"variant":variant,"phase":phase,"leg":str(packet.get("leg","")),"a":a,"b":b,"points":pts,"age":-wait,"duration":dur,"source":origin_id,"victim":victim,"radius":float(packet.get("radius",0.)),"amount":float(packet.get("amount",0.)),"aiming":bool(packet.get("aiming",false)),"enemy":str(packet.get("enemy",""))}
	if observer!=null:observer.observe(e,packet)
	active.append(e)
	var bucket:="%s/%d/%s"%[actor,variant,phase]
	counters[bucket]=int(counters.get(bucket,0))+1
	set_process(not halted and not manual);queue_redraw()
	return true

func advance(dt:float)->void:
	if halted:return
	clock+=dt
	var dst:=0
	for i in active.size():
		var e:Dictionary=active[i]
		e.age=float(e.age)+dt
		if float(e.age)>=float(e.duration):continue
		active[dst]=e;dst+=1
	active.resize(dst)
	if active.is_empty():
		flights.clear()
		set_process(false)
	queue_redraw()

func _process(dt:float)->void:
	# Short holds on high speed stay visible; does not change tick, damage or input.
	advance(dt*minf(speed,1.65))

func _draw()->void:
	if shared_atlas==null:return
	for e in active:
		if float(e.age)<0.:continue
		var t:=clampf(float(e.age)/float(e.duration),0.,1.)
		Brush.paint(self,shared_atlas,e,t,calm)
		if observer!=null:observer.after_draw(e,t)
