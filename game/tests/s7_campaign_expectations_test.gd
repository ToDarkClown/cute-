extends SceneTree
## A01: deterministic account fixtures only; no app window, desktop bridge, or real save.
const Model := preload("res://scripts/garden_guard/model.gd")
const Store := preload("res://scripts/garden_guard/save_store.gd")
const Goals := preload("res://scripts/garden_guard/s7_campaign_expectations.gd")
const Growth := preload("res://scripts/garden_guard/s7_growth.gd")

var assertions := 0
var failures: Array[String] = []
var examples := {}
var results := {}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		failures.append(label)

func gates(nodes: Array) -> Array:
	return nodes.map(func(n): return n.gate)

func ids(items: Array) -> Array:
	return items.map(func(i): return i.id)

func progress(m: Object, n: int, real_unlocks := false) -> void:
	m.state = m.fresh()
	for gate in m.campaign.ordered_ids.slice(0, n):
		m.state.profile.cleared.append(gate)
		if real_unlocks:
			m.unlock_clear(gate)

func audit_catalog(m: Object) -> void:
	var expected := {
		0: ["G002", "G003", "G004"], 3: ["G004", "G005", "G006"],
		4: ["G005", "G006", "G007"], 9: ["G010", "G012", "G015"],
		49: ["G050", "G055", "G060"], 185: ["G190", "G200", "G210"],
		299: ["G300"], 300: [],
	}
	var all := Goals.next_nodes(m, 500)
	var counts := {}
	var found := {}
	var data_before := Growth.items().duplicate(true)
	var milestones := Growth.milestones(m)
	var memory: Dictionary = m.campaign.shipped.duplicate(true)
	for node in all:
		check(not found.has(node.gate), "unique gate " + node.gate)
		found[node.gate] = node
		check(node.primary_id == node.items[0].id, "primary " + node.gate)
		var keys := {}
		var previous := -1
		for row in node.items:
			check(not keys.has(row.id) and row.gate == node.gate, "unique at gate " + row.id)
			keys[row.id] = true
			counts[row.kind] = counts.get(row.kind, 0) + 1
			var priority: int = Goals.PRIORITY[row.kind]
			check(priority >= previous, "priority " + row.id)
			previous = priority
			var visible: String = row.title + row.effect + row.timing
			check(not ["规划", "样板", "评审", "S7-", node.gate].any(func(x): return visible.contains(x)),
				"player wording " + row.id)
			check(not row.id.begins_with("region_") and row.id not in ["garden_plots", "new_boss", "talents"],
				"planned or default " + row.id)
			for tier in row.levels:
				var level := Growth.level(tier.id, tier.level)
				check(level.gate == node.gate and level.text == tier.effect, "runtime tier " + tier.id)
	results.counts = counts
	check(counts.get("guard") == 6 and counts.get("partner") == 3 and counts.get("region") == 5, "roster and regions")
	check(counts.get("chapter_reward", 0) + counts.get("chapter", 0) == m.campaign.chapter_rows.size(), "all chapter ends")
	check(ids(found.G003.items) == ["tool/radish_aid", "crop/leafy"], "tool and crop")
	check(ids(found.G006.items) == ["battle_plot", "talents/G006"] and found.G006.items[1].levels[0].id == "bark", "plot and bark")
	check(ids(found.G010.items) == ["chapter/chapter-01", "garden/irrigation", "talents/G010"], "chapter garden talent")
	check(found.G010.items[0].quote.base == 1600 and found.G010.items[0].quote.chapter == 2000, "exact chapter bonus")
	check(ids(found.G050.items) == ["region/region-02", "chapter/chapter-05", "talents/G050"] and \
		found.G050.items[2].notice_ids == ["advanced", "talents/G050"] and found.G050.items[2].levels.size() == 4,
		"merge advanced marker into actual tiers")
	check(found.G050.items[0].title == "盛夏溪谷" and found.G050.items[0].first_level == "G051", "real region")
	check(found.G100.items[1].kind == "partner" and found.G100.items[1].levels.size() == 8, "eight partners")
	check(found.G010.items[2].timing == "开放第 1 级培养" and found.G050.items[2].timing == "开放第 2 级培养",
		"same-level offers report the actual tier")
	check(found.G100.items[1].timing == "开放 1 星专精培养", "star preview is eligibility, not acquisition")
	check(found.G180.items.back().timing == "开放更多等级培养", "mixed levels never promise a single tier")
	check(found.G300.items[0].quote.chapter == 9000 and found.G300.items.size() == 1, "terminal authored bonus")
	check(Goals.next_nodes(m, 0).is_empty() and Goals.next_nodes(m, -1).is_empty(), "limit")
	var snapshot := Goals.next_nodes(m)
	snapshot[0].items[0].title = "local"
	check(Goals.next_nodes(m)[0].items[0].title != "local", "presentation values do not alias model")
	var start := Time.get_ticks_usec()
	for n in range(m.campaign.ordered_ids.size() + 1):
		var current := Goals.next_nodes(m)
		var label := "after %d" % n
		check(current.size() <= 3 and (not current.is_empty() or n == 300), label + " horizon")
		var last := n - 1
		for row in current:
			var pos: int = m.campaign.positions[row.gate]
			check(pos > last and row.remaining == pos - n + 1 and row.remaining > 0, label + " distance " + row.gate)
			last = pos
		if expected.has(n):
			examples[str(n)] = current
			check(gates(current) == expected[n], label + " gates " + str(gates(current)))
			var copied: Dictionary = m.state.duplicate(true)
			check(Goals.next_nodes(m) == current and Goals.next_nodes(m, 1) == current.slice(0, 1), label + " repeat, result view")
			check(m.state == copied, label + " read only")
		if n < m.campaign.ordered_ids.size():
			m.state.profile.cleared.append(m.campaign.ordered_ids[n])
	results.scan_ms = (Time.get_ticks_usec() - start) / 1000.0
	check(m.campaign.shipped == memory and m.campaign.cached_levels.is_empty(), "no battle map cache churn")
	check(Growth.items() == data_before and Growth.milestones(m) == milestones, "untouched registry and source milestones")

