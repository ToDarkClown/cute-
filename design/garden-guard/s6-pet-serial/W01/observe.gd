extends SceneTree
## Offline W01 contract; the project scene never starts.
const G = preload("rectangles.gd")
const LOGICAL := Vector2i(236,200)
const PIVOT := Vector2(103,169)
const BODY := {"claude":Vector2(84,84),"bigmouth":Vector2(112,84),"healer":Vector2(102,104),"fog":Vector2(108,78),
	"bell":Vector2(78,104),"longneck":Vector2(94,105),"deepseek":Vector2(72,93),"mushroom":Vector2(109,104)}
var matrix_count := 0
var checks := 0
var errors := []
var charts := []
var counts := {}
var random_cases := 0
var candidate_pixels := 0

func check(passed: bool, why: String) -> void:
	checks += 1
	if not passed and errors.size()<12:
		errors.append(why)

func actor(scale: float, id: String = "claude") -> Dictionary:
	return G.actor(Vector2i(Vector2(LOGICAL)*scale), LOGICAL, PIVOT, BODY[id])

func box(id: int, kind: String, rect: Rect2i) -> Dictionary:
	return {"id":id, "kind":kind, "rect":rect}

func pair(v) -> Array:
	return [v.x,v.y]

func rect(r: Rect2i) -> Array:
	return [r.position.x,r.position.y,r.size.x,r.size.y]

func record(tag: String, screen: Rect2i, work: Rect2i, items: Array, start: Vector2, shape: Dictionary, pose: Dictionary, expected: String) -> void:
	var status: String = pose.get("side",pose.get("reason","error"))
	check(status==expected,tag+" wanted "+expected+" got "+status)
	var row := {"case":tag,"screen":rect(screen),"work":rect(work),"items":[],"from":pair(start),"gap":shape.gap,"outcome":status}
	for obj in items:
		row.items.append({"id":obj.id,"kind":obj.kind,"rect":rect(obj.rect),"avoid":rect(obj.rect.grow(shape.gap))})
	if pose.ok:
		row.foot=pair(pose.foot)
		row.canvas=rect(pose.canvas)
		row.body=rect(pose.body)
		row.cost=pose.cost
	charts.append(row)

func fixture(tag: String, screen: Rect2i, work: Rect2i, items: Array, start: Vector2, shape: Dictionary, expected: String) -> Dictionary:
	var pose := G.propose(work,items,1,9,start,shape)
	record(tag,screen,work,items,start,shape,pose,expected)
	return pose

func examples() -> void:
	var screen := Rect2i(-1280,-128,1280,800)
	var work := Rect2i(-1280,-128,1280,752)
	var window := box(1,"window",Rect2i(-786,30,364,430))
	var small := box(2,"icon",Rect2i(-942,180,64,68))
	var start := Vector2(-1130,224)
	var shape := actor(1)
	var a := fixture("negative",screen,work,[window],start,shape,"left")
	check(a.ok and a.foot==Vector2(-927,224),"off-center anchor and signed coordinates")
	if not a.ok:
		return
	var b := fixture("shift",screen,work,[window,small],start,shape,"left")
	check(b.ok and b.canvas.end.y==small.rect.position.y-shape.gap,"obstacle end not arbitrary center sample")
	check(not G.recheck(a,work,[window,small],9,shape),"new blocker revokes even with unchanged stamp")
	check(G.recheck(a,work,[window],9,shape),"unchanged reservation")
	check(not G.recheck(a,work,[box(1,"icon",window.rect)],9,shape),"reused token changed kind")
	check(not G.recheck(a,work,[window],10,shape),"generation changed")
	check(not G.recheck(a,work,[],9,shape),"removed current token")
	check(not G.recheck(a,work,[box(1,"window",Rect2i(-786,30,390,430))],9,shape),"same edge resized target")
	check(not G.recheck(a,work,[window],9,actor(1.25)),"scaled client")
	check(not G.recheck(a,work.grow(-1),[window],9,shape),"taskbar changed")
	check(not G.recheck(a,work,[box(1,"window",Rect2i(-760,30,364,430))],9,shape),"moved target")
	check(G.zone(a,a.body.get_center())=="body_box","solid proxy")
	check(G.zone(a,a.canvas.position)=="margin_unknown","margin not automatically transparent")
	check(G.zone(a,a.body.end)=="margin_unknown","half-open body bounds")
	check(G.zone(a,a.canvas.end)=="outside" and G.zone(a,window.rect.get_center())=="outside","target outside entire canvas")
	fixture("removed",screen,work,[small],start,shape,"removed")
	fixture("overlap",screen,work,[window,box(2,"window",Rect2i(-530,283,336,222))],start,shape,"overlap")
	var icon := box(1,"icon",Rect2i(-964,148,70,70))
	var upper := Rect2i(-1280,-64,1280,736)
	var c := fixture("icon",screen,upper,[icon],Vector2(-382,203),actor(1.25,"fog"),"right")
	check(c.ok and c.foot==Vector2(-755.25,203.25),"fractional foot in 125 percent icon scene")
	check(c.ok and not G.recheck(c,upper,[],9,actor(1.25,"fog")),"removed icon")
	var narrow := Rect2i(0,0,740,458)
	var panels := [box(1,"window",Rect2i(172,112,410,245))]
	fixture("no_edge",narrow,narrow,panels,Vector2(156,258),shape,"no_edge")
	var tiny := Rect2i(0,0,590,344)
	var right := Rect2i(0,0,540,344)
	var d := fixture("exact_fit",tiny,right,[box(1,"window",Rect2i(244,12,296,311))],Vector2(104,190),shape,"left")
	check(d.ok and d.canvas.position.x==0,"exact width fits")
	fixture("one_px_short",tiny,right,[box(1,"window",Rect2i(243,12,297,311))],Vector2(104,190),shape,"no_edge")
	for bad in [[window,window],[box(1,"icon",Rect2i(64,0,-5,0))],[box(0,"icon",work)]]:
		check(G.propose(work,bad,1,9,start,shape).reason=="invalid","invalid input")
	check(G.propose(work,[box(1,"icon",Rect2i(-33,180,68,68))],1,9,start,shape).reason=="partial","straddling display")
	check(G.propose(work,[box(1,"avoid",work)],1,9,start,shape).reason=="removed","non-target keepout")
	check(G.propose(work,[window],1,9,Vector2.INF,shape).reason=="invalid","nonfinite origin")
	check(G.propose(work,[window],1,9,start,{}).reason=="invalid","missing shape")
	check(G.actor(Vector2i(0,200),LOGICAL,PIVOT,BODY.fog).is_empty(),"zero extent")
	check(G.actor(LOGICAL,LOGICAL,PIVOT,Vector2(800,60)).is_empty(),"body too wide")

