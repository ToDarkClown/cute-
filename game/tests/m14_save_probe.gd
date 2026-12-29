extends SceneTree
## Deliberately outside the player closure. Faults only touch the newly created
## four-directory test sandbox or a marked shared development slot.
const Store=preload("res://scripts/garden_guard/m14/save_store.gd")
const IO=preload("res://scripts/garden_guard/m14/save_io.gd")
const Wardrobe16=preload("res://scripts/garden_guard/m16_wardrobe.gd")
class Actor extends "res://scripts/garden_guard/model.gd":
	var gid:="G001"
	var read_lessons:Dictionary={}
	var m67_treasure_book:Dictionary={"G001":{}}
	var m67_travel_tools:Array=[]
	var session_ledger:Dictionary={}
	func m3_level_id()->String:return gid
class BrokenIO extends "res://scripts/garden_guard/m14/save_io.gd":
	var mode:=""
	func write_temp(path:String,data:PackedByteArray)->Error:
		if mode=="write":return ERR_FILE_CANT_WRITE
		if mode=="truncated":return super.write_temp(path,data.slice(0,24))
		return super.write_temp(path,data)
	func publish_verified(temp:String,destination:String)->Error:
		if mode=="publish":return ERR_FILE_CANT_WRITE
		return super.publish_verified(temp,destination)

var rows:Array=[]
var failures:Array=[]
var report:String=""
var m=Actor.new()
var store=make_store()
func formal_mode()->bool:return "--m15-formal-qa" in OS.get_cmdline_user_args()
func make_store():
	var result=Store.new()
	result.player_profile=formal_mode()
	return result
