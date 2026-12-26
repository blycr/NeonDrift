shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;
uniform float clock;
instance uniform vec4 anim;
varying vec3 body;
void vertex(){
	body=VERTEX;
}
void fragment(){
	float h=pow(1.-abs(dot(normalize(NORMAL),normalize(VIEW))),1.78);
	float band=sin(body.y*89.+clock*23.+body.z*.53)*.5+.5;
	float scan=pow(.5+.5*sin(body.z*3.5+clock*4.),9.);
	vec3 colour=anim.rgb;
	float emission=h*1.6+band*.38+scan*.77+.19;
	ALBEDO=colour*emission+vec3(.36,.64,.75)*h*h;
	ALPHA=anim.w*clamp(emission,.16,1.);
}
