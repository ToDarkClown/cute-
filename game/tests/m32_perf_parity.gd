extends "res://tests/m3_battle_matrix.gd"
const Opt=preload("res://tests/m32_perf_clock.gd")
const Overlap=preload("res://tests/m2_g134_occlusion.gd")
const Mask=preload("res://tests/m2_g134_frame_masks.gd")
var comparisons_live:Array=[]
func receipt(m,b:Dictionary,wi:int)->Array:
	var r:=super.receipt(m,b,wi)
	# Ordered logical content; exclude machine-clock animations and run ID.
	var stream:Array=[]
	for e:Dictionary in m.events:
		stream.append([e.kind,e.get("from",-1),e.get("to",-1),e.get("id",-1),e.get("actor",""),e.get("amount",0),e.get("damage",0),e.get("target_ids",[]),e.get("position",[])])
	r.append(stream);r.append(m.paid);r.append(b.get("projectiles",[]).hash())
	return r

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args or DisplayServer.get_name()!="headless":quit(2);return
	var top:=""
	for k in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var d:=OS.get_environment(k).replace("\\","/").simplify_path()
		if not DirAccess.dir_exists_absolute(d) or d.get_file().to_upper()!=k or d.get_base_dir().get_base_dir().nocasecmp_to(workspace_tmp())!=0 or not d.get_base_dir().get_file().begins_with("s5_m32_perf_parity_") or (top!="" and top!=d.get_base_dir()):quit(2);return
		top=d.get_base_dir()
	target_file=args[0].replace("\\","/").simplify_path()
	if target_file.get_file()!="m32_perf_parity.json" or not target_file.to_lower().begins_with(workspace_tmp().to_lower()+"/checks/"):quit(2);return
	for tag in ["S0","S3","S3i"]:
		var arm:Array=[tag,tag!="S0","L" if tag=="S0" else "N","base",0]
		var last:Array=[];var old:Dictionary={}
		for enabled in [false,true]:
			Opt.enabled=enabled
			var result:=fight(arm)
			var snaps:Array=traces.get(result.label,[])
			verify(not snaps.is_empty(),"ordered ticks present: "+tag)
			var key:=[result.phase,result.end_hp,result.end_food,result.paid_gold,result.chest_left,result.total_ticks]
			if not enabled:last=snaps;old={"result":key}
			else:
				var mismatch:=-1
				for t in mini(last.size(),snaps.size()):
					if last[t]!=snaps[t]:mismatch=t;break
				verify(last.size()==snaps.size() and mismatch<0 and old.result==key,"native ordered events/targets/HP/coins and settlement unchanged: "+tag)
				comparisons_live.append({"map":tag,"ticks":snaps.size(),"first_delta":mismatch,"old":old.result,"new":key})
	var oc:=Overlap.new()
	# Real nonempty alpha bitmaps independent of the headless rendering server.
	var rows:=PackedInt32Array()
	for y in Mask.N:
		var bits:=0
		for x in Mask.N:
			if (x*y+3*x+y)%9>3:bits|=1<<x
		rows.append(bits)
	var rc:=Rect2(-24,-24,48,48)
	var payload:Dictionary={"rows":rows,"size":Vector2(48,48)}
	var src:Dictionary={"data":payload,"inv":Transform2D(0,Vector2(24,24)),"bounds":rc}
	var pairs:=0;var positives:=0
	for i in 120:
		var tf:=Transform2D(float(i%7)*.06,Vector2((i%13)-6,floori(i/13.0)-4))
		if i%5==0:tf.origin.x+=60.0
		var flip:=Transform2D(Vector2(-1 if i%2==0 else 1,0),Vector2(0,-1 if i%3==0 else 1),Vector2(24 if i%2==0 else -24,24 if i%3==0 else -24))
		var mat:=tf*flip
		var sample:Dictionary={"data":payload,"inv":mat.affine_inverse(),"bounds":tf*rc}
		var face:=Rect2(-9+i%4,-11,24,21)
		var expected:=oc._contact(src,sample,face)
		if not expected.is_empty():positives+=1
		verify(expected==oc._contact_fast(src,sample,face),"same nontrivial sampled face coverage "+str(i));pairs+=1
	verify(positives>60 and positives<120,"mix of real face cuts and disjoint negatives")
	var f:=FileAccess.open(target_file,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"timing":"new" if "--m32-timing" in args else "legacy","complete":true,"failures":failures,"battles":comparisons_live,"coverage_pair_tests":pairs,"nonempty_coverage":positives},"\t"));f.close()
	quit(0 if failures.is_empty() else 1)
