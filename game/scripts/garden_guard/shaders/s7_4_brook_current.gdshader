shader_type canvas_item;
render_mode unshaded;

// TEXTURE is the fixed, asset-derived water coverage mask, not a screen read.
uniform float travel_px = 0.0;
uniform float effect_strength = 1.0;
uniform float motion_cues = 1.0;
uniform vec4 board_bounds = vec4(64.0, 0.0, 246.0, 540.0);

float brook_x(float y) {
	float bend = (y - 315.0) / 63.0;
	float shoulder = (y - 200.0) / 25.0;
	float exit_bend = (y - 368.0) / 24.0;
	return 149.0 + 33.0*sin((y - 120.0)/117.0) + 0.03*y
		+ 22.0*exp(-bend*bend) - 36.0*exp(-shoulder*shoulder) - 8.0*exp(-exit_bend*exit_bend);
}

float soft_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.11369, 0.13787));
	q += dot(q, q.yzx + 19.19);
	return fract((q.x + q.y) * q.z);
}

float value_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0 - 2.0*f);
	return mix(
		mix(soft_hash(cell), soft_hash(cell + vec2(1.0, 0.0)), f.x),
		mix(soft_hash(cell + vec2(0.0, 1.0)), soft_hash(cell + vec2(1.0)), f.x),
		f.y
	);
}

// A softened irregular arc on the downstream face of an oval wavelet.
// Broad taper avoids white outlines with uniform strength.
float broken_arc(vec2 p, float seed) {
	float bend = 0.09*sin(p.x*3.1 + seed*5.9) + 0.034*cos(p.y*7.0 + p.x*2.2);
	float curve = length(vec2(p.x, p.y + bend));
	float delta = (curve - 1.0)*5.4;
	float crest = exp(-delta*delta);
	float tail = smoothstep(-0.14, 0.49, p.y);
	float stitch = smoothstep(0.01, 0.34, p.x + 0.82 + seed*0.24);
	float thin_tip = 1.0 - smoothstep(0.64, 1.13, abs(p.x + 0.16*seed));
	return crest * tail * stitch * thin_tip * (0.81 + 0.19*cos(p.x*5.0 - seed*4.0));
}

float advected_ripple(float across, float y, float reach, float band) {
	// Stream packets renew only after they run offscreen; randomized seed is
	// stable with each packet and does not flicker as the packet advects.
	float spacing = mix(91.0, 119.0, band);
	float longitudinal = y - reach + mix(19.0, 71.0, band);
	float packet = floor(longitudinal / spacing + 0.5);
	float seed = soft_hash(vec2(packet + 4.0, band + 29.0));
	float drift = soft_hash(vec2(packet - 8.0, band + 11.0));
	float channel = mix(-13.0, 13.0, band) + (seed - 0.5)*10.0;
	float local_y = longitudinal - packet*spacing - (drift - 0.5)*18.0;
	vec2 local = vec2(across - channel, local_y);
	float curl = mix(-0.30, 0.40, drift);
	local = mat2(vec2(cos(curl), sin(curl)), vec2(-sin(curl), cos(curl))) * local;
	vec2 size = vec2(mix(8.5, 15.0, seed), mix(4.1, 7.3, drift));
	float arc = broken_arc(local / size, seed);
	float echo = broken_arc((local + vec2(2.7, 4.2))/(size * vec2(0.78, 0.89)), drift) * 0.30;
	return (arc + echo) * mix(0.68, 0.98, drift);
}

void fragment() {
	float mask = texture(TEXTURE, UV).a;
	if (mask < 0.001) { discard; }
	vec2 board = board_bounds.xy + UV * board_bounds.zw;
	float across = board.x - brook_x(board.y);
	float down = board.y - travel_px*0.68;
	float broad = value_noise(vec2(across / 27.0 + 7.0, down / 39.0 + 13.0));
	float drift = value_noise(vec2((across + (broad - 0.5)*7.0) / 14.0 - 2.0, (board.y - travel_px*0.51) / 25.0 + 3.0));
	float shade = broad*0.68 + drift*0.32;
	float gleam = smoothstep(0.43, 0.82, shade);
	float bed = 1.0 - smoothstep(0.15, 0.55, shade);
	vec3 tone = mix(vec3(0.19, 0.40, 0.46), vec3(0.72, 0.87, 0.84), smoothstep(0.35, 0.64, shade));
	float volume_alpha = bed*0.21 + gleam*0.25;
	float froth = 0.0;
	if (motion_cues > 0.01) {
		float left = advected_ripple(across, board.y, travel_px, 0.0);
		float right = advected_ripple(across, board.y, travel_px*0.83, 1.0);
		froth = min(0.54, left*0.68 + right*0.59) * motion_cues;
	}
	vec3 pigment = mix(tone, vec3(0.85, 0.96, 0.91), froth/(volume_alpha + froth + 0.001));
	float opacity = min(0.63, volume_alpha + froth) * mask * effect_strength;
	COLOR = vec4(pigment, opacity);
}
