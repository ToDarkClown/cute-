extends SceneTree
## No fabricated hits, grain, XP, forced cards or enemy state. C is replayed
## through the established growth ledger in a new local slot, not a human run.
const Factory=preload("res://scripts/garden_guard/m14/factory.gd")
const Save=preload("res://scripts/garden_guard/m14/save_store.gd")
const Paths=preload("res://scripts/garden_guard/m14/save_path.gd")
const CFixture=preload("res://tests/campaign_level_fixture.gd")
const Rosters=preload("res://tests/m45_roster_trial.gd")
const Codex=preload("res://scripts/garden_guard/m14/generated/core/campaign_codex/catalog.gd")
const Words=preload("res://scripts/garden_guard/campaign_player_words.gd")
const Draft=preload("res://scripts/garden_guard/m14/generated/core/m8_draft_rules.gd")

const Retry=preload("res://tests/m10_retry_witness.gd")
const Raid=preload("res://scripts/garden_guard/s7_counterraid.gd")
const Card=preload("res://scripts/garden_guard/m14/generated/core/m9_guard_card_data.gd")
const Stock=preload("res://scripts/garden_guard/s5_cosmetics.gd")
const Visuals=preload("res://scripts/garden_guard/s5_cosmetic_visuals.gd")
const F1=preload("res://scripts/garden_guard/m14/generated/core/m12_corgi_library.gd")
const Forms=preload("res://scripts/garden_guard/m14/generated/core/m12_form_view.gd")
class SingleLane extends RefCounted:
	var amount:=1
	var m8_reach_cache:Dictionary={}
	var logical_lanes:Array=[PackedVector2Array([Vector2(0,0),Vector2(100,0)])]
	var state={"battle":{"guardians":[{"id":1,"actor":"bigmouth","pad":0,"hp":50}]}}
	func m8_forecast()->Dictionary:return {0:{"_total":amount,"slime":amount}}
	func map_data()->Dictionary:return {}
	func guardian_stats(_g:Dictionary)->Dictionary:return {"radius":20}
	func route_info(_id:String)->Dictionary:return {"actor":"bigmouth"}
	func pad_position(pad:int)->Vector2:return Vector2(15,0) if pad==0 else Vector2(15,70)

class FieldObserver extends "res://tests/m67_evolution_evidence.gd":
	var hits:Array=[]
	var absorbed:=0
	func annotate(model,event:Dictionary,details:Dictionary={})->void:
		super.annotate(model,event,details)
		if event.kind in ["m16_shoulder","m16_charge_wave","m16_shield_bash","m16_heavy_bash"]:
			# Keep the actual event object: settled() adds secondary losses and
			# shield grants immediately after emitting this primary-hit cue.
			hits.append(event)
		elif event.kind=="m16_guard_absorb":absorbed+=int(event.amount)
	func receipt()->Dictionary:
		var by_form:Dictionary={}
		var first:Array=[]
		for ev:Dictionary in hits:
			var key:String=str(ev.route)+"/"+str(ev.tier)
			if not by_form.has(key):by_form[key]={"contacts":0,"primary_actual_hp":0,"tail_actual_hp":0,"shield_received":0}
			var row:Dictionary=by_form[key]
			row.contacts+=1
			row.primary_actual_hp+=int(ev.get("m16_primary_lost",0))
			row.tail_actual_hp+=int(ev.get("m16_rear_hp",0))
			row.shield_received+=int(ev.get("m16_guard",0))
			if first.size()<16:first.append({"wave":ev.wave,"tick":ev.tick,"guard":ev.id,"enemy":ev.target,"route":ev.route,"tier":ev.tier,"action":ev.kind,"hp_lost":ev.get("m16_primary_lost",0),"tail_hp_lost":ev.get("m16_rear_hp",0),"shield_received":ev.get("m16_guard",0)})
		return {"distinct_third_hits":hits.size(),"own_bash_shield_absorbed":absorbed,"by_form":by_form,"first_actual_hits":first,"scope":"primary HP includes the basic attack; do not add it to ordinary attack damage. Shield granted and absorbed are different."}

var checks:Array=[]
var failed:Array=[]
var run_data:Dictionary={}
var growth:Dictionary={}
var selected_gid:="G134"
var mode:="words"
var m
var store=Save.new()
var output:=""