func _initialize()->void:call_deferred("run")
func check(name:String,ok:bool,detail:Variant=null)->bool:
	rows.append({"case":name,"ok":ok,"detail":detail})
	if not ok:failures.append(name)
	return ok
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or "--test-user" not in args:quit(2);return
	report=args[0]
	if args.size()>2 and args[1]=="paths":path_cases();return
	var phase:="matrix" if args.size()==2 else str(args[1])
	if phase.begins_with("wardrobe-"):
		if not formal_mode() or (Wardrobe16.active()!=(phase!="wardrobe-seed")) or phase not in ["wardrobe-seed","wardrobe-upgrade","wardrobe-reopen"]:
			quit(2);return
	var opened=store.open_slot()
	if not check("exclusive candidate slot",opened.ok,opened.error):finish();return
	if phase.begins_with("wardrobe-"):wardrobe(phase,opened);return
	if phase!="matrix":cold(phase,opened);return
	if not check("new slot",not opened.exists):finish();return
	if formal_mode():
		check("formal bank isolated namespace",store.folder.replace("\\","/").contains("/GardenGuard/players/slot-main"))
	var baseline:Dictionary=store.snapshot(m,"G001")
	if not check("real fresh S5 profile -> committed generation",store.commit_model(m,"G001"),store.error):finish();return
	check("no duplicate save/exit",store.commit_model(m,"G001") and store.revision==1)
	var dir:String=store.folder
	var a:=dir.path_join("state.a")
	var b:=dir.path_join("state.b")
	var fresh_bytes:=FileAccess.get_file_as_bytes(a)
	if formal_mode():
		check("formal bank magic",fresh_bytes.slice(0,8).get_string_from_ascii()==Store.PLAYER_MAGIC)
		var old_format:=fresh_bytes.duplicate()
		var old_magic:PackedByteArray=Store.MAGIC.to_ascii_buffer()
		for i in old_magic.size():old_format[i]=old_magic[i]
		var old_path:=dir.path_join("candidate-magic-test.bin")
		var old_io=IO.new();old_io.write_temp(old_path,old_format)
		check("candidate bank rejected by formal reader",store._read(old_path).kind=="corrupt")
		var other=Store.new();other.slot_id=store.slot_id
		check("formal bank rejected by candidate reader",other._read(a).kind=="corrupt")
	var second=make_store()
	check("concurrent open denied",not second.open_slot().ok)
	m.economy_persist=func():return store.commit_model(m,m.gid)
	var cash:int=m.state.profile.coins
	var cheapest:Dictionary={}
	for product:Dictionary in m.cosmetic_shop.items:
		if product.get("price",0)>0 and "bigmouth" in product.get("targets",[]) and product.get("id","") not in m.state.profile.cosmetics.owned and (cheapest.is_empty() or product.price<cheapest.price):
			cheapest=product
	if not check("affordable real cosmetic",not cheapest.is_empty() and cheapest.price<=cash,cheapest.get("id")):finish();return
	var f=BrokenIO.new();f.mode="publish";store.io=f
	check("purchase failure rolls back coins and item",not m.buy_cosmetic(cheapest.id).is_empty() and m.state.profile.coins==cash and cheapest.id not in m.state.profile.cosmetics.owned and store.revision==1)
	store.io=IO.new()
	var outfit:Dictionary=m.cosmetic_shop.outfit(m.state.profile,"bigmouth")
	outfit[cheapest.slot]=cheapest.id
	check("natural shop purchase + equip commits both",m.buy_and_equip_cosmetic(cheapest.id,"bigmouth",outfit).is_empty() and m.state.profile.coins==cash-int(cheapest.price) and store.revision==2,cheapest.id)
	var bought:Dictionary=store.snapshot(m,"G001")
	var good_b:=FileAccess.get_file_as_bytes(b)
	# Complete model snapshots, including real schema keys not enumerated by store.
	m.read_lessons["guide-test"]=true
	m.m67_travel_tools=["whistle_focus","radish_aid"]
	m.state.mission_counter=7;m.state.settings.volume=.375
	preload("res://scripts/garden_guard/s5_pet_profiles.gd").actor_record(m.state.camp.pet_life,"bigmouth").bond=41
	preload("res://scripts/garden_guard/s5_card_collection.gd").install(m.state.profile)
	m.state.profile.card_dex["bigmouth"]={"1":2}
	m.m67_treasure_book.G001["fixture-asset"]=1
	m.state.battle={"phase":"battle","food":55,"enemies":[{}]}
	var next:Dictionary=store.snapshot(m,"G001")
	check("uncompleted battle excluded",not next.has("battle") and not next.has("food"))
	for kind in ["write","truncated","publish"]:
		f.mode=kind;store.io=f
		check("injected "+kind+" leaves both committed banks byte-identical",not store.commit_model(m,"G001") and store.revision==2 and FileAccess.get_file_as_bytes(a)==fresh_bytes and FileAccess.get_file_as_bytes(b)==good_b,store.error)
	store.close_slot();store=make_store();opened=store.open_slot()
	check("unfinished valid .new ignored",opened.ok and opened.revision==2 and opened.payload==bought)
	check("all asset classes commit",store.commit_model(m,"G001"),store.error)
	store.close_slot();opened=store.open_slot()
	var restored=Actor.new()
	check("full typed roundtrip and ledger alias",opened.ok and opened.revision==3 and opened.payload==next and store.apply_persistent(restored,opened.payload) and store.snapshot(restored,"G001")==next and is_same(restored.session_ledger,restored.m67_treasure_book.G001))
	var good_a:=FileAccess.get_file_as_bytes(a);store.close_slot()
	var corrupted:=good_a.duplicate();corrupted[-1]=corrupted[-1]^1
	var files=IO.new()
	files.write_temp(a,corrupted)
	opened=store.open_slot()
	check("invalid newest -> previous valid revision and warning",opened.ok and opened.recovered and not opened.warning.is_empty() and opened.revision==2 and opened.payload==bought)
	store.close_slot();files.write_temp(b,"broken".to_ascii_buffer())
	opened=store.open_slot()
	check("two corrupt copies fail closed",not opened.ok and not store.commit_payload(baseline) and FileAccess.get_file_as_bytes(a)==corrupted and FileAccess.get_file_as_bytes(b)=="broken".to_ascii_buffer())
	files.write_temp(a,good_a);files.write_temp(b,good_b)
	var future:=good_a.duplicate();future.encode_u32(8,2);files.write_temp(a,future)
	opened=store.open_slot()
	check("future format never downgraded",not opened.ok and FileAccess.get_file_as_bytes(a)==future and FileAccess.get_file_as_bytes(b)==good_b)
	files.write_temp(a,good_a);files.write_temp(b,"broken".to_ascii_buffer())
	opened=store.open_slot()
	check("backup corruption warns but keeps healthy latest",opened.ok and opened.recovered and opened.payload==next)
	var malformed:=next.duplicate(true);malformed.erase("tools")
	check("incomplete schema rejected",not store.commit_payload(malformed))
	finish()
