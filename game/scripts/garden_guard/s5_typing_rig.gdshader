shader_type canvas_item;
render_mode unshaded;

uniform bool orange;
uniform vec2 left_hand = vec2(137.0, 218.0);
uniform vec2 right_hand = vec2(192.0, 218.0);
uniform vec2 gaze;
uniform float blink;
uniform float tail_motion;

const vec2 ATLAS = vec2(1774.0, 887.0);
const vec2 VIEW = vec2(288.0, 288.0);
const float SCALE = 0.232;
const vec2 ORIGIN = vec2(164.0, 27.0);
const float ARM_START = 658.0;
const float PALM = 831.0;

vec4 atlas_color(sampler2D sheet, vec2 point) {
	float min_x = orange ? 887.0 : 0.0;
	if (point.x < min_x || point.x >= min_x + 887.0 || point.y < 0.0 || point.y >= ATLAS.y) {
		return vec4(0.0);
	}
	return texture(sheet, point / ATLAS);
}

float remap(float value, float from_a, float from_b, float to_a, float to_b) {
	return mix(to_a, to_b, (value - from_a) / max(from_b - from_a, 1.0));
}

vec2 arm_warp(vec2 point, vec2 wrist, float original_x, float center, float side) {
	// Inverse deformation with the shoulder and torso fixed. Keep the sleeve,
	// cuff, and palm continuous as their contact point moves between keys.
	float target_x = center + (wrist.x - ORIGIN.x) / SCALE;
	float target_y = (wrist.y - ORIGIN.y) / SCALE;
	float edge = center + side * 1090.0;
	float progress = smoothstep(ARM_START, min(PALM, target_y), point.y);
	float moved_x = mix(original_x, target_x, progress);
	// Preserve wrist width when reaching. Only the transitions from the wrist
	// to the shoulder and to the transparent border are allowed to stretch.
	float core = min(57.0, min(abs(moved_x - center), abs(original_x - center)) * .72);
	float inner_edge = min(center, edge);
	float outer_edge = max(center, edge);
	float x = original_x + point.x - moved_x;
	if (point.x < moved_x - core) {
		x = remap(point.x, inner_edge, moved_x - core, inner_edge, original_x - core);
	} else if (point.x > moved_x + core) {
		x = remap(point.x, moved_x + core, outer_edge, original_x + core, outer_edge);
	}
	float arm_weight = 1.0 - smoothstep(42.0, 95.0, abs(x - original_x));
	float y = point.y - target_y + PALM;
	if (point.y < target_y - 45.0) {
		y = remap(point.y, ARM_START, target_y - 45.0, ARM_START, PALM - 45.0);
	}
	return vec2(x, mix(point.y, y, arm_weight * progress));
}

vec4 eyes(sampler2D sheet, vec2 point, vec2 center, vec4 base) {
	vec2 offset = point - center;
	vec2 movement = gaze * vec2(8.0, 5.5);
	// The original lashes and eye opening stay fixed. Translate colored iris
	// pixels and feather them over the original sclera.
	float moving_iris = 1.0 - smoothstep(.84, 1.0, length((offset - movement) / vec2(26.0, 34.0)));
	float original_iris = 1.0 - smoothstep(.88, 1.06, length(offset / vec2(27.0, 35.0)));
	float lid_guard = smoothstep(-37.0, -29.0, offset.y) * (1.0 - smoothstep(38.0, 46.0, abs(offset.x)));
	vec4 iris = atlas_color(sheet, point - movement);
	vec3 white = vec3(.997, .947, .889);
	vec3 eye = mix(mix(base.rgb, white, original_iris), iris.rgb, moving_iris);
	float gaze_amount = smoothstep(0.0, .20, length(gaze));
	vec4 open_eye = vec4(mix(base.rgb, eye, lid_guard * gaze_amount), base.a);
	float eyelid = 1.0 - smoothstep(.79, 1.0, length(offset / vec2(47.0, 43.0)));
	vec3 skin = atlas_color(sheet, center + vec2(offset.x * .6, 54.0 + offset.y * .10)).rgb;
	float curve = abs(offset.y + 5.0 + 8.0 * pow(abs(offset.x) / 42.0, 2.0));
	float line = (1.0 - smoothstep(3.0, 5.0, curve)) * (1.0 - smoothstep(33.0, 42.0, abs(offset.x)));
	return mix(open_eye, vec4(mix(skin, vec3(.27, .15, .13), line), base.a), eyelid * blink);
}

void fragment() {
	float center = orange ? 1309.0 : 445.0;
	vec2 point = (UV * VIEW - ORIGIN) / SCALE + vec2(center, 0.0);
	vec2 sample_at = point;
	if (point.y > ARM_START) {
		if (point.x < center) {
			sample_at = arm_warp(point, left_hand, orange ? 1203.0 : 344.0, center, -1.0);
		} else {
			sample_at = arm_warp(point, right_hand, orange ? 1416.0 : 542.0, center, 1.0);
		}
		if (!orange) {
			float tail = 1.0 - smoothstep(0.0, 1.0, length((sample_at - vec2(797.0, 698.0)) / vec2(94.0, 126.0)));
			sample_at.y += 13.0 * tail_motion * tail;
		}
	}
	vec4 art = atlas_color(TEXTURE, sample_at);
	if (point.y > 415.0 && point.y < 523.0) {
		float eye_x = orange ? (point.x < center ? 1228.0 : 1370.0) : (point.x < center ? 374.0 : 517.0);
		if (abs(point.x - eye_x) < 54.0) {
			art = eyes(TEXTURE, point, vec2(eye_x, orange ? 470.0 : 465.0), art);
		}
	}
	COLOR = art;
}
