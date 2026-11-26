shader_type canvas_item;
render_mode unshaded;

uniform sampler2D sheet : source_color, filter_linear, repeat_disable;
uniform bool orange;
uniform vec2 gaze;
uniform float blink;

const vec2 ATLAS = vec2(1774.0, 887.0);

vec4 eyes(vec2 point, vec2 center, vec4 base) {
	vec2 offset = point - center;
	vec2 movement = gaze * vec2(8.0, 5.5);
	// The original lashes and eye opening stay fixed. Translate colored iris
	// pixels and feather them over the original sclera.
	float moving_iris = 1.0 - smoothstep(.84, 1.0, length((offset - movement) / vec2(26.0, 34.0)));
	float original_iris = 1.0 - smoothstep(.88, 1.06, length(offset / vec2(27.0, 35.0)));
	float lid_guard = smoothstep(-37.0, -29.0, offset.y) * (1.0 - smoothstep(38.0, 46.0, abs(offset.x)));
	vec4 iris = texture(sheet, (point - movement) / ATLAS);
	vec3 white = vec3(.997, .947, .889);
	vec3 eye = mix(mix(base.rgb, white, original_iris), iris.rgb, moving_iris);
	float gaze_amount = smoothstep(0.0, .20, length(gaze));
	vec4 open_eye = vec4(mix(base.rgb, eye, lid_guard * gaze_amount), base.a);
	float eyelid = 1.0 - smoothstep(.79, 1.0, length(offset / vec2(47.0, 43.0)));
	vec3 skin = texture(sheet, (center + vec2(offset.x * .6, 54.0 + offset.y * .10)) / ATLAS).rgb;
	float curve = abs(offset.y + 5.0 + 8.0 * pow(abs(offset.x) / 42.0, 2.0));
	float line = (1.0 - smoothstep(3.0, 5.0, curve)) * (1.0 - smoothstep(33.0, 42.0, abs(offset.x)));
	return mix(open_eye, vec4(mix(skin, vec3(.27, .15, .13), line), base.a), eyelid * blink);
}

void fragment() {
	vec2 point = UV * ATLAS;
	float center = orange ? 1309.0 : 445.0;
	vec4 art = texture(TEXTURE, UV);
	if (point.y > 415.0 && point.y < 523.0) {
		float eye_x = orange ? (point.x < center ? 1228.0 : 1370.0) : (point.x < center ? 374.0 : 517.0);
		if (abs(point.x - eye_x) < 54.0) {
			art = eyes(point, vec2(eye_x, orange ? 470.0 : 465.0), art);
		}
	}
	COLOR = art;
}