func scale_matrix() -> void:
	var n := 0
	for id: String in BODY:
		for scale in [.5,.75,1.0,1.25,1.5,2.0,3.0,1.15]:
			var shape := actor(scale,id)
			check(not shape.is_empty() and shape.body.size.x>=floori(BODY[id].x*shape.extent.x/236.0), "size "+id)
			var actual: float = shape.extent.x/236.0
			check(shape.anchor.is_equal_approx(PIVOT*actual),"single scale "+id)
			for bar in [0,1,2,3]:
				for dpi in [1.0,1.25,1.5,2.0]:
					# Supply physical monitor/work offsets. Never apply the display scale twice.
					var origin := Vector2i(-2480,-1217) if bar in [0,2] else Vector2i(0,0)
					var work := Rect2i(origin,Vector2i(2480,1536)).grow_side(bar,-roundi(48*dpi))
					var icon := box(1,"icon",Rect2i(origin+Vector2i(1120,671),Vector2i(64,64)))
					var start := Vector2(origin+Vector2i(520,720))
					var pose := G.propose(work,[icon],1,3,start,shape)
					check(pose.ok and pose.side=="left", "taskbar and scale "+id+str(scale)+"/"+str(bar))
					if not pose.ok:
						continue
					check(work.encloses(pose.canvas) and pose.canvas.encloses(pose.body),"containment")
					check(pose.canvas.end.x+shape.gap==icon.rect.position.x and pose.foot.y>=icon.rect.position.y and pose.foot.y<icon.rect.end.y,"clearance")
					var effective := Vector2(pose.canvas.position) + PIVOT*actual
					check(pose.foot.distance_to(effective)<.001 and Vector2i((pose.foot-PIVOT*actual).round())==pose.canvas.position,"anchor round trip")
					var offset := Vector2i(3000,-411)
					var translated := box(1,"icon",Rect2i(icon.rect.position+offset,icon.rect.size))
					var twin := G.propose(Rect2i(work.position+offset,work.size),[translated],1,3,start+Vector2(offset),shape)
					check(twin.ok and twin.canvas.position==pose.canvas.position+offset and twin.body.position==pose.body.position+offset and twin.foot.distance_to(pose.foot+Vector2(offset))<.001,"origin independent")
					n+=1
	matrix_count=n



func bars() -> void:
	for dpi in [1.0,1.25,1.5,2.0]:
		for side in [0,1,2,3]:
			# Without an inset exactly one canvas fits at the indicated side.
			# Any taskbar on that side must rule the station out completely.
			var area := Rect2i(-1307,-652,1048,856)
			var t := area.grow_side(side, -244 if side in [0,2] else -208)
			var target := [box(1,"window",t)]
			var here := Vector2(area.get_center())
			var full := G.propose(area,target,1,9,here,actor(1))
			check(full.ok and full.side==["left","top","right","bottom"][side],"unpadded edge")
			var reduced := area.grow_side(side,-roundi(48*dpi))
			var denied := G.propose(reduced,target,1,9,here,actor(1))
			check(not denied.ok and denied.reason=="no_edge" and not denied.has("foot"),"taskbar blocks edge")