func _initialize()->void:
	if DisplayServer.get_name()!="headless" or not OS.get_cmdline_user_args().has("--test-user") or Paths.roots(true).has("error"):
		quit(2);return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--m16r-check="):mode=a.trim_prefix("--m16r-check=")
		if a.begins_with("--m16r-gid="):selected_gid=a.trim_prefix("--m16r-gid=")
	if mode not in ["words","field","loss","wardrobe"] or selected_gid not in ["G134","G227","G291"]:
		quit(2);return
	var tmp:=ProjectSettings.globalize_path("res://").replace("\\","/").trim_suffix("/").get_base_dir()+"/tmp/checks/"
	output=OS.get_environment("GG_M16R_EVIDENCE").replace("\\","/").simplify_path()
	if not output.to_lower().begins_with(tmp.to_lower()) or not DirAccess.dir_exists_absolute(output):quit(2);return
	Engine.set_meta("garden_guard_player",true)
	Engine.set_meta("garden_guard_m14_campaign",true)
	call_deferred("run")

func _record(row:Dictionary)->void:growth=row.duplicate(true)
func verify(ok:bool,id:String,seen:Variant=null)->void:
	var row:Dictionary={"id":id,"ok":ok}
	if seen!=null:row.observed=seen
	checks.append(row)
	if not ok:failed.append(row)
func seed(model,gid:String)->bool:return CFixture.apply(self,model,gid)
func model_for(_sample:String,_band:String):return m

func word_checks()->void:
	m=Factory.build("G001")
	verify(m!=null,"real production G001",Factory.last_error)
	if m==null:return
	var codex=Codex.new()
	codex.bind_m11(m)
	var fixture=SingleLane.new()
	var help:Dictionary=codex.lookup(codex.tabs[3],"evolution")
	verify(str(help.get("tip","")).contains("选方向时还不会第三击"),"mechanics help distinguishes free choice from payment",help.get("tip"))
	for id:String in Words.CORGI_ROUTES:
		var route:Dictionary=m.route_info(id)
		var card:Dictionary=m.offer_info(id)
		var data:Dictionary=Words.CORGI_ROUTES[id]
		verify(route.get("actor")=="bigmouth","stable actor "+id)
		for k:String in ["base","up","up2"]:
			verify(route.get(k)==data[k] and codex.paths[id][k]==data[k],"live card/right click/codex projection "+id+" "+k,data[k])
		for i in 3:
			verify(Card.skill(m,{"actor":"bigmouth"},route,i)==data[["base","up","up2"][i]],"actual right-click text tier "+str(i)+" "+id)
		fixture.amount=1;fixture.state.battle.guardians[0].pad=0
		verify(Draft.allows(fixture,id,{}),"eligible with one reachable target, one corgi, no healer or thrower "+id)
		fixture.amount=0
		verify(not Draft.allows(fixture,id,{}),"no enemies: still excluded "+id)
		fixture.amount=1;fixture.state.battle.guardians[0].pad=1
		verify(not Draft.allows(fixture,id,{}),"real out-of-range lane: still excluded "+id)
		verify(str(card.get("name",""))==str(route.name),"offer name uses live direction "+id,card)
		verify(str(route.up).contains("第三") and str(route.up2).contains("第三") and not str(route.up).contains("每波"),"repeated paid return distinct from free "+id)
		verify(codex.notes.pairs[id]==data.pair,"codex optional teammate hint "+id,data.pair)
		verify(data.pulse.size()==2 and not str(data.pulse[0]).contains("每波") and data.pulse[0]!=data.pulse[1],"two distinct purchase receipts "+id,data.pulse)
	var legacy:Dictionary={"bigmouth_bump":Draft.COPY.bigmouth_bump.duplicate(),"bigmouth_cover":Draft.COPY.bigmouth_cover.duplicate()}
	verify(legacy.bigmouth_bump[4].contains("每波") and legacy.bigmouth_cover[4].contains("每波"),"archived control text retained")

