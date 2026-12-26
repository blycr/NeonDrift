shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform float clock;
void fragment(){
	vec2 p=UV*vec2(46.,14.);
	p.y+=clock*4.;
	float lane=abs(fract(p.x)-.5);
	float stripe=pow(.5+.5*cos(p.y*6.28),9.);
	ALBEDO=vec3(.004,1.6,.81);
	ALPHA=(.025+stripe*.09+.2*smoothstep(.43,.49,lane))*(1.-UV.y*.5);
}
