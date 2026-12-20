shader_type canvas_item;
render_mode unshaded;
uniform float clock_s = 0.0;
// Same paper-water material: a muted cool tint reads against snow and night backdrops.
uniform float cool_ground = 0.0;
varying vec4 vessel;
void vertex(){ vessel = COLOR; }
float hash(vec2 p){
	vec3 q=fract(vec3(p.xyx)*0.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float noise(vec2 p){
	vec2 k=floor(p); vec2 f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash(k),hash(k+vec2(1.,0.)),f.x),mix(hash(k+vec2(0.,1.)),hash(k+vec2(1.,1.)),f.x),f.y);
}
float leaf(vec2 p,vec2 radii) {
	float l=length(p/radii);
	return (1.0-smoothstep(.86,1.10,l))*smoothstep(.04,.55,l+abs(p.y)*.2);
}
void fragment(){
	float s=UV.x;
	float q=UV.y*2.0-1.0;
	float basin=vessel.r;
	float active=vessel.g;
	float t=clock_s*active;
	float h=mix(7.4,21.4,basin);
	float y=q*h;
	float fiber=noise(vec2(s*.19,y*.22));
	float paper=noise(vec2(s*.92,y*.95));
	float edge=abs(q)+.05*(noise(vec2(s*.13,2.04+q*13.))-.48);
	float water=1.-smoothstep(.63,1.015,edge);
	float near_bank=smoothstep(.58,.99,edge);
	float softfloor=noise(vec2(s*.048,y*.094));
	vec3 run_color=vec3(.565,.708,.669);
	vec3 pool_color=vec3(.507,.671,.651);
	vec3 inside=mix(run_color,pool_color,basin*.83);
	inside=mix(inside,vec3(.696,.754,.635),.24*near_bank+.10*softfloor);
	inside+=vec3(.090,.074,.058)*(fiber-.47)+vec3(.047,.050,.045)*(paper-.44);
	float s_advance=s-(4.1-1.45*basin)*t;
	float bends=y+sin(s*.044+.37)*(.64+1.1*basin)+.46*(fiber-.50);
	float mark=.5+.5*sin(bends*(1.14-.44*basin)+noise(vec2(s*.057,y*.10))*3.40+.3*t);
	float swell=noise(vec2(s_advance*.043,bends*.20));
	float ripple=smoothstep(.78,.98,mark)*smoothstep(.51,.88,swell)*water;
	float tiny=smoothstep(.69,.89,noise(vec2(s_advance*.17,bends*.25)))*water;
	inside=mix(inside,vec3(.888,.919,.817),ripple*.62+tiny*.17);
	float margin=smoothstep(.74,.94,edge)*(1.0-smoothstep(.94,1.0,edge));
	inside=mix(inside,vec3(.616,.619,.469),margin*.42*(.48+.52*fiber));
	float wholeAlpha=water*mix(.68,.77,basin)+margin*.071;
	// Small floating duckweed clusters. Stable placement; minor drift; no separate textures.
	float leaf_slot=floor((s+31.)/128.0);
	float density=hash(vec2(leaf_slot,17.7));
	float leaf_x=mod(s+31.,128.)-(24.+58.*hash(vec2(leaf_slot,7.7)))-1.55*sin(t*.53+leaf_slot);
	float leaf_y=y-(density>.55?1.:-1.)*h*.46+.53*sin(.58*t+leaf_slot*6.1);
	vec2 p=vec2(leaf_x,leaf_y);
	float l1=leaf(p,vec2(2.8,1.74));
	float l2=leaf(p-vec2(3.6,-1.35),vec2(1.78,1.36));
	float l3=leaf(p-vec2(-2.42,1.34),vec2(1.38,1.14))*(density>.67?.84:0.0);
	float l=max(max(l1,l2),l3)*water*(density>.20?1.0:0.0);
	vec3 leaf_color=mix(vec3(.420,.505,.298),vec3(.675,.726,.390),max(l1*.83,l2*.71));
	inside=mix(inside,leaf_color,l*.91);
	wholeAlpha=max(wholeAlpha,.9*l);
	inside+=cool_ground*vec3(-.063,.006,.093);
	COLOR=vec4(inside,wholeAlpha*vessel.a);
}
