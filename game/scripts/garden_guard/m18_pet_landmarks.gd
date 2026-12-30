extends RefCounted
## Measurements on the actual 4x4 neutral skin sheets. Positions are in a
## 128x128 source cell, before centering, mirroring, DPI or HD resizing.
## The two curled battle poses attach to the upper fold, not an invisible ear.
const DOG_EAR_LIFE := [
	Vector2(76,48), Vector2(76,46), Vector2(76,47), Vector2(76,49),
	Vector2(76,48), Vector2(77,45), Vector2(76,47), Vector2(74,47),
	Vector2(76,52), Vector2(80,50), Vector2(76,52), Vector2(71,52),
	Vector2(75,69), Vector2(75,69), Vector2(74,50), Vector2(65,46)]
const DOG_EAR_BATTLE := [
	Vector2(76,48), Vector2(76,46), Vector2(76,47), Vector2(76,49),
	Vector2(76,48), Vector2(77,45), Vector2(76,47), Vector2(74,47),
	Vector2(74,47), Vector2(77,45), Vector2(77,43), Vector2(75,49),
	Vector2(59,57), Vector2(50,64), Vector2(73,43), Vector2(77,50)]
const DOG_MOUTH := [
	Vector2(98,65), Vector2(98,64), Vector2(98,65), Vector2(98,65),
	Vector2(98,65), Vector2(97,65), Vector2(98,63), Vector2(98,60),
	Vector2(96,68), Vector2(96,69), Vector2(96,68), Vector2(94,62),
	Vector2(99,75), Vector2(99,75), Vector2(88,66), Vector2(83,54)]
const CENTER := Vector2(64,64)

# E0, A1, A2, B1, B2. Centered in the rendered 128-unit tile, on the
# near ear / box rim / outer leaf. Exclude sparks, rockets and floating shields.
const CROWNS := {
	"m18_skin_corgi_stickdog": [Vector2.ZERO,Vector2(18,-32),Vector2(20,-34),Vector2(12,-22),Vector2(6,-15)],
	"m18_skin_corgi_cabbage": [Vector2(-4,-29),Vector2(-6,-28),Vector2(6,-18),Vector2(-6,-30),Vector2(-4,-25)],
	"m18_skin_cat_tissuebox": [Vector2(14,-12),Vector2(16,-6),Vector2(18,6),Vector2(15,-6),Vector2(16,8)],
	"m18_skin_cat_liquid": [Vector2(17,15),Vector2(18,9),Vector2(24,18),Vector2(12,10),Vector2(-9,8)],
	"m18_skin_cat_neon": [Vector2(16,-17),Vector2(18,-15),Vector2(18,-15),Vector2(18,-15),Vector2(18,-15)],
}
const MUZZLES := [Vector2(36,4),Vector2(42,-16),Vector2(44,-18),Vector2(36,-6),Vector2(44,6)]
const CABBAGE_MUZZLES := [Vector2(29,9),Vector2(31,8),Vector2(36,12),Vector2(29,9),Vector2(30,9)]

static func install_battle_fit(frames: SpriteFrames, skin: String, form: String) -> void:
	if not CROWNS.has(skin) or frames.has_meta(&"m16r_ear_tracks"):
		return
	var variant := 0
	if not form.is_empty():
		var second := form.begins_with("bigmouth_cover") or form.begins_with("claude_trap")
		variant = form.right(1).to_int() + (2 if second else 0)
	var pivot: Vector2 = CROWNS[skin][variant]
	var tracks := {}
	var contacts := {}
	var dog := skin == "m18_skin_corgi_stickdog"
	for clip in frames.get_animation_names():
		var strip := []
		var points := []
		for i in frames.get_frame_count(clip):
			var tile := frames.get_frame_texture(clip,i) as AtlasTexture
			var p := tile.region.position / tile.region.size
			var idx := int(p.y)*4 + int(p.x)
			# The painted poses lean about the planted feet. Use the tile
			# index so bites, strikes and recovery aliases stay synchronized.
			var dx := float([0,1,0,-1,3,1,-3,-1,-5,5,9,1,-8,-4,-5,10][idx])
			var dy := float([0,-1,0,1,4,2,4,0,3,-1,0,1,11,4,4,1][idx])
			var shift := Vector2(dx,dy)
			if skin.ends_with("cat_neon"):
				shift = Vector2(dx*.54,dy+3.)
			strip.append(pivot+shift)
			if dog or skin.ends_with("cabbage"):
				var mouth: Vector2 = MUZZLES[variant] if dog else CABBAGE_MUZZLES[variant]
				points.append(mouth+shift*.7)
		tracks[String(clip)] = strip
		if not points.is_empty(): contacts[String(clip)] = points
	frames.set_meta(&"m16r_ear_tracks",tracks)
	if not contacts.is_empty(): frames.set_meta(&"m18_contact",contacts)


static func install(frames: SpriteFrames, source: Image, cell: int, skin: String, life: bool) -> void:
	var dog := skin == "m18_skin_corgi_stickdog"
	if not life and not dog: return
	var soles: Array[float] = []
	if life:
		# Measure the displayed image once per cache entry. Ignore isolated
		# translucent fringe pixels, never scan the texture during animation.
		var stride := maxi(1, floori(float(cell)/128.))
		for tile in 16:
			var start := Vector2i(tile%4, tile/4) * cell
			var bottom := -1
			for y in range(cell-1, -1, -1):
				var solid := 0
				for x in range(0, cell, stride):
					if source.get_pixel(start.x+x, start.y+y).a >= .60:
						solid += 1
						if solid >= 3: break
				if solid >= 3:
					bottom = y
					break
			soles.append(128.*float(bottom+1)/float(cell) - 64.)
	var feet := {}
	var mouths := {}
	var ears := {}
	for clip in frames.get_animation_names():
		var sole_strip: Array = []
		var mouth_strip: Array = []
		var ear_strip: Array = []
		for i in frames.get_frame_count(clip):
			var tile := frames.get_frame_texture(clip,i) as AtlasTexture
			var idx := roundi(tile.region.position.y / cell)*4 + roundi(tile.region.position.x / cell)
			if dog:
				ear_strip.append((DOG_EAR_LIFE[idx] if life else DOG_EAR_BATTLE[idx])-CENTER)
				if life: mouth_strip.append(DOG_MOUTH[idx]-CENTER)
			elif life and skin == "m18_skin_corgi_cabbage":
				# Other bigmouth life skin is a talking cabbage, not an M16 muzzle.
				var mouth := Vector2(90,66) if idx < 12 else (Vector2(90,77) if idx < 14 else Vector2(87,58))
				mouth_strip.append(mouth-CENTER)
			if life: sole_strip.append(soles[idx])
		if not sole_strip.is_empty(): feet[String(clip)] = sole_strip
		if not mouth_strip.is_empty(): mouths[String(clip)] = mouth_strip
		if not ear_strip.is_empty(): ears[String(clip)] = ear_strip
	if not ears.is_empty():
		# Existing rig interface for frame-owned ear tracks (in centered units).
		frames.set_meta(&"m16r_ear_tracks",ears)
	if life:
		frames.set_meta(&"m18_sole",feet)
		frames.set_meta(&"m18_mouth",mouths)