# Independent synthetic compatibility matrix, never folded into a natural G004 run.
# Seed an old-style *paid* hat through the previous model, then restart using
# the new catalogue. The test runner copies only its own verified bank bytes
# into an entirely new four-directory sibling sandbox before the next process.
func wardrobe(phase:String,opened:Dictionary)->void:
	var shop=m.cosmetic_shop
	m.economy_persist=func():return store.commit_model(m,m.gid)
	if phase=="wardrobe-seed":
		if not check("legacy policy and previously empty bank",not Wardrobe16.active() and not opened.exists and store.commit_model(m,"G001")):finish();return
		# Named controlled budget, not natural growth or player money.
		var initial:int=m.state.profile.coins
		m.add_coins(10000)
		if not check("isolated synthetic budget credited and persisted",m.state.profile.coins==initial+10000):finish();return
		var old_price:int=shop.by_id.straw_hat.price
		var cash:int=m.state.profile.coins
		if not check("real legacy hat purchase/equip and exact debit",m.buy_and_equip_cosmetic("straw_hat","bigmouth",{"head":"straw_hat"}).is_empty() and m.state.profile.coins==cash-old_price):finish();return
		var p:Dictionary=m.state.profile
		if not check("same owned hat fitted on second allowed actor",shop.apply_outfit(p,"claude",{"head":"straw_hat"}).is_empty() and store.commit_model(m,"G001")):finish();return
		check("seed paid history and both legitimate outfits",p.cosmetics.owned==["straw_hat"] and shop.outfit(p,"claude").get("head","")=="straw_hat" and shop.validate(p)=="",p.duplicate(true))
	else:
		if not check("cold bank and M16 live policy",opened.exists and Wardrobe16.active() and store.apply_persistent(m,opened.payload)):finish();return
		var p:Dictionary=m.state.profile
		var cash:int=p.coins
		check("legacy purchase and raw cross-actor wardrobe survive cold load",p.cosmetics.owned.has("straw_hat") and p.cosmetics.equipped.claude.head=="straw_hat" and shop.validate(p)=="")
		check("retired cap is not visible on cat or sellable",shop.outfit(p,"claude").get("head","")=="" and shop.by_id.straw_hat.targets.is_empty() and not shop.by_id.straw_hat in shop.items)
		check("visible projection does not edit stored purchases or equipment",p==opened.payload.profile)
		if phase=="wardrobe-upgrade":
			check("cold old corgi wore hat but new policy no longer paints it",p.cosmetics.equipped.bigmouth.head=="straw_hat" and shop.outfit(p,"bigmouth").get("head","")=="")
			var snapshot:Dictionary=store.snapshot(m,"G001")
			check("no purchase or outfit can reintroduce retired hat",not m.buy_and_equip_cosmetic("straw_hat","bigmouth",{"head":"straw_hat"}).is_empty() and not shop.apply_outfit(p,"bigmouth",{"head":"straw_hat"}).is_empty() and store.snapshot(m,"G001")==snapshot)
			var price:int=shop.by_id[Wardrobe16.CUFF].price
			if not check("real new ear cuff transaction takes single exact debit",m.buy_and_equip_cosmetic(Wardrobe16.CUFF,"bigmouth",{"head":Wardrobe16.CUFF}).is_empty() and m.state.profile.coins==cash-price,price):finish();return
			p=m.state.profile
			check("new item applied without removing historical purchases",p.cosmetics.owned==["straw_hat",Wardrobe16.CUFF] and shop.outfit(p,"bigmouth").get("head","")==Wardrobe16.CUFF and p.cosmetics.equipped.claude.head=="straw_hat" and shop.validate(p)=="")
		else:
			check("independent cold read of both acquisitions and current ear cuff",p.cosmetics.owned==["straw_hat",Wardrobe16.CUFF] and shop.outfit(p,"bigmouth").get("head","")==Wardrobe16.CUFF and p==opened.payload.profile)
			check("actual wallet records each new and old acquisition once",p.economy.recent.filter(func(r):return r.get("tx_id","")=="shop/straw_hat").size()==1 and p.economy.recent.filter(func(r):return r.get("tx_id","")=="shop/"+Wardrobe16.CUFF).size()==1,p.economy.duplicate(true))
		check("profile for cold equivalence",shop.validate(p)=="",p.duplicate(true))
	finish()

