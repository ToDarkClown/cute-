extends RefCounted
## M14 isolated opt-in only. No global render settings, image replacement or tick alteration.
static func install(app)->void:
	if is_instance_valid(app) and is_instance_valid(app.main_view) and app.main_view.has_method("m14_set_render"):
		app.main_view.m14_set_render(OS.get_environment("M14_PERF_RENDER")!="0")
