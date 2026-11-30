shader_type canvas_item;
render_mode unshaded;

uniform vec2 canvas_size;
uniform float phase;
uniform float strength;

void fragment() {
	vec2 point = (UV - vec2(0.5)) * canvas_size;
	vec2 edge = abs(point) - (canvas_size * 0.5 - vec2(24.0));
	float distance = length(max(edge, vec2(0.0))) + min(max(edge.x, edge.y), 0.0) - 20.0;
	float band = (1.0 - smoothstep(0.8, 2.7, abs(distance))) * 0.82;
	float glow = (1.0 - smoothstep(1.0, 6.0, abs(distance))) * 0.30;
	float hue = fract(atan(point.y, point.x) / TAU - phase);
	vec3 rainbow = clamp(abs(fract(hue + vec3(0.0, 0.666667, 0.333333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
	COLOR = vec4(mix(vec3(1.0), rainbow, 0.55), min(1.0, band + glow) * strength * (1.0 - smoothstep(1.0, 2.0, distance)));
}
