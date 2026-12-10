extends RefCounted
## Four original dry-brushed river-stone sprites, baked once per session.
## Layout tuples are center X/Y, radii, rotation, and a palette offset.
const MODELS := [
	[[39,28,22,15,-.20,0],[64,37,13,9,.26,1]],
	[[37,24,21,15,.10,1],[64,31,16,12,-.31,0],[49,42,11,8,.21,2]],
	[[36,25,20,15,-.19,2],[62,24,16,11,.20,0],[70,42,11,8,-.27,1],[43,42,12,9,.16,0]],
	[[39,22,21,15,.22,1],[64,27,16,11,-.10,2],[28,39,12,9,-.19,0],[51,42,13,9,.12,0],[72,43,8,6,.31,1]],
]
const PALE := [Color("#d6cfad"),Color("#c5c8a9"),Color("#d0c6a8")]
const MID := [Color("#a7a38f"),Color("#acb1a4"),Color("#aaa28b")]
const DARK := [Color("#75766b"),Color("#727f72"),Color("#827e6f")]
static var _cache: Dictionary = {}


static func texture(variant: int) -> ImageTexture:
	variant = clampi(variant,0,MODELS.size()-1)
	if not _cache.has(variant):
		_cache[variant] = _paint(variant)
	return _cache[variant]


static func _grain(x: int, y: int, seed: int) -> float:
	return float(posmod(x*131 + y*73 + x*y*23 + seed*61 + x*x*11 + y*y*7,179))/178.0


static func _paint(variant: int) -> ImageTexture:
	const SCALE := 2
	var canvas := Image.create_empty(96*SCALE,58*SCALE,false,Image.FORMAT_RGBA8)
	var models: Array = MODELS[variant]
	for y in canvas.get_height():
		for x in canvas.get_width():
			var p := Vector2(x,y)/float(SCALE)
			var color := Color.TRANSPARENT
			for i in models.size():
				var r: Array = models[i]
				var foot := (p - Vector2(r[0]+1.2,r[1]+r[3]*.77))/Vector2(r[2]*1.07,r[3]*.45)
				var shade := (1.0-smoothstep(.24,1.3,foot.length()))*.35
				color = color.blend(Color(.25,.28,.21,shade))
			for i in models.size():
				var r: Array = models[i]
				var shade_index: int = r[5]
				var q := (p-Vector2(r[0],r[1])).rotated(-float(r[4]))/Vector2(r[2],r[3])
				var angle := q.angle()
				var seed := variant * 7 + i * 53
				# Each stone has its own rounded asymmetry and flatter foot.
				var shape := q.length() + .075*sin(angle*3.0+seed*.52) + .053*cos(angle*5.0-seed*.23)
				shape += .055*smoothstep(.54,1.0,q.y)
				if shape > 1.055:
					continue
				var grain := _grain(x,y,seed)
				var light := clampf(.50-q.y*.44-q.x*.25+.09*sin(q.x*3.4+q.y*2.7),0.0,1.0)
				var stone: Color = DARK[shade_index].lerp(MID[shade_index],smoothstep(.02,.52,light))
				stone = stone.lerp(PALE[shade_index],smoothstep(.28,.96,light))
				var wash := .045*sin(q.y*5.7-q.x*2.4+seed) + .016*sin(q.x*17.0+q.y*11.0+seed)
				stone = stone.lightened(maxf(0.0,grain*.165-.04+wash))
				stone = stone.darkened(maxf(0.0,.10-grain*.16-wash))
				var facing := clampf(q.y*.65+q.x*.35,0.0,1.0)
				stone = stone.darkened(smoothstep(.72,1.03,shape)*facing*.21)
				if grain > .96:
					stone = stone.lightened(.13)
				stone.a = 1.0-smoothstep(.966,1.048,shape)
				color = color.blend(stone)
			canvas.set_pixel(x,y,color)
	return ImageTexture.create_from_image(canvas)