# Independent oracle: step every integral canvas position along each side,
# test work bounds and pairwise interval separation directly, never call G.
func oracle(work: Rect2i, items: Array, start: Vector2, shape: Dictionary) -> Dictionary:
	var t: Rect2i = items[0].rect
	for i in range(1,items.size()):
		if t.intersects(items[i].rect):
			return {"ok":false,"reason":"overlap"}
	var answer := {"ok":false,"reason":"no_edge"}
	var size: Vector2i=shape.extent
	var gap: int=shape.gap
	var p:= Vector2i.ZERO
	for edge in ["left","right","top","bottom"]:
		var axis:=1 if edge in ["left","right"] else 0
		match edge:
			"left": p.x=t.position.x-size.x-gap
			"right": p.x=t.end.x+gap
			"top": p.y=t.position.y-size.y-gap
			"bottom": p.y=t.end.y+gap
		for i in range(work.position[axis],work.end[axis]-size[axis]+1):
			candidate_pixels+=1
			p[axis]=i
			var foot: Vector2=Vector2(p)+shape.anchor
			if foot[axis]<t.position[axis] or foot[axis]>=t.end[axis]:
				continue
			if p.x<work.position.x or p.y<work.position.y or p.x+size.x>work.end.x or p.y+size.y>work.end.y:
				continue
			var allowed:=true
			for item in items:
				var r: Rect2i=item.rect
				if p.x+size.x+gap>r.position.x and p.y+size.y+gap>r.position.y and r.end.x+gap>p.x and r.end.y+gap>p.y:
					allowed=false
					break
			if allowed:
				var cost:=foot.distance_squared_to(start)
				if not answer.ok or cost<answer.cost:
					answer={"ok":true,"side":edge,"foot":foot,"cost":cost}
	return answer

func enumerate_cases() -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=17011
	for k in 384:
		var area:=Rect2i(rng.randi_range(-1700,120),rng.randi_range(-830,195),rng.randi_range(320,1200),rng.randi_range(260,890))
		var extent:=Vector2i(rng.randi_range(16,300),rng.randi_range(14,249))
		var point:=area.position+Vector2i(rng.randi_range(0,area.size.x-extent.x),rng.randi_range(0,area.size.y-extent.y))
		var target: Rect2i=Rect2i(point,extent)
		var items := [box(1,"window" if k%2 else "icon",target)]
		for j in rng.randi_range(0,6):
			var pos:=Vector2i(rng.randi_range(area.position.x-40,area.end.x),rng.randi_range(area.position.y-40,area.end.y))
			items.append(box(j+2,"avoid",Rect2i(pos,Vector2i(rng.randi_range(8,185),rng.randi_range(8,139)))))
		var shape := actor([.5,.75,1.0,1.25,1.5,2.0,3.0,1.15][k%8])
		var start:=Vector2(area.position+Vector2i(rng.randi_range(0,area.size.x-1),rng.randi_range(0,area.size.y-1)))
		var want:=oracle(area,items,start,shape)
		var got:=G.propose(area,items,1,3,start,shape)
		var result:String=got.get("side",got.get("reason","error"))
		counts[result]=counts.get(result,0)+1
		random_cases+=1
		var label:=str(k)+": "+str(want)+" vs "+str(got)
		check(got.ok==want.ok and got.get("side")==want.get("side") and got.get("reason")==want.get("reason"),label)
		check(got.get("foot")==want.get("foot") and got.get("cost")==want.get("cost"),label)
		items.reverse()
		check(G.propose(area,items,1,3,start,shape)==got,"order invariance "+label)
		if got.ok:
			check(G.recheck(got,area,items,3,shape),"stable "+label)
			check(not G.recheck(got,area,items,0,shape),"stale "+label)
		else:
			check(not got.has("foot") and not got.has("canvas"),"no ghost "+label)
	for bucket in ["left","right","top","bottom","no_edge","overlap"]:
		check(int(counts.get(bucket,0))>2,"sample "+bucket)

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or args[1]!="--test-user" or not args[0].ends_with("result.json"):
		quit(2)
		return
	examples()
	scale_matrix()
	bars()
	enumerate_cases()
	check(matrix_count==1024 and random_cases==384 and charts.size()==8, "fixture completeness")
	var result := {"assertions":checks, "failures":errors, "cases":charts, "matrix":matrix_count, "compared":random_cases,
		"oracle_px":candidate_pixels,"distribution":counts,"seed":17011,"actors":BODY}
	var out:=FileAccess.open(args[0],FileAccess.WRITE)
	if out==null:
		quit(2)
		return
	out.store_string(JSON.stringify(result,"  ")+"\n")
	out.close()
	print("W01 ",checks," checks; failures ",errors," matrix ",matrix_count," oracle ",counts," pixels ",candidate_pixels)
	quit(0 if errors.is_empty() else 1)
