extends "res://tests/m32_mechanics_test.gd"
## Real fresh roster and native buy/checkpoint paths; no profile or disk save.
func check_seals(sample:String)->void:
	var m=make_p(sample)
	if not m:return
	var lay:Dictionary=m.m1_layout();var b:Dictionary=m.state.battle
	var expected:Array=lay.seals.map(func(c):return lay.cell_to_pad[c])
	var sealed:Array=m.GrainPads.sealed(b)
	verify(sealed==expected and m.m3_free_cells()==int(lay.initial_free),sample+" live occupancy matches six-class atlas")
	if expected.is_empty():return
	var pad:int=expected[0];var cell:int=lay.seals[0];var start:int=b.food
	verify(m.m1_cell_state(cell)=="sealed" and not m.place("bigmouth",pad),sample+" native recruit cannot bypass seal")
	var restore:Dictionary=m.WaveCheckpoint.decode(m,b)
	verify(not restore.is_empty() and restore.get("grain_sealed_pads",[])==expected,sample+" genuine initial checkpoint restores declared seals")
	verify(m.GrainPads.buy(m,pad)=="" and b.food==start-2 and m.m3_free_cells()==int(lay.initial_free)+1,sample+" normal transaction opens exactly one for 2 grain")
	verify(not m.GrainPads.buy(m,pad).is_empty() and b.food==start-2,sample+" second buy rejected")
	if sample not in ["P03","P08"]:return
	verify(not m.GrainPads.valid_level(lay.level),sample+" official G017+ compatibility unchanged")
	m._remember_wave_start()
	restore=m.WaveCheckpoint.decode(m,b)
	verify(not restore.is_empty() and restore.get("grain_sealed_pads",["missing"]).is_empty(),sample+" newly captured empty seal set remains empty")
	if restore.is_empty():return
	var invalid:=restore.duplicate(true)
	invalid.grain_sealed_pads=[pad,pad];verify(not m.validate_trial_wave_seals(invalid),sample+" rejects duplicates")
	invalid.grain_sealed_pads=[-1];verify(not m.validate_trial_wave_seals(invalid),sample+" rejects foreign pad")
	invalid.grain_sealed_pads=expected;invalid.guardians=[{"pad":pad}]
	verify(not m.validate_trial_wave_seals(invalid),sample+" rejects deployed guardian on seal")
	invalid=restore.duplicate(true);invalid.erase("grain_sealed_pads")
	verify(not m.validate_trial_wave_seals(invalid),sample+" rejects missing field")
	invalid=restore.duplicate(true);invalid.campaign_snapshot.level.recipe.id="wrong"
	verify(not m.validate_trial_wave_seals(invalid),sample+" rejects mismatched sample version")
	verify(m.restart_campaign() and m.GrainPads.sealed(m.state.battle)==expected,sample+" full genuine restart reinstalls initial set")

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or not ("--test-user" in args and "--preview" in args and "--rework" in args) or DisplayServer.get_name()!="headless":quit(2);return
	var base:=""
	for k in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var path:=OS.get_environment(k).replace("\\","/").simplify_path()
		if path.get_file().to_upper()!=k or not DirAccess.dir_exists_absolute(path) or (base!="" and base!=path.get_base_dir()):quit(2);return
		base=path.get_base_dir()
	target_file=args[0].replace("\\","/").simplify_path()
	if base.get_base_dir().nocasecmp_to(workspace_tmp())!=0 or not base.get_file().begins_with("s5_m32_seals_test_") or not target_file.to_lower().begins_with(workspace_tmp().to_lower()+"/checks/") or target_file.get_file()!="m32_seals_test.json":quit(2);return
	for sample:String in preload("res://tests/m32_layout.gd").Samples:check_seals(sample)
	var f:=FileAccess.open(target_file,FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify({"checks":observations,"failures":failures,"scope":"real normal profile start, native purchases, checkpoint and full restart; not visual/perf/level victory"},"\t"));f.close()
	print("M32 trial seals: ",observations.size()," checks, failures=",failures)
	quit(0 if failures.is_empty() else 1)