func unusual(m: Object) -> void:
	progress(m, 0)
	check(Goals.next_guard(m).target_id == "fog" and Goals.guard_item(m, "fog").remaining == 4, "nearest guard")
	check(Goals.guard_item(m, "bigmouth").is_empty() and Goals.guard_item(m, "missing").is_empty(), "initial/unknown")
	var p: Dictionary = m.state.profile
	p.campaign_recruits.append("fog")
	p.campaign_legacy_systems = {"third_plot": true, "tools": ["whistle_focus", "radish_aid"], "crops": ["leafy"]}
	p.growth_ranks.bark = 1
	check(Goals.next_guard(m).target_id == "mushroom" and Goals.guard_item(m,"fog").is_empty(), "already owns guard")
	check(Goals.next_nodes(m)[0].gate == "G007", "grandfathered tools/crop/plots/facilities and owned bark")
	p.erase("campaign_recruits")
	p.unlocked.append("fog")
	check(Goals.guard_item(m,"fog").is_empty(), "missing modern recruit list uses legacy unlocks")
	progress(m, 0)
	p = m.state.profile
	p.cleared = ["G001", "G003", "S7M01", "G003", "L01", "G900"]
	check(Goals.remaining_to(m, "G002") == 1 and Goals.remaining_to(m, "G003") == 0, "foreign IDs and duplicates")
	check(Goals.remaining_to(m, "G004") == -1 and Goals.next_nodes(m)[1].remaining == -1, "discontinuous chain not guessed")
	check(Goals.remaining_to(m, "S7M01") == -1 and Goals.remaining_to(m, "G900") == -1, "not formal")
	p.cleared = []
	var entry: Dictionary = m.campaign.entries.G003
	var original: String = entry.unlock_after
	entry.unlock_after = "G001"
	check(Goals.remaining_to(m, "G003") == 2, "real bypass edge")
	entry.unlock_after = "G003"
	check(Goals.remaining_to(m, "G004") == -1, "cycle")
	entry.unlock_after = "G999"
	check(Goals.remaining_to(m, "G003") == -1, "orphan")
	entry.unlock_after = original
	var first: Dictionary = m.campaign.entries.G051
	first.unlock_after = "G049"
	check(Goals.next_nodes(m, 100).any(func(n): return n.gate == "G049" and n.items[0].kind == "region"), "region uses actual prior")
	first.unlock_after = "G050"
	var chapters: Array = m.campaign.chapter_rows
	m.campaign.chapter_rows = chapters.filter(func(c): return c.number not in [13,14])
	progress(m, 129)
	check(gates(Goals.next_nodes(m)) == ["G130","G140","G150"], "third talent yields to a reachable chapter")
	check(gates(Goals.next_nodes(m, 4)) == ["G130","G140","G145","G150"], "no replacement when asked for all")
	m.campaign.chapter_rows = chapters
	progress(m, 185)
	m.campaign.overrides.G190 = {"id":"G190","economy":{"first":101,"chapter_end":0},"unlock_after":"G189"}
	check(Goals.next_nodes(m)[0].items[0].kind == "chapter", "no invented bonus")
	m.campaign.overrides.erase("G190")
	for marker in ["editor_preview", "growth_preview"]:
		m.state.battle = {"level":"G186",marker:true}
		check(Goals.next_nodes(m).is_empty(), "isolated " + marker)
	m.state.battle = {"level":"S7M01"}
	check(Goals.next_nodes(m).is_empty(), "isolated sample")
	m.state.battle = {}
	m.trial_level = "G186"
	check(Goals.next_nodes(m).is_empty(), "isolated trial")
	m.trial_level = ""

