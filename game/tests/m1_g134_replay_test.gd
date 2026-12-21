extends "res://tests/m1_g134_rules_test.gd"
## Repeat a genuinely settled, deterministic winning session without resetting its simulation receipt.
var prior_ledger:Dictionary={}
var latest_run
func new_model():
	var m=load("res://tests/m1_g134_session.gd").new()
	m.m1_mode=mode
	if not m.enable_trial_session():return null
	m.session_ledger=prior_ledger.duplicate(true)
	if saved_profile.is_empty():
		var prior:Array=m.campaign.predecessors("G134")
		for key in prior:
			m.state.profile.cleared.append(key);m.unlock_clear(key)
		Growth.install(m,"C",prior.size());saved_profile=m.state.profile.duplicate(true)
	else:m.state.profile=saved_profile.duplicate(true)
	if not m.start_mission(false,"G134"):return null
	m.state.settings.tutorial=false
	for key in m.LIFE:
		ck(m.left[key]==m.LIFE[key] and m.m1_cell_state(m.m1_layout().boxes[key])=="treasure","fresh solid complete "+key)
	latest_run=m
	return m
func run():
	var args=OS.get_cmdline_user_args()
	if args.size()<2 or not "--test-user" in args or not "--preview" in args or not "--rework" in args:quit(2);return
	for arg in args:
		if arg.begins_with("--m1="):mode=arg.trim_prefix("--m1=")
	if mode not in ["original-road","new-road"]:quit(2);return
	var repeat_style:="tail_hay" if mode=="new-road" else "tail"
	var earned:Dictionary=strategy(repeat_style,"all")
	prior_ledger=latest_run.claimed.duplicate(true)
	ck(earned.phase=="victory" and earned.coins>0 and not prior_ledger.is_empty(),"first natural victory genuinely paid")
	var second:Dictionary=strategy(repeat_style,"all")
	ck(second.phase=="victory" and second.coins==0 and latest_run.claimed==prior_ledger,"identical natural repeat, no double pay")
	for uid in prior_ledger:
		var key=str(uid).get_slice("/",1)
		ck(latest_run.left[key]==0 and latest_run.m1_cell_state(latest_run.m1_layout().boxes[key]) in ["free","occupied"],"claimed on first, fully earned/opened on replay "+uid)
	var claimed_log=prior_ledger.duplicate(true)
	prior_ledger={}
	# Constructor builds the same legal new profile. The following fixture intentionally
	# sets remaining warehouse health to one in the live battle, to exercise real defeat.
	var m=new_model();var b=m.state.battle;var l:Dictionary=m.m1_layout()
	var seal:int=l.seals[0];var tile:int=l.boxes.box
	ck(Grain.buy(m,l.cell_to_pad[seal])=="","fixture purchased local seal")
	prepare(m);var actor=admit(m,"bigmouth",m.points.box)
	ck(actor>=0,"natural contact actor for rollback");var guard=m.unit(actor)
	var start_food:int=b.food
	b.hp=1
	ck(m.start_wave(),"real start with seal open")
	var old_id:int=b.wave
	if m.command_box(b.id,b.wave,"box"):
		for t in 180:
			if m.left.box<m.LIFE.box or b.phase!="battle":break
			m.tick()
	for t in range(200):
		if m.left.box<=0:break
		m.chip("box",guard,"boundary",m.points.box)
	ck(m.left.box==0 and m.m1_cell_state(tile)=="free","last hp chip immediately releases combat cell")
	for t in range(6000):
		if b.phase!="battle":break
		m.events.clear();m.tick()
	ck(b.phase=="defeat" and m.paid==0,"real enemies produce loss with no credit")
	if b.phase=="defeat":
		ck(m.retry_wave(),"native checkpoint accepted")
		b=m.state.battle
		ck(b.phase=="prep" and m.m1_cell_state(tile)=="treasure" and m.left.box==m.LIFE.box,"failure undoes break within failed wave")
		ck(m.m1_cell_state(seal)=="sealed" and not b.guardians.any(func(g):return g.pad==l.cell_to_pad[tile]),"preparation seal and deployments revert without unit/box collision")
	notes={"first":earned,"replay":second,"actual_initial_receipts":claimed_log,"first_grain_before_combat":start_food,"failed_wave":old_id}
	var f=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"complete":true,"failures":failures,"checks":checks,"notes":notes,"method":"First two runs are genuine legal no-grant combat replay at same seed and cloned prior progress with the actual first victory's receipt. Last rollback fixture explicitly stages 1 HP and chips; phase/retry driven by real enemies."},"\t"));f.close()
	print("M1 replay ",mode," checks=",checks," failed=",failures.size());quit(0 if failures.is_empty() else 1)
