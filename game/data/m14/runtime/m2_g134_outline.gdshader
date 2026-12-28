shader_type canvas_item;
// Original G134 lab shader. Only the rim of a partly covered rear partner
// (and only within an actual foreground contact) is drawn above the group.
uniform vec4 contact0;
uniform vec4 contact1;
uniform vec4 contact2;
uniform vec4 atlas_clip;
uniform vec4 ink:source_color = vec4(0.34, 0.24, 0.16, 0.80);
uniform float width_px = 1.55;
varying vec2 local_xy;
void vertex(){ local_xy=VERTEX; }
float zone(vec4 b){
	if(b.z<=0.0 || b.w<=0.0){return 0.0;}
	vec2 d=min(local_xy-b.xy, b.xy+b.zw-local_xy);
	return smoothstep(-1.0,2.0,min(d.x,d.y));
}
void fragment(){
	float f=max(zone(contact0),max(zone(contact1),zone(contact2)));
	float a=texture(TEXTURE,UV).a;
	vec2 dx=vec2(TEXTURE_PIXEL_SIZE.x*width_px,0.0);
	vec2 dy=vec2(0.0,TEXTURE_PIXEL_SIZE.y*width_px);
	float east=texture(TEXTURE,clamp(UV+dx,atlas_clip.xy,atlas_clip.zw)).a;
	float west=texture(TEXTURE,clamp(UV-dx,atlas_clip.xy,atlas_clip.zw)).a;
	float south=texture(TEXTURE,clamp(UV+dy,atlas_clip.xy,atlas_clip.zw)).a;
	float north=texture(TEXTURE,clamp(UV-dy,atlas_clip.xy,atlas_clip.zw)).a;
	float low=min(min(east,west),min(south,north));
	float high=max(max(east,west),max(south,north));
	float edge=smoothstep(0.08,0.68,high-low)*smoothstep(0.04,0.58,max(a,high*.65));
	COLOR=vec4(ink.rgb,ink.a*f*edge);
}
