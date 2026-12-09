extends RefCounted
## Original S7-4 dragonfly art. Three transparent SVG layers, rasterized once.
## Art coordinates: (18,17) is the flight anchor, -Y faces the nose.
const SIZE := Vector2(19, 18)
const DRAW_RECT := Rect2(-SIZE * 0.5, SIZE)
const SVG_OPEN := '<svg xmlns="http://www.w3.org/2000/svg" width="36" height="34" viewBox="0 0 36 34">'
const REAR_SVG := """
<path d="M19.1 17.8C22.3 17.4 28.8 18.1 32.4 19.8C34.9 21 34.2 22.2 32.2 22.3C27.9 22.4 22.4 19.8 19.1 18.8Z" fill="#bcded6" fill-opacity=".84" stroke="#547f77" stroke-width=".98" stroke-linejoin="round"/>
<path d="M23.4 18.8C27.2 19.5 29.6 20.2 32 21.1" fill="none" stroke="#f3f9df" stroke-width="1.04" stroke-linecap="round"/>
"""
const FRONT_SVG := """
<path d="M19.25 15.1C22.8 13.6 29.7 12.45 33.05 12.8C35.35 13.06 35.78 14.5 33.3 15.35C30.38 16.41 23.32 16.3 19.35 16.25Z" fill="#eef0c8" fill-opacity=".95" stroke="#6e947a" stroke-width=".98" stroke-linejoin="round"/>
<path d="M23.7 14.98Q28.85 14.13 32.32 13.91" fill="none" stroke="#fff9db" stroke-width="1.02" stroke-linecap="round"/>
"""
const BODY_SVG := """
<defs>
 <linearGradient id="tail" x1="0" y1="0" x2="1" y2="0"><stop stop-color="#4e8e7e"/><stop offset=".54" stop-color="#89bea1"/><stop offset="1" stop-color="#589887"/></linearGradient>
 <linearGradient id="back" x1="0" y1="0" x2=".8" y2="1"><stop stop-color="#93bba1"/><stop offset="1" stop-color="#3f8377"/></linearGradient>
</defs>
<!-- Slim abdomen, much narrower than the chest; familiar dragonfly proportions. -->
<path d="M16.45 17.4C16.04 20.7 16.27 27.5 16.92 31.2Q17.14 32.68 17.95 33.1Q18.84 32.85 19.03 31.4C19.65 27.28 19.74 21.8 19.55 17.4Z" fill="url(#tail)" stroke="#426a60" stroke-width="1.15" stroke-linejoin="round"/>
<path d="M17.8 21.1V24M17.9 25.75V27.5M17.96 29.0V30.22" fill="none" stroke="#e0de9a" stroke-width=".96" stroke-linecap="round"/>
<path d="M15.12 12.6C13.8 15.05 13.7 19.95 16.6 21.28Q18 21.84 19.45 21.12C22.08 19.65 22.04 15.3 20.95 12.65Z" fill="url(#back)" stroke="#426a60" stroke-width="1.08"/>
<path d="M17.3 14.1L16.5 16L16.55 18.1" fill="none" stroke="#c9dfaa" stroke-width="1.06" stroke-linecap="round"/>
<!-- Dragonfly eyes sit at either side of the head, not on a drawn-on face. -->
<path d="M18 5.27C20.55 5.2 22.48 6.72 22.55 9.33Q22.58 12.6 18 13.15Q13.52 12.62 13.53 9.3C13.6 6.8 15.47 5.26 18 5.27Z" fill="#83b5a0" stroke="#426a60" stroke-width="1.11"/>
<ellipse cx="15.42" cy="8.91" rx="1.93" ry="2.17" fill="#3b5a54"/>
<ellipse cx="20.58" cy="8.91" rx="1.93" ry="2.17" fill="#3b5a54"/>
<circle cx="15.1" cy="8.27" r=".68" fill="#f4f7d9"/><circle cx="20.26" cy="8.27" r=".68" fill="#f4f7d9"/>
<path d="M17.45 6.75Q18 6.36 18.58 6.75" fill="none" stroke="#d5e1a9" stroke-width=".75" stroke-linecap="round"/>
"""

static var art: Array[Texture2D] = []

static func render_parts() -> Array[Image]:
	var parts: Array[Image] = []
	for fragment: String in [REAR_SVG, FRONT_SVG, BODY_SVG]:
		var part := Image.new()
		if part.load_svg_from_string(SVG_OPEN + fragment + "</svg>", 3.0) != OK:
			return []
		parts.append(part)
	return parts

static func warm() -> bool:
	if art.size() == 3:
		return true
	var parts := render_parts()
	if parts.size() != 3:
		return false
	for part in parts:
		art.append(ImageTexture.create_from_image(part))
	return true

static func paint(canvas: Node2D, at: Vector2, heading: float, perched: bool, t: float, index: int) -> void:
	if art.size() != 3:
		return
	var angle := heading + PI * 0.5
	var pulse := 0.92 if perched else 0.79 + 0.21 * absf(sin(t * 35.0 + float(index) * 1.67))
	var rear := 0.88 if perched else 0.77 + 0.23 * absf(sin(t * 35.0 + float(index) * 1.67 - 0.6))
	for side in [-1.0, 1.0]:
		canvas.draw_set_transform(at, angle, Vector2(float(side) * rear, 1.0))
		canvas.draw_texture_rect(art[0], DRAW_RECT, false)
	for side in [-1.0, 1.0]:
		canvas.draw_set_transform(at, angle, Vector2(float(side) * pulse, 1.0))
		canvas.draw_texture_rect(art[1], DRAW_RECT, false)
	canvas.draw_set_transform(at, angle)
	canvas.draw_texture_rect(art[2], DRAW_RECT, false)
	canvas.draw_set_transform(Vector2.ZERO)
