extends "res://scripts/garden_guard/m13/generated/core/rework_campaign_model.gd"
## Generated M13 runtime projection; source of truth: tests/rework_trial_session.gd
## T9 session adapter. No state is saved; each launcher call creates fresh OS directories.
## Only constructed by the opt-in launcher or its tests. Source entry/selection go through S5.
const WaveOverlay = preload("res://scripts/garden_guard/m13/generated/core/t10_wave_overlay.gd")
var t10_fx := false
var t10_waves := false
var t10_ranged := "base"
var t10_seed := -1
var t10_early := false
var t10_r2_density := false
var t10_r2_escort := false
var t10_r2_food := false
var t10_r2_ui := false
var t10_r2_fx := false
var session_ledger: Dictionary = {}
var session_configured := false
var staging_replacement := false
var session_error := ""

func enable_trial_session() -> bool:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or "--preview" not in args or "--rework" not in args:
		return false
	session_configured = true
	var r := "base"
	var seed_ := -1
	for arg in args:
		if arg.begins_with("--ranged="):r=arg.trim_prefix("--ranged=")
		if arg.begins_with("--seed="):seed_=int(arg.trim_prefix("--seed="))
	var r2_flags: Dictionary={}
	for key in ["density","escort","food","ui","fx","hunt"]:
		if "--r2-"+key in args:r2_flags[key]=true
	return configure_t10("--t10-growth" in args,"--t10-waves" in args,"--t10-fx" in args,r,seed_,"--early-third" in args,r2_flags)

func configure_t10(growth:bool,waves:bool,fx:bool,ranged:String="base",seed_value:int=-1,early_third:bool=false,r2_flags:Dictionary={})->bool:
	# Called before entering a sample, never change the schedule of a running battle.
	if not session_configured or active() or ranged not in ["base","replace","add"]:return false
	t10_growth=growth
	t10_waves=waves
	t10_fx=fx
	t10_ranged=ranged
	t10_seed=seed_value
	t10_early=early_third
	t10_r2_density=r2_flags.get("density",false)
	t10_r2_escort=r2_flags.get("escort",false)
	t10_r2_food=r2_flags.get("food",false)
	t10_r2_ui=r2_flags.get("ui",false)
	t10_r2_fx=r2_flags.get("fx",false)
	if "t10_r2_hunt" in self:set("t10_r2_hunt",bool(r2_flags.get("hunt",false)))
	if waves or ranged!="base" or campaign is WaveOverlay or t10_r2_density or t10_r2_escort:
		campaign=WaveOverlay.new()
		campaign.wave_trial=waves
		campaign.pressure=ranged
		if t10_r2_density:campaign.set("r2_density",true)
		if t10_r2_escort:campaign.set("r2_escort_map",true)
		campaign.install(self)
	if seed_value>=0:state.mission_counter=seed_value
	return true

func _evolution_wave(wave:int,total:int)->bool:
	if not t10_waves or not WaveOverlay.CHOICE.has(rework_level):return super._evolution_wave(wave,total)
	if wave>=total:return false
	var slots:Array=WaveOverlay.CHOICE[rework_level]
	if t10_early and rework_level in ["G200","G201"]:slots=[1,2,4]
	for index in mini(capacity(),slots.size()):
		if slots[index]<=wave and not _claimed_sources.has("t10_slot:"+str(index)):return true
	return false

func _consume_slot()->void:
	for index in capacity():
		var id:="t10_slot:"+str(index)
		if not _claimed_sources.has(id):
			_claimed_sources[id]=true
			return

func _is_t10_draft_boundary()->bool:
	return not m9_active() and t10_waves and WaveOverlay.CHOICE.has(rework_level) and _live_projection() and _evolution_wave(state.battle.wave,level().waves.size())

func choose_balance_upgrade(id:String,source:String)->bool:
	var due := _is_t10_draft_boundary()
	var ok := super.choose_balance_upgrade(id,source)
	if due and ok:_consume_slot()
	return ok

func decline_balance_reward(source:String)->bool:
	var due := _is_t10_draft_boundary()
	var ok := super.decline_balance_reward(source)
	if due and ok:_consume_slot()
	return ok

func start_mission(assist: bool = false, level_id: String = "L01", modifier: String = "", elite: bool = false, retry: bool = false) -> bool:
	if not super.start_mission(assist,level_id,modifier,elite,retry):
		return false
	if session_configured and not staging_replacement:
		bind_run()
	return true

# The parent model can refuse a staged transition, for example if its commit fence fails.
# Bind only once it has accepted the new battle. Do not clear the previous trial on a refusal.
func _replace_campaign(level_id: String, assist: bool, modifier: String, elite: bool, restart: bool) -> bool:
	staging_replacement = true
	var entered := super._replace_campaign(level_id,assist,modifier,elite,restart)
	staging_replacement = false
	if entered and session_configured:
		bind_run()
	return entered

