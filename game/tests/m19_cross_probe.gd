extends SceneTree
## Two independent OS processes. First normal pack uses a fresh 6000 balance.
## The second receives a byte-exact copy of ONLY the previously produced isolated slot.
const Book=preload("res://scripts/garden_guard/s5_card_collection.gd")
const Marks=preload("res://scripts/garden_guard/m19/album_marks.gd")
var checks:Array=[]
var failures:Array=[]
var output:=""
var mode:=""
var host
var result:Dictionary={}
func _initialize()->void:
	var argv:=OS.get_cmdline_user_args()
	for a in argv:
		if str(a).ends_with(".json"):output=str(a)
		if str(a).begins_with("--case="):mode=str(a).trim_prefix("--case=")
	if not "--test-user" in argv or not output.is_absolute_path() or mode not in ["write","read"]:
		quit(2);return
	call_deferred("run")
func verify(ok:bool,label:String)->bool:
	checks.append({"ok":ok,"label":label})
	if not ok:failures.append(label)
	return ok
func stop()->void:
	if is_instance_valid(host):host.free()
	var f:=FileAccess.open(output,FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify({"kind":mode,"checks":checks,"failures":failures,"state":result,"pid":OS.get_process_id()},"  "));f.close()
	quit(0 if failures.is_empty() else 1)
func snap(p:Dictionary)->Dictionary:
	var keys=["coins","card_dex","card_pack_counter","card_pity","card_pack_pending","card_dex_completed_seen","m19_album_marks","m19_honors","m14_rewards","cleared"]
	var s:Dictionary={}
	for key in keys:
		if p.has(key):s[key]=p[key]
	return s.duplicate(true)
func run()->void:
	var scene:=str(ProjectSettings.get_setting("application/run/main_scene"))
	if not verify(scene=="res://scenes/garden_guard/campaign.tscn","actual default player entry"):stop();return
	if not verify(ProjectSettings.globalize_path("user://").replace("\\","/").simplify_path().trim_suffix("/").nocasecmp_to(OS.get_environment("APPDATA").path_join("GardenGuard").replace("\\","/").simplify_path())==0,"isolated formal namespace"):stop();return
	host=load(scene).instantiate();root.add_child(host)
	var limit:=Time.get_ticks_msec()+18000
	while Time.get_ticks_msec()<limit:
		if host.blocked:break
		if host.opened and not host.loading and is_instance_valid(host.app) and host.store.revision>0:break
		await create_timer(.03).timeout
	if not verify(host.opened and not host.loading and not host.blocked and is_instance_valid(host.app),"formal player boot and normal store"):stop();return
	var app=host.app
	var p:Dictionary=app.model.state.profile
	if mode=="write":
		if not verify(not host.had_save and int(p.coins)==6000 and p.card_dex.is_empty(),"natural starter wallet"):stop();return
		await app.open_card_cabinet({},1,"arcade_hub")
		if not verify(is_instance_valid(app.card_opening) and app.card_stage,"campaign to actual card cabinet"):stop();return
		var buy:Dictionary=app.purchase_card_pack("normal")
		if not verify(buy.has("payload") and p.card_pack_pending.cards.size()==5 and int(p.coins)==6000-Book.pack_price("normal") and Marks.read(p).size()==5,"ordinary purchase debited once, 5 exact new cells"):stop();return
		result=snap(p)
	else:
		if not verify(host.had_save,"independent process cold loaded both counter-rotating banks"):stop();return
		result=snap(p)
		if not verify(int(p.card_pack_counter)==1 and p.get("card_pack_pending",{}).get("cards",[]).size()==5,"the same unique paid pack was pending after true relaunch"):stop();return
		var bal:=int(p.coins);var due:=int(Book.pending_total(p.card_pack_pending))
		await app.open_card_cabinet({},1,"arcade_hub")
		var opening=app.card_opening
		if not verify(is_instance_valid(opening) and opening._payload!=null,"real arcade restored pending payload"):stop();return
		var credit:=int(app.settle_card_pack(opening._payload))
		if not verify(credit>=0 and int(p.coins)==bal+due and not p.has("card_pack_pending"),"exact returned value on true relaunch"):stop();return
		verify(app.settle_card_pack(opening._payload)<0 and int(p.coins)==bal+due,"duplicate settlement refused")
	stop()
