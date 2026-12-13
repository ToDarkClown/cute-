shader_type canvas_item;
uniform vec2 focus = vec2(0.5);
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	// Sample a square cut from the landscape print. The narrow cream liner
	// leaves the existing rarity crest and foil visible around the scene.
	vec2 p = UV - vec2(0.5);
	vec4 ink = texture(TEXTURE,focus + p * vec2(0.60,0.90));
	float r = length(p);
	ink.rgb = mix(ink.rgb,vec3(1.0,0.96,0.82),smoothstep(0.475,0.482,r));
	ink.rgb = mix(ink.rgb,vec3(0.65,0.45,0.25),smoothstep(0.488,0.494,r));
	ink.a *= 1.0 - smoothstep(0.494,0.50,r);
	COLOR = ink * tint;
}
