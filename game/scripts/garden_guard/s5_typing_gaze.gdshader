shader_type canvas_item;

// Keep the approved eyelid outline. The iris and catchlight are independent
// of the head transform; the pupil stays inside each eye as in KuroCat.
uniform vec2 gaze = vec2(0.0);
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

vec3 shade_eye(vec3 under, vec2 pixel, vec2 center, vec2 radii) {
	vec2 eye = (pixel - center) / radii;
	float inside = 1.0 - smoothstep(0.94, 1.01, length(eye));
	vec2 pupil_pos = gaze * vec2(0.36, 0.30);
	vec2 pupil_uv = eye - pupil_pos;
	float pupil = 1.0 - smoothstep(0.57, 0.69, length(pupil_uv * vec2(1.0, 0.94)));
	vec3 iris = mix(vec3(0.51, 0.23, 0.105), vec3(0.83, 0.48, 0.22), clamp(eye.y * 0.38 + 0.62, 0.0, 1.0));
	vec3 color = mix(iris, vec3(0.20, 0.09, 0.045), pupil);
	float glint = 1.0 - smoothstep(0.19, 0.26, length(eye - pupil_pos - vec2(-0.22, -0.25)));
	float small = 1.0 - smoothstep(0.07, 0.13, length(eye - pupil_pos - vec2(0.23, 0.22)));
	color = mix(color, vec3(1.0, 0.96, 0.87), max(glint, small * 0.55));
	return mix(under, color, inside);
}

void fragment() {
	vec4 face = texture(TEXTURE, UV);
	vec2 pixel = UV / TEXTURE_PIXEL_SIZE;
	face.rgb = shade_eye(face.rgb, pixel, vec2(167.4, 209.2), vec2(20.4, 21.3));
	face.rgb = shade_eye(face.rgb, pixel, vec2(265.0, 162.1), vec2(16.7, 19.5));
	COLOR = face * tint;
}
