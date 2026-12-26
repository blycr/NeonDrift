shader_type spatial;
render_mode cull_disabled,unshaded,blend_add,depth_draw_never;
uniform vec2 signal;
varying vec2 p;
void vertex(){p=VERTEX.xy;}
void fragment(){
	float u=p.x;
	float t=signal.x;
	float phase=u*3.1+t*16.;
	float arc=abs(p.y-1.-.23*sin(phase)*sin(.7*u-13.*t)-.09*sin(9.*phase));
	float band=abs(fract(2.4*p.y+t*5.+.061*sin(phase))-.5);
	float needle=exp(-arc*15.);
	ALBEDO=mix(vec3(1.8,.004,.06),vec3(3.4,.53,.33),needle);
	ALPHA=(.43+1.07*needle+.24*exp(-band*14.))*signal.y*smoothstep(.0,.3,p.y)*(1.-smoothstep(1.8,3.15,p.y));
}