func play(m: Object, gate: String) -> Dictionary:
	var ok: bool = m.start_mission(false, gate)
	check(ok, "start " + gate)
	if not ok:
		return {}
	var battle: Dictionary = m.state.battle
	battle.phase = "victory"
	check(Goals.opened_items(m, battle).is_empty(), "not settled " + gate)
	check(m.settle(), "settle " + gate)
	return battle

func result_cases(m: Object) -> void:
	for gate in ["G003", "G004", "G005", "G006", "G010", "G050", "G100"]:
		progress(m, m.campaign.positions[gate], true)
		var expected: Array = Goals.next_nodes(m, 1)[0].items.filter(func(i): return i.kind not in ["chapter_reward","chapter"])
		var b := play(m, gate)
		var previous: Dictionary = m.state.duplicate(true)
		var opened := Goals.opened_items(m, b)
		results[gate] = ids(opened)
		check(opened == expected, "before/after " + gate + str(ids(opened)))
		check(Goals.opened_items(m, b) == opened and previous == m.state, "query never consumes " + gate)
		if gate in ["G003", "G004", "G005", "G006"]:
			var no_evidence := b.duplicate(true)
			no_evidence.erase("campaign_recruits")
			no_evidence.erase("campaign_systems")
			check(Goals.opened_items(m, no_evidence).all(func(i): return i.kind == "talent"), "legacy proof missing " + gate)
		var other := b.duplicate(true)
		other.growth_preview = true
		check(Goals.opened_items(m, other).is_empty(), "preview hidden " + gate)
		other = b.duplicate(true)
		other.first_clear = false
		check(Goals.opened_items(m, other).is_empty(), "replay hidden " + gate)
		if gate == "G004":
			var next := Goals.next_nodes(m)
			var replay := play(m, "G002")
			check(next[0].gate == "G005" and Goals.next_nodes(m) == next and Goals.opened_items(m, replay).is_empty(),
				"replay earlier level never moves frontier")
	progress(m, 2, true)
	m.state.profile.campaign_legacy_systems = {"tools":["radish_aid"], "crops":["leafy"], "third_plot":true}
	var legacy := play(m, "G003")
	check(Goals.opened_items(m, legacy).is_empty(), "no false opening for preserved permissions")
	progress(m, 2, true)
	check(m.start_mission(false, "G003"), "save-failure setup")
	m.state.battle.phase = "victory"
	m.economy_persist = func(): return false
	check(not m.settle() and m.terminal_payment_pending and "G003" not in m.state.profile.cleared, "commit rolled back")
	check(Goals.opened_items(m, m.state.battle).is_empty() and Goals.next_nodes(m).is_empty(), "pending never advertises a reward")
	m.economy_persist = Callable()
	m.terminal_payment_pending = false

func reload_case(m: Object) -> void:
	progress(m, 5, true)
	var battle := play(m, "G006")
	var store := Store.new()
	store.folder = "user://test_s7_expectation_reload"
	var opened := Goals.opened_items(m, battle)
	var after := Goals.next_nodes(m)
	check(not opened.is_empty() and not m.state.profile.growth_notices.is_empty(), "unread first-clear fixture")
	check(store.save(m.state), "save actual victory: " + store.error)
	for consumed in [false, true]:
		progress(m, 0)
		var worker := Thread.new()
		var launched := worker.start(store.load_state)
		check(launched == OK, "load isolated profile on a worker")
		if launched != OK:
			return
		check(Goals.next_nodes(m)[0].gate == "G002", "current profile stays in effect until swap")
		while worker.is_alive():
			await process_frame
		var loaded: Variant = worker.wait_to_finish()
		check(loaded is Dictionary, "load response " + store.error)
		if not loaded is Dictionary:
			return
		m.state = loaded
		var previous: Dictionary = m.state.duplicate(true)
		check(Goals.next_nodes(m) == after and Goals.opened_items(m, m.state.battle) == opened, "live switch and restart")
		check(previous == m.state and m.state.profile.growth_notices.is_empty() == consumed, "read state unchanged")
		if not consumed:
			check(not m.take_growth_notices().is_empty(), "exercise existing separate consumer")
			check(store.save(m.state), "save after existing consumer")
	results.reload = "before and after notification consumption"

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args or DisplayServer.get_name() != "headless" \
			or not OS.get_user_data_dir().replace("\\","/").to_lower().contains("/s5_s7_campaign_expectations_test_"):
		quit(2)
		return
	var model := Model.new()
	audit_catalog(model)
	unusual(model)
	result_cases(model)
	await reload_case(model)
	var f := FileAccess.open(args[0], FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"examples":examples,"results":results}, "\t"))
	f.close()
	print("A01 checks ", assertions, " failures ", failures, " data: ", results)
	quit(0 if failures.is_empty() else 1)
