extends RefCounted

const SAVE_ROOT := "user://economy_dev"
const PROFILES := {"A": 0, "B": 10, "C": 50, "D": 100, "E": 0, "F": 0}
const METRICS := {"income":0, "spend":0, "active_seconds":0.0,
	"regular":0, "first":0, "time_cap_withheld":0, "wallet_cap_withheld":0,
	"score_sum":0, "best_score":0, "clears":0, "failed_rounds":0, "settlements":0}

var started := Time.get_ticks_usec()
var folder: String
var profile_id: String
var income := 0
var spend := 0
var elapsed_active := 0.0
var production := 0.0
var parallel := 0.0
var channels: Dictionary = {}
var failures: Dictionary = {}
var pending_arcade: Dictionary = {}
var export_thread: Thread


static func from_args(args: PackedStringArray) -> RefCounted:
	if not OS.has_feature("editor") or "--economy-dev" not in args:
		return null
	var id := "A"
	var session := "default"
	for arg in args:
		if arg.begins_with("--economy-profile="):
			id = arg.get_slice("=", 1).to_upper()
		if arg.begins_with("--economy-run="):
			session = arg.get_slice("=", 1)
	var valid_session := RegEx.create_from_string("^[a-zA-Z0-9_-]{1,48}$")
	if not PROFILES.has(id) or valid_session.search(session) == null:
		push_error("Invalid economy test profile or run name")
		return null
	var tracker := new()
	tracker.profile_id = id
	tracker.folder = "%s/%s/%s" % [SAVE_ROOT, id, session]
	return tracker


func seed(model: RefCounted) -> void:
	var ids: Array = model.campaign.ids()
	for id in ids.slice(0, int(PROFILES[profile_id])):
		model.state.profile.cleared.append(id)
		model.unlock_clear(id)
	if not ids.is_empty():
		model.start_mission(false, ids[mini(ids.size() - 1, int(PROFILES[profile_id]))])
	if profile_id == "E":
		var expansion_cost := 0
		for price in model.Economy.config().plots:
			expansion_cost += int(price)
		model.add_coins(expansion_cost)
		for _plot in range(3):
			if not model.camp_goals.buy_plot():
				push_error("Economy test fixture could not unlock all plots")
		model.state.camp.auto_care = true
		for plot in model.camp_goals.production_plots():
			plot.auto = true
		model.state.mode = "garden"
	elif profile_id == "F":
		model.add_coins(model.Wallet.MAX_BALANCE - model.state.profile.coins)


func bucket(channel: String) -> Dictionary:
	if not channels.has(channel):
		channels[channel] = METRICS.duplicate()
	return channels[channel]


func reject(reason: String) -> void:
	failures[reason] = int(failures.get(reason, 0)) + 1


func observe_committed(state: Dictionary, before: Dictionary) -> void:
	var recent: Array = state.profile.economy.recent
	if recent.is_empty():
		return
	var entry: Dictionary = recent.back()
	var prior: Array = before.profile.economy.recent
	if not prior.is_empty() and prior.back().tx_id == entry.tx_id and prior.back().source == entry.source:
		return
	if entry.source == "cabinet_return" and recent.size() >= 2:
		var stake: Dictionary = recent[-2]
		if stake.source == "cabinet_stake" and stake.tx_id == entry.tx_id:
			observe_entry(stake, state, before)
	observe_entry(entry, state, before)