func wardrobe_checks()->void:
	# Isolated affordability + real frame resources, no UI purchase claim.
	var shop=Stock.new()
	var profile:Dictionary={"coins":0,"unlocked":["bigmouth"],"growth_ranks":{}}
	Stock.install(profile);Stock.Wallet.initialize(profile,true)
	var sku:String=Stock.Wardrobe16.CUFF
	var paid:bool=shop.purchase(profile,sku)==""
	var worn:bool=shop.apply_outfit(profile,"bigmouth",{"head":sku})==""
	verify(paid and worn and profile.coins==1800,"actual isolated 4200 wallet debit via store model",profile.coins)
	if not paid or not worn:return
	var before:Dictionary=profile.duplicate(true)
	var art=F1.new()
	var visual=Visuals.new(art);art.install_wardrobe(visual)
	var owner=Node2D.new();root.add_child(owner)
	var sprite=AnimatedSprite2D.new();owner.add_child(sprite)
	var outfit:Dictionary=shop.outfit(profile,"bigmouth")
	sprite.sprite_frames=visual.frames("bigmouth","battle",outfit)
	visual.apply(sprite,"bigmouth","battle",outfit,true)
	var rig=sprite.get_meta("cosmetic_rig",null)
	verify(is_instance_valid(rig),"actual wearable rig created")
	if not is_instance_valid(rig):owner.free();return
	var measured:Array=[]
	for route:String in Words.CORGI_ROUTES:
		for tier in [1,2]:
			var name_:String=route+":"+str(tier)
			var frames_:SpriteFrames=Forms.clips(name_,true)
			verify(frames_!=null,"approved revision form "+name_)
			if frames_==null:continue
			sprite.sprite_frames=frames_
			sprite.offset=Vector2(0,-52) # match centered battle foot convention
			var tracks:Dictionary=frames_.get_meta("m16r_ear_tracks",{})
			for required:String in ["idle","m16_strike","attack","hurt","death","recover"]:
				verify(frames_.has_animation(required),"mandatory inherited/revised clip "+name_+"/"+required)
			# Cover every alias exposed through the actual SpriteFrames, not
			# just the authored PNG pose names.
			for clip:StringName in frames_.get_animation_names():
				var n:int=frames_.get_frame_count(clip)
				var points:Array=tracks.get(str(clip),[])
				verify(points.size()==n,"real per-frame ear roots "+name_+"/"+str(clip),[points.size(),n])
				if points.size()!=n:continue
				sprite.play(clip);sprite.pause()
				for i in n:
					sprite.frame=i
					var tex:=frames_.get_frame_texture(clip,i) as AtlasTexture
					var point:Vector2=points[i]
					var raw:Image=tex.get_image() if tex!=null else null
					var opaque:=false
					var xy:=Vector2i((point+Vector2(64,64)).round())
					if raw!=null:
						for x in range(-1,2):
							for y in range(-1,2):
								var pos:=xy+Vector2i(x,y)
								if Rect2i(Vector2i.ZERO,raw.get_size()).has_point(pos) and raw.get_pixelv(pos).a>.18:opaque=true
					verify(opaque,"authored ear anchor lies on actual frame ink "+name_+"/"+str(clip)+"/"+str(i),[point.x,point.y])
					for flip in [false,true]:
						sprite.flip_h=flip;rig.sync_pose()
						var want:Vector2=(point+sprite.offset)*Vector2(-1. if flip else 1.,1.)
						var shown:bool=rig.head.texture!=null and rig.head.is_visible_in_tree() and rig.head.texture==visual.equipment_texture(sku)
						var ok:bool=shown and rig.head.position.distance_to(want)<.011
						measured.append({"form":name_,"clip":clip,"frame":i,"flip":flip,"visible":shown,"position":[rig.head.position.x,rig.head.position.y],"expected":[want.x,want.y],"ok":ok})
						verify(ok,"actual paid accessory follows required animation "+name_+"/"+str(clip)+"/"+str(i)+"/"+str(flip),measured.back())
	verify(before==profile,"all actual pose changes preserve coins, ownership and equipment exactly")
	run_data={"scope":"all revised actual SpriteFrames and equipped ear-cuff rig, both facings; controlled wallet setup, no native performance or human claim","frames":measured,"balance":profile.coins}
	owner.free()

func retry_receipt(last:Dictionary)->void:
	var r:Dictionary=Retry.capture(m,last)
	run_data.retry=r
	verify(r.get("pass",false),"real defeat, exact native boundary and preserved isolated profile",r)
	var restored:Array=[]
	for id in m._instance_state:
		var rt:Dictionary=m._instance_state[id]
		restored.append([id,int(rt.get("m16_contacts",0))])
	verify(restored.all(func(row):return row[1]==0),"no failed-wave third-hit counters survive a retry",restored)

func intentional_loss()->void:
	# Normal starting resources: deliberately recruit a single corgi in a
	# legal low-coverage position. No direct mutations to HP/wave/enemy/tier.
	var b:Dictionary=m.state.battle
	var start:Vector2=m.enemy_position({"lane":0,"distance":0.0})
	var pad:=-1;var far:=-1.0
	for i in m.m1_layout().pad_to_cell.size():
		if m.placement_error("bigmouth",i)!="":continue
		var distance:float=m.pad_position(i).distance_squared_to(start)
		if distance>far:far=distance;pad=i
	var before:int=b.food
	var placed:bool=pad>=0 and m.place("bigmouth",pad)
	verify(placed,"intentionally underdefend, still pay actual recruit cost",[before,b.food,pad])
	var last:Dictionary={}
	for wi in m.level().waves.size():
		if b.phase!="prep":break
		if Raid.awaiting(b):Raid.choose(m,"north");Raid.arrive(m)
		if not m.start_wave():break
		var ticks:=0
		while b.phase=="battle" and ticks<8000:m.tick();ticks+=1
		Rosters._choose_cards_v4(self,m,[],["bigmouth"],true)
		if b.phase=="goal":m.complete_goal()
		last={"wave":wi+1,"ticks":ticks,"phase":b.phase}
		if b.phase in ["defeat","victory"]:break
	run_data={"category":"deliberate isolated loss, not a natural strategy failure","map":selected_gid,"terminal":last,"hp":b.hp}
	verify(b.phase=="defeat","verified actual defeat, no injected damage",last)
	if b.phase=="defeat":retry_receipt(last)

