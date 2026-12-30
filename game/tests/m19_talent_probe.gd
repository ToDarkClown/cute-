extends SceneTree
## Instrumented formal scene (not a user playthrough). The early purchase uses real
## double-click events. Late thresholds use clearly marked synthetic resources.
const Growth = preload("res://scripts/garden_guard/s7_growth.gd")
const Paths = preload("res://scripts/garden_guard/m14/save_path.gd")
const TalentInput = preload("res://tests/s7_talent_input.gd")

var failures:Array[String]=[]
var checks:=0
var ledger:Array=[]
var rows:Array=[]
var scope:Dictionary={}
var report_path:=""
var host:Node

func verify(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures.append(label)
		push_error(label)
func frames(n:int)->void:
	for i in n:await process_frame
func _initialize()->void:call_deferred("run")
func finish()->void:
	if is_instance_valid(host):
		host.store.close_slot()
		root.remove_child(host)
		host.free()
		host=null
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if not f:quit(7);return
	f.store_string(JSON.stringify({"complete":failures.is_empty(),"checks":checks,"failures":failures,"scope":scope,"rows":rows,"transactions":ledger}, "  "))
	f.close()
	quit(0 if failures.is_empty() else 1)
func mount_formal()->bool:
	var main:String=ProjectSettings.get_setting("application/run/main_scene","")
	if main!="res://scenes/garden_guard/campaign.tscn":return false
	host=(load(main) as PackedScene).instantiate()
	root.add_child(host)
	var deadline:=Time.get_ticks_msec()+25000
	while Time.get_ticks_msec()<deadline:
		await process_frame
		if host.blocked:return false
		if host.opened and not host.loading and host.current=="G001" and is_instance_valid(host.app):return true
	return false
func grab(name_:String)->void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	verify(im!=null and not im.is_empty() and im.save_png(report_path.get_base_dir().path_join(name_+".png"))==OK,"capture "+name_)
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or args[1]!="--test-user" or not str(args[0]).is_absolute_path():quit(2);return
	report_path=args[0]
	var checked:=Paths.roots(true)
	if checked.has("error") or FileAccess.file_exists("user://audio_terms.sha256") or DirAccess.dir_exists_absolute(str(checked.get("path","")).path_join("players/slot-main")):quit(3);return
	# A synthetic isolated receipt (not assent on behalf of any actual user).
	var terms:=FileAccess.get_file_as_string("res://data/opentracks_terms.txt").strip_edges()
	var receipt:=FileAccess.open("user://audio_terms.sha256",FileAccess.WRITE)
	if receipt==null or terms.is_empty():quit(4);return
	receipt.store_string(terms.sha256_text());receipt.close()
	scope={"formal_scene":"res://scenes/garden_guard/campaign.tscn","user_root":checked.path,"native_rendered":DisplayServer.get_name()!="headless",
		"natural":"New isolated slot, opening 6000, root talent purchase via UI. Not player playtest.",
		"fixture":"Late offers use synthetic gate history and credited funds. Prices are compared to same-process historical registry, not just UI.",
		"reload":"Full scene, wallet store and model torn down and reopened from disk in same process."}
	var old:=Growth.items().duplicate(true)
	verify(await mount_formal(),"formal host opened")
	if not failures.is_empty():finish();return
	verify(Engine.get_meta("garden_guard_player",false) and not host.had_save,"formal catalog active on fresh slot")
	var m=host.app.model
	var totals:={"talents":0,"partners":0,"garden":0}
	var savings:={"talents":0,"partners":0,"garden":0}
	for id:String in old:
		var item:Dictionary=old[id]
		for ix:int in item.levels.size():
			var authored:Dictionary=item.levels[ix]
			var actual:Dictionary=Growth.level(id,ix+1)
			var want:=authored.duplicate(true)
			var discounted:bool=item.kind in ["talents","partners"] and str(authored.gate).trim_prefix("G").to_int()>=100
			if discounted:want.cost=roundi(float(authored.cost)*4.0/5.0)
			verify(actual==want,"tier gate, price, effects and text "+id+"/"+str(ix+1))
			totals[item.kind]+=int(actual.cost)
			savings[item.kind]+=int(authored.cost)-int(actual.cost)
			rows.append({"id":id,"rank":ix+1,"gate":actual.gate,"old":int(authored.cost),"paid_price":int(actual.cost)})
	verify(rows.size()==138 and totals=={"talents":1775300,"partners":585400,"garden":315000},"138 formal prices")
	verify(savings=={"talents":263000,"partners":142600,"garden":0},"405600 saved only on authorized battle tiers")
	verify(Growth.level("spec_mushroom",1).cost==15000 and Growth.level("spec_longneck",1).cost==12000,"G090 and G100 boundary")
	verify(int(m.state.profile.coins)==6000 and not m.buy_growth("spec_longneck",1),"opening coins unchanged and unopened rank gated")
	scope.model=m.get_script().resource_path
	host.app.close_modal();host.app.s4_menu.talents()
	await frames(8)
	var ui=host.app.modal.find_child("TalentTree",true,false)
	verify(is_instance_valid(ui),"formal talent tree opened")
	if not is_instance_valid(ui):finish();return
	ui.focus_node("roots");await frames(4)
	verify("1,500" in ui.tip.price.text or "1500" in ui.tip.price.text,"actual fresh price label: "+ui.tip.price.text)
	await grab("m19-talent-01-roots")
	TalentInput.click(ui.buttons.roots,true);await frames(5)
	verify(int(m.state.profile.coins)==4500 and Growth.rank(m.state.profile,"roots")==1,"new player double-clicks roots: 6000 -> 4500")
	if Growth.rank(m.state.profile,"roots")!=1:finish();return
	ledger.append({"event":"fresh roots real double click","before":6000,"after":m.state.profile.coins})
	host.app.close_modal()
	for i in range(1,171):
		var gid:="G%03d"%i
		m.state.profile.cleared.append(gid)
		m.unlock_clear(gid)
	var q:Dictionary=m.growth_offer("spec_longneck")
	verify(not q.ready and q.price==12000 and not q.can_afford and not m.buy_growth("spec_longneck",1) and m.state.profile.coins==4500,"late quote is 12000, insufficient 4500, no debit")
	# Fixture funding enters the real wallet ledger, and is explicitly NOT gameplay income.
	var fixture_credit:Dictionary=m.Wallet.credit(m.state.profile,60000,"legacy","m19-fixture-funding")
	verify(fixture_credit.ok and host.save_checkpoint(),"late fixture persisted through formal store")
	host.app.s4_menu.talents();await frames(6)
	ui=host.app.modal.find_child("TalentTree",true,false)
	ui.focus_node("spec_longneck");await frames(5)
	verify("12,000" in ui.tip.price.text or "12000" in ui.tip.price.text,"real late offer label: "+ui.tip.price.text)
	await grab("m19-talent-02-g100")
	TalentInput.click(ui.buttons.spec_longneck,true);await frames(4)
	verify(Growth.rank(m.state.profile,"spec_longneck")==1 and int(m.state.profile.coins)==52500,"fixture double-click G100 tier: 64500 -> 52500")
	host.app.close_modal()
	verify(not m.buy_growth("spec_longneck",1) and m.state.profile.coins==52500,"no repeat purchase")
	var callback:Callable=m.economy_persist
	m.economy_persist=func()->bool:return false
	var before:Dictionary=m.state.profile.duplicate(true)
	verify(not m.buy_growth("spec_longneck",2) and m.state.profile==before,"failed persistence restores profile, wallet, tier and tx id")
	m.economy_persist=callback
	verify(m.growth_offer("spec_longneck").price==20800 and m.buy_growth("spec_longneck",2) and m.state.profile.coins==31700,"G170 tier chain: 52500 -> 31700")
	verify(m.growth_offer("spec_mushroom").price==15000 and m.buy_growth("spec_mushroom",1) and m.state.profile.coins==16700,"G090 mushroom remains 15000")
	verify(not m.buy_growth("spec_mushroom",2) and m.state.profile.coins==16700,"underfunded discounted rank cannot overdraw")
	for record:Dictionary in m.state.profile.economy.recent:
		if record.get("source","") in ["talent","specialization"]:ledger.append(record.duplicate(true))
	var saved:Dictionary=m.state.profile.duplicate(true)
	host.store.close_slot();root.remove_child(host);host.free();host=null
	await frames(2)
	verify(not Engine.get_meta("garden_guard_player",false) and Growth.items()==old,"prior scene/cache retains undisturbed prices")
	verify(await mount_formal(),"formal cold scene reload")
	if is_instance_valid(host) and is_instance_valid(host.app):
		m=host.app.model
		verify(host.had_save and m.state.profile.coins==saved.coins and m.state.profile.growth_ranks==saved.growth_ranks,"disk restore keeps exact balance and ranks, no retroactive refunds")
		verify(m.state.profile.economy==saved.economy and not m.buy_growth("spec_longneck",2),"persisted wallet matches and stale buy does not debit")
		verify(Growth.level("spec_longneck",2).cost==20800 and Growth.level("spec_longneck",3).cost==40000,"reopening never double-discounts")
	finish()
