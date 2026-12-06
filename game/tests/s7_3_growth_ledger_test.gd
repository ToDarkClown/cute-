extends "res://tests/s5_campaign_test.gd"

const Ledger := preload("res://scripts/garden_guard/s7_3_growth_ledger.gd")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 3 or not "--test-user" in args:
		quit(2)
		return
	var manifest: Dictionary = Model.Campaign.read_json(args[1])
	var payouts: Array = manifest.progression_payouts
	var profiles := {}
	for id in Ledger.Profiles.PROFILES:
		var model := Model.new()
		for stage_id in model.campaign.ids():
			model.state.profile.cleared.append(stage_id)
			model.unlock_clear(stage_id)
		var receipt := Ledger.apply(model, id, payouts, payouts.size())
		if id != "G":
			check(receipt.spent <= receipt.budget, id + " within main campaign budget")
			check(receipt.remaining == receipt.opening + receipt.income - receipt.spent, id + " wallet reconciles")
			var ranks := {}
			for row in receipt.purchases:
				check(row.rank == ranks.get(row.id, 0) + 1 and row.after >= row.gate.trim_prefix("G").to_int(),
					id + " legal tier and unlock " + row.id)
				ranks[row.id] = row.rank
		profiles[id] = receipt
	var output := FileAccess.open(args[0], FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions": assertions, "failures": failures,
		"status": "candidate", "payout_by_clear": payouts, "profiles": profiles}, "\t"))
	output.close()
	quit(0 if failures.is_empty() else 1)
