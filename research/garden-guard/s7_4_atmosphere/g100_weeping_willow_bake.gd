extends SceneTree
func _initialize() -> void:
	if "--test-user" not in OS.get_cmdline_user_args():
		quit(2)
		return
	var source := ProjectSettings.globalize_path("res://../research/garden-guard/s7_4_atmosphere/g100_weeping_willow_source.svg")
	var png := ProjectSettings.globalize_path("res://../tmp/g100_weeping_willow.png")
	var art := Image.new()
	var result := art.load_svg_from_string(FileAccess.get_file_as_string(source),1.0)
	if result != OK or art.get_used_rect().size.x < 160 or art.get_pixel(0,0).a != 0.0:
		push_error("Willow did not render as a transparent sprite")
		quit(1)
		return
	var grain := FastNoiseLite.new()
	grain.seed = 761091
	grain.frequency = 0.062
	var paper := FastNoiseLite.new()
	paper.seed = 29181
	paper.frequency = 0.145
	for y in art.get_height():
		for x in art.get_width():
			var c := art.get_pixel(x,y)
			if c.a <= 0.04:
				continue
			var grit := float(posmod((x * 73856093) ^ (y * 19349663) ^ (x*y*83492791),1021)) / 1020.0 - 0.5
			var q := grain.get_noise_2d(x,y) * 0.12 + paper.get_noise_2d(x,y) * 0.082 + grit * 0.096
			var sun := 0.027 * (1.0 - smoothstep(22.0,152.0,float(y))) * (1.0 - float(x)*0.70/264.0)
			art.set_pixel(x,y,Color(clampf(c.r + q + sun,0.0,1.0),clampf(c.g + q + sun*0.7,0.0,1.0),clampf(c.b + q*0.78,0.0,1.0),c.a))
	print("WILLOW_RASTER ",art.get_size()," opaque bounds ",art.get_used_rect())
	quit(int(art.save_png(png) != OK))