func observe_entry(entry: Dictionary, state: Dictionary, before: Dictionary) -> void:
	var channel: String = entry.source
	if channel == "campaign":
		channel += "/first" if state.battle.first_clear else "/replay"
	elif channel == "garden":
		channel += "/" + entry.tx_id.get_slice("/", 1)
	elif channel in ["arcade", "cabinet_stake", "cabinet_return"]:
		channel = entry.tx_id.get_slice("/", 0)
	var row := bucket(channel)
	var amount: int = entry.applied
	if amount < 0:
		row.spend -= amount
		spend -= amount
	else:
		row.income += amount
		income += amount
		row.wallet_cap_withheld += maxi(0, int(entry.requested) - amount)
	if entry.source != "cabinet_stake":
		row.settlements += 1
	if channel.begins_with("campaign/"):
		row.clears += 1
	if entry.source == "arcade" and pending_arcade.get("tx_id") == entry.tx_id:
		row.regular += int(pending_arcade.regular)
		row.first += int(pending_arcade.first)
		row.time_cap_withheld += int(pending_arcade.withheld)
		row.wallet_cap_withheld += maxi(0, int(pending_arcade.regular + pending_arcade.first) - int(entry.requested))
		row.clears += int(pending_arcade.stage > 0)
		var result: Dictionary = state.camp.activity_result
		var active: Dictionary = state.camp.activity
		var finished: bool = pending_arcade.marker == "end" or pending_arcade.marker == "flight"
		var score := int(result.get("score", active.get("score", 0)))
		row.best_score = maxi(int(row.best_score), score)
		if finished:
			row.score_sum += score
		var former: Dictionary = before.camp.activity
		if pending_arcade.marker.begins_with("retry/") or (
				finished and (active.get("phase") == "lost" or (
				former.get("ended", false) and not former.get("won", false) and channel != "play_pea"))):
			row.failed_rounds += 1
		pending_arcade.clear()


func tick(active_channel: String, seconds: float, production_seconds: float, record_production: bool = true) -> void:
	if record_production:
		production += production_seconds
	if active_channel.is_empty() or seconds <= 0:
		return
	elapsed_active += seconds
	parallel += minf(seconds, production_seconds)
	bucket(active_channel).active_seconds += seconds
	if active_channel.begins_with("campaign/"):
		bucket("campaign").active_seconds += seconds


func snapshot(wallet: int) -> Dictionary:
	var breakdown := channels.duplicate(true)
	for id in ["campaign","campaign/first","campaign/replay","garden/1","garden/2","garden/3","garden/4",
			"play_pea","play_ball","play_bubble","play_marble","play_pinball","play_sky","play_fruit","play_slots",
			"talent","shop","toy","furniture","garden_plot","card_pack","card_buy","card_return","card_page","typing"]:
		if not breakdown.has(id):
			breakdown[id] = METRICS.duplicate()
	breakdown.campaign.income = breakdown["campaign/first"].income + breakdown["campaign/replay"].income
	breakdown.card_pack.income = breakdown.card_return.income + breakdown.card_page.income
	breakdown.card_pack.spend = breakdown.card_buy.spend
	for plot in range(1, 5):
		breakdown["garden/%d" % plot].active_seconds = production
	for row in breakdown.values():
		var seconds: float = row.active_seconds
		row.coins_per_minute = row.income * 60.0 / seconds if seconds > 0 else 0.0
		row.coins_per_hour = row.coins_per_minute * 60.0
	return {"schema":1, "test_profile":profile_id, "wallet":wallet, "gross_income":income,
		"spend":spend, "net_income":income-spend, "real_seconds":(Time.get_ticks_usec()-started)/1000000.0,
		"effective_seconds":elapsed_active, "garden_production_seconds":production,
		"parallel_seconds":parallel,
		"coins_per_effective_minute":income * 60.0 / elapsed_active if elapsed_active > 0 else 0.0,
		"coins_per_effective_hour":income * 3600.0 / elapsed_active if elapsed_active > 0 else 0.0, "transaction_rejections":failures.duplicate(), "channels":breakdown}


func export_report(wallet: int) -> String:
	if export_thread != null and export_thread.is_alive():
		return ""
	finish_export()
	var directory := ProjectSettings.globalize_path(folder + "/reports")
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return ""
	var path := "%s/economy-%d-%d.json" % [directory, int(Time.get_unix_time_from_system()), Time.get_ticks_usec()]
	export_thread = Thread.new()
	if export_thread.start(write_report.bind(path, snapshot(wallet))) != OK:
		export_thread = null
		return ""
	return path


func finish_export() -> void:
	if export_thread != null:
		export_thread.wait_to_finish()
		export_thread = null


static func write_report(path: String, data: Dictionary) -> void:
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		push_error("Economy statistics export failed: " + path)
		return
	file.store_string(JSON.stringify(data, "\t"))
	var error := file.get_error()
	file.close()
	if error != OK or DirAccess.rename_absolute(temporary, path) != OK:
		push_error("Economy statistics export failed: " + path)