func path_cases()->void:
	var names:=["APPDATA","LOCALAPPDATA","TEMP","TMP"]
	var paths:Dictionary={}
	for k:String in names:paths[k]=OS.get_environment(k)
	check("four distinct accepted",not Store.Paths.roots(formal_mode()).has("error"))
	for i in names.size():
		for j in names.size():
			if i==j:continue
			OS.set_environment(names[j],paths[names[i]])
			check("refuse duplicate: "+names[i]+" as "+names[j],Store.Paths.roots(formal_mode()).has("error"))
			OS.set_environment(names[j],paths[names[j]])
		OS.unset_environment(names[i]);check("refuse missing "+names[i],Store.Paths.roots(formal_mode()).has("error"));OS.set_environment(names[i],paths[names[i]])
	var base:String=paths.APPDATA.get_base_dir()
	var sibling:String=base.path_join("other/tmp")
	DirAccess.make_dir_recursive_absolute(sibling);OS.set_environment("TMP",sibling)
	check("refuse different temporary parent",Store.Paths.roots(formal_mode()).has("error"));OS.set_environment("TMP",paths.TMP)
	OS.set_environment("GG_M14_PROFILE_ROOT",base.path_join("missing-marker"))
	check("refuse unmarked explicit profile",Store.Paths.roots(formal_mode()).has("error"))
	OS.unset_environment("GG_M14_PROFILE_ROOT")
	finish()
func cold(phase:String,opened:Dictionary)->void:
	if phase=="seed" or phase=="interrupted":
		if phase=="seed":
			if not check("cold new",not opened.exists and store.commit_model(m,"G001")):finish();return
		else:
			if not check("reopen successful transaction",opened.exists and store.apply_persistent(m,opened.payload) and m.state.settings.volume==.375 and m.state.mission_counter==9):finish();return
		m.state.settings.volume=.375 if phase=="seed" else .25
		m.state.mission_counter=9 if phase=="seed" else 10
		if phase=="seed":
			if not check("published before abrupt kill",store.commit_model(m,"G001")):finish();return
		else:
			var faulty=BrokenIO.new();faulty.mode="publish";store.io=faulty
			if not check("unpublished valid staged bytes",not store.commit_model(m,"G001")):finish();return
		write_receipt(false)
		# Intentionally keep process open with no shutdown callback; the harness
		# terminates only its own *exact* test PID after the receipt exists.
	else:
		check("OS kill after staged transaction recovered previous full generation",phase=="verify" and opened.exists and opened.revision==2 and opened.payload.settings.volume==.375 and opened.payload.mission_counter==9)
		finish()
func write_receipt(done:bool)->void:
	var f:=FileAccess.open(report,FileAccess.WRITE)
	f.store_string(JSON.stringify({"schema":"m14.save.probe/1","native_pid":OS.get_process_id(),"done":done,"revision":store.revision,"cases":rows,"failures":failures,"root":store.folder},"\t"));f.close()
func finish()->void:
	write_receipt(true);store.close_slot()
	m.economy_persist=Callable()
	m=null
	quit(1 if not failures.is_empty() else 0)
