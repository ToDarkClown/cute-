extends RefCounted
## Explicit opt-in capture. No clock seizure, forced attack, or gameplay changes.
## Attach via M11_CAPTURE_ATTACK=<actor>:<0|1|2|3|4> (base,A1,A2,B1,B2).
var layer
var filter:=""
var path:=""
var cycle:=0
var serial:=0
var frames_done:Dictionary={}
var proof:Array[Dictionary]=[]
var pending:=false

func setup(owner)->void:
	layer=owner
	if DisplayServer.get_name()=="headless":return
	filter=OS.get_environment("M11_CAPTURE_ATTACK")
	path=OS.get_environment("GARDEN_GUARD_REPORT_DIR")
	if path.is_empty() or filter.is_empty():return
	if not DirAccess.dir_exists_absolute(path):filter=""

func observe(e:Dictionary,packet:Dictionary)->void:
	if filter.is_empty() or serial>=12:return
	var actor:=str(layer.ACTORS[int(e.who)])
	if filter!="*" and filter!=actor+":"+str(e.variant):return
	if filter=="*" and proof.is_empty():filter=actor+":"+str(e.variant)
	var copy:Dictionary={"actor":actor,"variant":e.variant,"phase":e.phase,"leg":e.leg,"source_id":e.source,"target_id":e.victim,"event_id":str(packet.event_id),"amount":e.amount,"from":[e.a.x,e.a.y],"to":[e.b.x,e.b.y],"clock":layer.clock}
	if proof.size()<48:proof.append(copy)
	e["capture_key"]=actor+"_"+str(e.variant)+"_"+str(e.phase)
	if str(e.phase)=="cast":cycle+=1
	# never output more than two casts per run; receipt-only phases are still allowed
	if cycle>2 and str(e.phase)=="cast":e.erase("capture_key")
	write_report()

func after_draw(e:Dictionary,t:float)->void:
	if filter.is_empty() or pending or serial>=12 or not e.has("capture_key"):return
	var which:=0 if t<.23 else 1 if t<.70 else 2
	var key:=str(e.capture_key)+"-"+str(which)
	if frames_done.has(key):return
	frames_done[key]=true;pending=true
	RenderingServer.frame_post_draw.connect(save.bind(key),CONNECT_ONE_SHOT)

func save(key:String)->void:
	pending=false
	if not is_instance_valid(layer) or not layer.is_inside_tree():return
	var im:Image=layer.get_viewport().get_texture().get_image()
	if im==null or im.is_empty():return
	var file:="m11-attack-native-%02d-%s.png"%[serial,key]
	var err:=im.save_png(path.path_join(file))
	if err==OK:frames_done[key]=file;serial+=1
	else:frames_done.erase(key)
	write_report()

func write_report()->void:
	var f:=FileAccess.open(path.path_join("m11-attack-native.json"),FileAccess.WRITE)
	if f!=null:
		f.store_string(JSON.stringify({"source":"native M11 live receipt renderer, not the controlled gallery","filter":filter,"frame_count":serial,"receipts":proof,"frames":frames_done}, "\t"))
		f.close()