func bind_run() -> void:
	session_error = ""
	if not campaign.entries.has(state.battle.level):
		return
	if not configure_rework(true,session_ledger,true,false):
		session_error = "未能绑定本次隔离玩法：" + str(state.battle.level)
		push_error(session_error)
	elif t10_seed>=0:
		_draft_seed=t10_seed

# Completion of orders/harvest may come from a click outside the battle clock.
# Settle in exactly the same ledger used for tick-driven victory, at most once per logical item.
func complete_goal() -> void:
	# A final crop may settle the order while native farm is still posting its bonuses.
	if _r2_base_crop_read:return
	super.complete_goal()
	if session_configured and hunt_active() and state.battle.phase=="victory":
		settle_trial()

func session_coins() -> int:
	var amount := 0
	for id in session_ledger:
		amount+=int(session_ledger[id]) if typeof(session_ledger[id])==TYPE_INT else int(GOLD.get(str(id).get_slice("/",1),0))
	return amount


# R2 trial only. Budgets crop output by the old/new number of intermissions;
# the initial harvest and explicit reward purchases are not taken away.
var _r2_base_crop_read := false

# Optional isolated Q trial hook. All older R2 and mainline callers use the old quote.
func _v5_crop_quote(_index: int, _base: int, _ratio: Vector2i) -> Dictionary:
	return {}

func r2_crop_fraction() -> Vector2i:
	if not (t10_r2_food and t10_waves and active()) or state.battle.wave==0 or not WaveOverlay.PLAN.has(rework_level):
		return Vector2i.ONE
	var old_count := 0
	var plan:Array=WaveOverlay.PLAN[rework_level]
	for part in plan:old_count=maxi(old_count,1+int(part[0]))
	return Vector2i(maxi(1,old_count-1),maxi(1,plan.size()-1))

func _r2_plot_quote(index:int) -> Dictionary:
	var base:=super.plot_harvest_food(index)
	var ratio:=r2_crop_fraction()
	var v5:=_v5_crop_quote(index,base,ratio)
	if not v5.is_empty(): return v5
	var b:Dictionary=state.battle
	var raw:=base*ratio.x+int(b.get("r2_crop_remainder",0))
	var amount:=maxi(1,floori(float(raw)/ratio.y))
	return {"base":base,"amount":amount,"remainder":0 if amount*ratio.y>raw else raw%ratio.y}

func plot_harvest_food(index:int) -> int:
	if _r2_base_crop_read or not t10_r2_food or not active():return super.plot_harvest_food(index)
	return int(_r2_plot_quote(index).amount)+_harvest_credits

func farm(index:int,clear:bool=false,crop_id:String="daikon")->String:
	var b:Dictionary=state.battle
	if not t10_r2_food or not active() or index<0 or index>=b.plots.size() or not mature(index):
		return super.farm(index,clear,crop_id)
	var quoted:=_r2_plot_quote(index)
	var pantry_before:int=_harvest_credits # one-time cards are paid by the parent, separately from base crop
	var count:int=b.harvest_count
	var opening:int=b.food
	_r2_base_crop_read=true
	var msg:=super.farm(index,clear,crop_id)
	_r2_base_crop_read=false
	if b.harvest_count<=count:return msg
	# Native harvest already posted terrain/talent/leaf bonuses and applied healing,
	# objectives and pantry credits. Reconcile only the crop portion, not those actions.
	b.food-=int(quoted.base)-int(quoted.amount)
	b.r2_crop_remainder=quoted.remainder
	if quoted.has("v5_den"):
		b.v5_crop_num=quoted.v5_num
		b.v5_crop_den=quoted.v5_den
		if quoted.has("v5_fullrate_count"): b.v5_fullrate_count=quoted.v5_fullrate_count
		# Ledger is in the isolated battle checkpoint; a rejected harvest never appears.
		if not b.has("v5_harvest_receipts"): b.v5_harvest_receipts=[]
		b.v5_harvest_receipts.append({"wave":int(b.wave)+1,"plot":index,"net":int(b.food)-opening,
			"base":quoted.base,"main":quoted.main,"bonus":quoted.bonus,"pantry":pantry_before,"displayed":int(quoted.amount)+pantry_before,"old":quoted.old_ratio,
			"fraction":quoted.ratio,"fullrate_credit":int(quoted.get("fullrate_credit",0)),"quoted":quoted.amount,"remainder":[quoted.v5_num,quoted.v5_den]})
	# Accept the goal only after the final food and remainder are present.
	if b.phase=="goal":complete_goal()
	if quoted.amount==quoted.base:return msg
	return "收获 +%d 粮 · 长线配给"%[b.food-opening]