func run()->void:
	if mode=="words":
		word_checks()
	elif mode=="wardrobe":
		wardrobe_checks()
	else:
		store.player_profile=true
		var opened:Dictionary=store.open_slot("m16r-field")
		verify(opened.ok and not opened.exists,"fresh disposable player slot")
		if opened.ok and not opened.exists:
			m=Factory.build(selected_gid,seed)
			verify(m!=null and bool(growth.get("exact",false)),"official isolated C progression at "+selected_gid,growth)
			if m!=null:
				var weak:WeakRef=weakref(m)
				m.economy_persist=func():
					var target=weak.get_ref()
					return target!=null and store.commit_model(target,selected_gid)
				if mode=="loss":
					intentional_loss()
				else:
					var b:Dictionary=m.state.battle
					var policy:Dictionary=Rosters.PROFILES[1].duplicate(true)
					policy.name="corgi-field-free-choice"
					policy.roster=["bigmouth","healer","bigmouth","longneck","bigmouth","mushroom"]
					policy.routes=["bigmouth_bump","bigmouth_cover"];policy.focus_only=true
					policy.budget_policy="each_wave";policy.opening_cap=3;policy.evo_reserve=0;policy.field_tools=true
					# A second representative map uses a different lawful player's
					# budget: deploy more early attackers, do not spend future
					# evolution grain repeatedly on focus skills. The failed
					# G134 profile is retained unchanged for reproduction.
					if selected_gid=="G227":
						policy.name="corgi-recruit-before-casting"
						policy.roster=["bigmouth","longneck","bigmouth","healer","bigmouth","mushroom"]
						policy.opening_cap=5;policy.field_tools=false
					var opening={"grain":b.food,"hp":b.hp,"goal":b.goal.kind,"draw_seed":m._draft_seed}
					var evidence=FieldObserver.new()
					m.combat.install_combat_observer(evidence)
					var r:Dictionary=Rosters.run_profile(self,{"id":selected_gid,"qid":selected_gid,"goal":{"kind":b.goal.kind}},policy)
					run_data={"map":selected_gid,"opening":opening,"growth":growth,"strategy":policy,"result":r}
					verify(r.get("phase") in ["victory","defeat"],"complete real battle settlement",r.get("phase"))
					var qualifying:Array=r.get("evolutions",[]).filter(func(x):return x[1]=="bigmouth" and x[2] in ["bigmouth_bump","bigmouth_cover"])
					verify(not qualifying.is_empty() and qualifying.all(func(x):return x[4]==4),"real independent four-grain corgi payments",qualifying)
					var outcomes:Dictionary=r.get("route_triggers_by_tier",{})
					var special:Dictionary={}
					for key:String in outcomes:
						if key.get_slice("/",0) in ["bigmouth_bump","bigmouth_cover"] and key.get_slice("/",2) in ["m16_shoulder","m16_charge_wave","m16_shield_bash","m16_heavy_bash"]:
							special[key]=outcomes[key]
					verify(not special.is_empty(),"confirmed third hits during real combat",special)
					run_data.realized_special=special
					run_data.actual_hp_and_shields=evidence.receipt()
					var count:int=0
					for qty in special.values():count+=int(qty)
					verify(count>0 and count==evidence.hits.size() and evidence.hits.all(func(hit):return int(hit.get("m16_primary_lost",0))>0 and int(hit.get("amount",0))==int(hit.get("m16_primary_lost",-1))),"ordinary damage not double-counted; third-hit contacts agree with actual HP settlement",[count,evidence.hits.size()])
					if r.get("phase")=="defeat":
						retry_receipt(r.waves.back())
				store.close_slot()
	var record={"schema":"m16r.corgi-qa/1","scope":"formal production module headless, C historical progression via actual ledger and no injected battle resources; no visible UI, personal save or human result","mode":mode,"checks":checks,"failures":failed,"run":run_data}
	var path:=output.path_join("m16r-"+mode+".json")
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if f==null:quit(3);return
	f.store_string(JSON.stringify(record,"  "));f.close()
	print("M16R-QA ",mode," ",checks.size()-failed.size(),"/",checks.size()," ",path)
	quit(0 if failed.is_empty() else 1)
