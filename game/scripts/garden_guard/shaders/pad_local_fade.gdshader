shader_type canvas_item;
render_mode unshaded;

// Softly attenuates a local scenery edge around a specific guard pad
// without translating the parent scenery piece, and optionally strips
// pure-black underground export artifacts (plus their 1-2px dark bevel rim)
// without altering PNG bytes.

uniform vec2 board_top_left = vec2(0.0, 0.0);
uniform vec2 draw_size = vec2(1.0, 1.0);
uniform vec2 pad_center = vec2(-9999.0, -9999.0);
uniform float inner_radius = 24.0;
uniform float outer_radius = 44.0;
uniform float min_alpha = 0.12;
uniform bool strip_buried_black = false;
uniform bool strip_dark_silhouette = false;

float buried_score(vec4 s) {
	float smx = max(s.r, max(s.g, s.b));
	return step(0.06, s.a) * (1.0 - smoothstep(0.05, 0.15, smx));
}

void fragment() {
	vec2 board_pos = board_top_left + UV * draw_size;
	float dist = distance(board_pos, pad_center);
	float keep = mix(min_alpha, 1.0, smoothstep(inner_radius, outer_radius, dist));
	if (strip_buried_black) {
		float mx = max(COLOR.r, max(COLOR.g, COLOR.b));
		keep *= smoothstep(0.05, 0.14, mx);
		if (mx < 0.52 && COLOR.a > 0.02) {
			vec2 px = TEXTURE_PIXEL_SIZE;
			float nb = 0.0;
			nb = max(nb, buried_score(texture(TEXTURE, UV + vec2(px.x, 0.0))));
			nb = max(nb, buried_score(texture(TEXTURE, UV - vec2(px.x, 0.0))));
			nb = max(nb, buried_score(texture(TEXTURE, UV + vec2(0.0, px.y))));
			nb = max(nb, buried_score(texture(TEXTURE, UV - vec2(0.0, px.y))));
			nb = max(nb, buried_score(texture(TEXTURE, UV + vec2(px.x, px.y))));
			nb = max(nb, buried_score(texture(TEXTURE, UV + vec2(-px.x, px.y))));
			nb = max(nb, buried_score(texture(TEXTURE, UV + vec2(px.x, -px.y))));
			nb = max(nb, buried_score(texture(TEXTURE, UV + vec2(-px.x, -px.y))));
			nb = max(nb, buried_score(texture(TEXTURE, UV + vec2(px.x * 2.0, 0.0))));
			nb = max(nb, buried_score(texture(TEXTURE, UV - vec2(px.x * 2.0, 0.0))));
			nb = max(nb, buried_score(texture(TEXTURE, UV + vec2(0.0, px.y * 2.0))));
			nb = max(nb, buried_score(texture(TEXTURE, UV - vec2(0.0, px.y * 2.0))));
			nb = max(nb, buried_score(texture(TEXTURE, UV + vec2(px.x * 1.8, px.y * 1.8))));
			nb = max(nb, buried_score(texture(TEXTURE, UV + vec2(-px.x * 1.8, px.y * 1.8))));
			nb = max(nb, buried_score(texture(TEXTURE, UV + vec2(px.x * 1.8, -px.y * 1.8))));
			nb = max(nb, buried_score(texture(TEXTURE, UV + vec2(-px.x * 1.8, -px.y * 1.8))));
			float rim_keep = smoothstep(0.24, 0.50, mx);
			keep *= mix(1.0, rim_keep, clamp(nb * 1.4, 0.0, 1.0));
			if (strip_dark_silhouette && mx < 0.44) {
				float min_a = COLOR.a;
				min_a = min(min_a, texture(TEXTURE, UV + vec2(px.x * 1.5, 0.0)).a);
				min_a = min(min_a, texture(TEXTURE, UV - vec2(px.x * 1.5, 0.0)).a);
				min_a = min(min_a, texture(TEXTURE, UV + vec2(0.0, px.y * 1.5)).a);
				min_a = min(min_a, texture(TEXTURE, UV - vec2(0.0, px.y * 1.5)).a);
				min_a = min(min_a, texture(TEXTURE, UV + vec2(0.0, px.y * 3.0)).a);
				min_a = min(min_a, texture(TEXTURE, UV - vec2(0.0, px.y * 3.0)).a);
				float sil_weight = 1.0 - smoothstep(0.05, 0.45, min_a);
				float sil_keep = smoothstep(0.24, 0.44, mx);
				keep *= mix(1.0, sil_keep, sil_weight);
			}
		}
	}
	COLOR.a *= keep;
}
