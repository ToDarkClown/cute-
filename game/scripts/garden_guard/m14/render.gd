extends RefCounted
## Normal players always use the conservative renderer. Experiment selection
## is a property of the isolated host, not an environment knob for players.
static func install(app)->void:
	if not is_instance_valid(app) or not is_instance_valid(app.main_view) or not app.main_view.has_method("m14_set_render"):return
	var host=app.campaign_host
	var player:bool=is_instance_valid(host) and host.has_method("uses_player_profile") and host.uses_player_profile()
	var qa:bool=player and not OS.has_feature("template") and "--test-user" in OS.get_cmdline_user_args() and host.has_method("allows_timed_comparison") and host.allows_timed_comparison()
	# Keep the historical candidate and its comparison renderer; never expose
	# that legacy variable in the real campaign, even on its QA host.
	app.main_view.m14_set_render(not player and OS.get_environment("M14_PERF_RENDER")=="1")
	app.model.m15_geometry_enabled=qa and OS.get_environment("GG_M15_GEOMETRY")=="B"
	app.model.m15_geometry_receipt=qa and OS.get_environment("GG_M15_TIMING")=="1"
