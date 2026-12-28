extends SceneTree
## Official-old SaveStore exercised against synthetic bytes under isolated user:// only.
const Model = preload("res://scripts/garden_guard/model.gd")
const Store = preload("res://scripts/garden_guard/save_store.gd")
const Legacy = preload("res://scripts/garden_guard/m13/legacy_inspect.gd")
const Carry = preload("res://scripts/garden_guard/m13/carry.gd")
var failures: Array[String] = []
var records: Array[Dictionary] = []

func check(ok: bool, label: String, note: String = "") -> void:
	records.append({"label":label,"ok":ok,"note":note})
	if not ok: failures.append(label+": "+note)

func put(path: String, b: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(b)
	f.close()

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var u := OS.get_user_data_dir().replace("\\","/").to_lower()
	if args.size() != 2 or not "--test-user" in args or not "/s5_m13_migration_validation_" in u:
		quit(2);return
	var report: String = args[0]
	var bundle_path := report.get_base_dir().path_join("synthetic-bundle.json")
	var packets: Variant = JSON.parse_string(FileAccess.get_file_as_string(bundle_path))
	if not packets is Dictionary or packets.get("schema") != "m13.synthetic-rehearsal/1":
		quit(2);return
	for entry: Dictionary in packets.rows:
		var id: String = entry.case
		var model = Model.new()
		model.state = model.fresh()
		var raw: PackedByteArray = Marshalls.base64_to_raw(entry.source_b64)
		var p: Dictionary = JSON.parse_string(raw.get_string_from_utf8())
		var progress: Dictionary = entry.progress
		var store = Store.new()
		if id != "tutorial":
			store.folder="user://m13-synthetic/"+id
			var original: String=store.folder+"/save.json"
			put(original,raw)
			check(store.valid(p),id+" official SaveStore validates input",store.error)
			var reopened: Variant = store.load_state()
			check(reopened is Dictionary,id+" official old entry loads isolated source",store.error)
			if reopened is Dictionary:
				check(int(reopened.profile.coins)==int(p.profile.coins),id+" old reader wallet")
				var expected_pet: Dictionary = Model.normalize(p.camp.pet_life)
				var expected_owned: Dictionary = Model.normalize(p.profile.cosmetics)
				var actual_pet: Dictionary = Model.normalize(reopened.camp.pet_life)
				var actual_owned: Dictionary = Model.normalize(reopened.profile.cosmetics)
				check(expected_pet==actual_pet,id+" old reader pet, exact keys and normalized values", "" if expected_pet==actual_pet else JSON.stringify([expected_pet,actual_pet]))
				check(expected_owned==actual_owned,id+" old reader paid and equipped, exact keys and normalized values", "" if expected_owned==actual_owned else JSON.stringify([expected_owned,actual_owned]))
				records.append({"label":id+" raw-to-old-reader numeric types","pet_raw_equal":reopened.camp.pet_life==p.camp.pet_life,"cosmetics_raw_equal":reopened.profile.cosmetics==p.profile.cosmetics,"version_before_type":typeof(p.profile.cosmetics.version),"version_after_type":typeof(reopened.profile.cosmetics.version),"ok":true})
			check(FileAccess.get_sha256(original)==entry.source_sha256,id+" old source bytes unchanged after reopening")
		var original_coins: int = model.state.profile.coins
		check(Carry.restore_context(model,progress),id+" restore isolated context")
		var roundtrip: Dictionary = Carry.extend_snapshot(model,progress)
		check(roundtrip.m13_context==progress.m13_context,id+" native carry round trip")
		check(model.state.profile.coins==original_coins,id+" context helper never credits or debits model")
		model.state.camp.materials.root+=1
		check(int(Carry.extend_snapshot(model,progress).m13_context.camp.materials.root)==int(progress.m13_context.camp.materials.root)+1,id+" camp mutation survives checkpoint")
		check(not Carry.restore_context(model,{"m13_context":{}}),id+" malformed carry rejected")
		check(Carry.restore_context(model,null) and Carry.restore_context(model,{}),id+" old/new checkpoints without context do not reject")
	var base: Dictionary = packets.rows[0]
	var clean: PackedByteArray = Marshalls.base64_to_raw(base.source_b64)
	for mode: String in ["corrupt","future","unreadable","s1"]:
		var store = Store.new()
		store.folder = "user://m13-synthetic/old-reader-"+mode
		var primary: String = store.folder+"/save.json"
		var backup: String = store.folder+"/save.bak.json"
		if mode=="s1":
			var oldbytes:=FileAccess.get_file_as_bytes("res://tests/s1_active_save.json")
			put(primary,oldbytes)
			var decoded: Dictionary = JSON.parse_string(oldbytes.get_string_from_utf8())
			check(store.valid(decoded),"historical S1 fixture accepted by old schema validator",store.error)
			var inspected: Dictionary = Legacy.inspect_copy(decoded)
			check(inspected.get("ok",false) and inspected.get("schema")==5 and inspected.get("optional_defaults")==["profile.tree"],"candidate preflight normalizes S1 copy without touching official source",JSON.stringify(inspected))
			check(inspected.get("prior_active",false) and inspected.get("retained_active",false) and inspected.get("decision")=="hold_active","S1 active stays on old slot, no reward is inferred")
			check(not decoded.profile.has("tree"),"candidate does not add fields to old input")
			check(FileAccess.get_sha256(primary)==FileAccess.get_sha256("res://tests/s1_active_save.json"),"S1 original untouched")
		else:
			var bad := "{broken".to_utf8_buffer()
			var first := bad
			if mode=="future":
				var doc: Dictionary = JSON.parse_string(clean.get_string_from_utf8())
				doc.profile.economy_version=40
				first=JSON.stringify(doc).to_utf8_buffer()
			put(primary,first)
			put(backup,bad if mode=="unreadable" else clean)
			var res: Variant=store.load_state()
			if mode=="corrupt":check(res is Dictionary and int(res.profile.coins)==6000,"native corrupt primary recovers synthetic backup",store.error)
			else:check(res==null and store.blocked,"native rejects "+mode+"; no fresh-wallet fallback",store.error)
			check(FileAccess.get_file_as_bytes(primary)==first,"preserve primary in "+mode)
	put(report,JSON.stringify({"isolation":"fresh four OS environment paths; test-user; synthetic only; Godot headless","records":records,"assertions":records.size(),"failures":failures},"\t").to_utf8_buffer())
	print("M13 native-save assertions=",records.size()," failures=",failures)
	quit(0 if failures.is_empty() else 1)
