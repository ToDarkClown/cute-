shader_type canvas_item;

// The eight original battle actors use centered 128px AtlasTexture cells.
// Sample the silhouette inside this cell only, even on a flipped walk frame.
uniform vec2 body = vec2(0.0, 25.0);
uniform vec2 extent = vec2(40.0, 36.0);
uniform vec3 shade = vec3(0.73, 0.44, 0.38);
uniform float sheen = 0.0;
varying vec2 local;
varying vec4 tint;

void vertex() {
	local = VERTEX;
	tint = COLOR;
}

vec2 tap_uv(vec2 uv, vec2 pixel, vec2 offset) {
	vec2 delta = clamp(local + offset, vec2(-63.5), vec2(63.5)) - local;
	// Ink inside a face is not a silhouette. Only transparency bends the light.
	return uv + pixel * delta;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec2 pixel = TEXTURE_PIXEL_SIZE * vec2(sign(dFdx(UV.x)), 1.0);
	vec2 p = (local - body) / extent;
	// Warm skylight, reflected peach under the belly and a narrow turned edge.
	float light = 1.0 - (texture(TEXTURE,tap_uv(UV,pixel,vec2(-2,-3))).a * 0.48
		+ texture(TEXTURE,tap_uv(UV,pixel,vec2(-4,-6))).a * 0.32
		+ texture(TEXTURE,tap_uv(UV,pixel,vec2(-7,-10))).a * 0.20);
	float rim = 1.0 - (texture(TEXTURE,tap_uv(UV,pixel,vec2(2,3))).a * 0.35
		+ texture(TEXTURE,tap_uv(UV,pixel,vec2(4,7))).a * 0.32
		+ texture(TEXTURE,tap_uv(UV,pixel,vec2(8,11))).a * 0.20
		+ texture(TEXTURE,tap_uv(UV,pixel,vec2(12,16))).a * 0.13);
	float turn = smoothstep(-0.16, 1.10, dot(p,vec2(0.41,0.60)) + dot(p,p)*0.38);
	float fill = smoothstep(0.23,0.61,base.g) * smoothstep(0.38,0.8,base.r);
	float occlusion = clamp(0.81 * turn + 0.52 * rim,0.0,1.0);
	vec3 paint = base.rgb * mix(vec3(1),shade,occlusion * 0.69);
	vec2 sun = p + vec2(0.35,0.42);
	paint = mix(paint, vec3(1.0,0.99,0.85), light * 0.44 + 0.24 * exp(-dot(sun,sun)*2.0));
	paint += vec3(0.068,0.029,0.006) * smoothstep(0.64,1.0,rim);
	// Glaze on the slime, amber shell and red mushroom cap.
	vec2 spot = (p + vec2(0.43,0.56)) * vec2(5.1,9.3);
	spot.y += 0.57 * spot.x;
	float gloss = 1.0 - smoothstep(0.56,1.18,length(spot));
	gloss += 0.8 * (1.0 - smoothstep(0.026,0.077,length(p + vec2(0.16,0.68))));
	paint = mix(paint,vec3(1.0,1.0,0.95),sheen * gloss);
	// Fixed pigment variation in cell space; no animated screen-space noise.
	vec2 cell = floor(local * 0.62);
	vec3 hash = fract(cell.xyx * vec3(0.1031,0.1030,0.0973));
	hash += dot(hash,hash.yzx + 33.33);
	float fleck = fract((hash.x + hash.y) * hash.z);
	paint += (fleck - 0.5) * (0.04 - 0.028 * sheen);
	// The narrow reflected light stays on the painted side of the outline.
	paint += vec3(0.055,0.046,0.021) * light;
	// Preserve dark facial lines and the original antialiased alpha contour.
	COLOR = vec4(mix(base.rgb,paint,fill),base.a) * tint;
}
