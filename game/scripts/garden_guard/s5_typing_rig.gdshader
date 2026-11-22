shader_type canvas_item;
render_mode unshaded;

uniform vec2 blue_hands;
uniform vec2 orange_hands;
uniform vec2 blue_gaze;
uniform vec2 orange_gaze;
uniform vec2 blink;
uniform float tail_motion;

const vec2 CANVAS = vec2(1774.0, 887.0);

float influence(vec2 point, vec2 center, vec2 reach) {
	return 1.0 - smoothstep(0.12, 1.0, length((point - center) / reach));
}

vec2 hand_warp(vec2 point, float center, float depth) {
	// Keep the shoulder anchored while cuff, palm and original outline travel together.
	float weight = influence(point, vec2(center, 818.0), vec2(114.0, 175.0));
	return vec2((center - point.x) * 0.035, 34.0) * depth * weight;
}

vec4 eye_color(sampler2D source, vec2 point, vec2 center, vec2 gaze, float closed, vec4 base) {
	vec2 offset = point - center;
	float iris_weight = influence(point, center, vec2(48.0, 49.0));
	vec4 open_eye = texture(source, (point - gaze * vec2(23.0, 17.0) * iris_weight) / CANVAS);
	float lid_weight = 1.0 - smoothstep(0.82, 1.09, length(offset / vec2(54.0, 49.0)));
	vec4 skin = texture(source, (center + vec2(offset.x * 0.57, 58.0 + offset.y * 0.13)) / CANVAS);
	float curve = abs(offset.y + 6.0 + 10.0 * pow(abs(offset.x) / 44.0, 2.0));
	float line = (1.0 - smoothstep(3.2, 5.4, curve)) * (1.0 - smoothstep(36.0, 46.0, abs(offset.x)));
	skin.rgb = mix(skin.rgb, vec3(0.27, 0.15, 0.13), line);
	return mix(mix(base, open_eye, step(0.001, iris_weight)), skin, closed * lid_weight);
}

void fragment() {
	vec2 point = UV * CANVAS;
	vec2 warped = point;
	if (point.y > 630.0) {
		if (point.x < 887.0) {
			warped -= hand_warp(point, 344.0, blue_hands.x);
			warped -= hand_warp(point, 542.0, blue_hands.y);
			warped.y += 16.0 * tail_motion * influence(point, vec2(804.0, 702.0), vec2(102.0, 138.0));
		} else {
			warped -= hand_warp(point, 1203.0, orange_hands.x);
			warped -= hand_warp(point, 1416.0, orange_hands.y);
		}
	}
	vec4 art = texture(TEXTURE, warped / CANVAS);
	if (point.y > 403.0 && point.y < 525.0) {
		if (point.x > 309.0 && point.x < 577.0) {
			vec2 center = point.x < 446.0 ? vec2(374.0, 465.0) : vec2(517.0, 465.0);
			art = eye_color(TEXTURE, point, center, blue_gaze, blink.x, art);
		} else if (point.x > 1167.0 && point.x < 1431.0) {
			vec2 center = point.x < 1299.0 ? vec2(1228.0, 470.0) : vec2(1370.0, 470.0);
			art = eye_color(TEXTURE, point, center, orange_gaze, blink.y, art);
		}
	}
	COLOR = art;
}
