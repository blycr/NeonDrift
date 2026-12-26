shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform float clock;
uniform float impulse;
instance uniform vec4 anim;
varying float power;
void vertex(){
	float t=UV.y;
	float seed=fract(sin(floor(t*50.+.5)+floor(clock*17.)*61.)*5324.37);
	VERTEX.x+=sin(3.14159*t)*(1.43*seed-.715+1.32*sin(21.*t+floor(clock*13.)));
	VERTEX.z+=sin(3.14159*t)*(.6*cos(31.*t+clock*8.65)+.65*seed);
	power=.75+.24*sin(seed*4.74+clock*21.)+.65*impulse;
}
void fragment(){
	float e=1.-abs(2.*UV.x-1.);
	float hot=pow(max(0.,e),12.);
	ALBEDO=(anim.rgb*(.54+hot*3.8)+hot*vec3(1.26))*power;
	ALPHA=anim.w*e*e;
}
