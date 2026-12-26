shader_type spatial;
render_mode unshaded,cull_disabled,blend_add,depth_draw_never;
uniform float lit=1.;
void fragment(){
	ALBEDO=vec3(1.45,.15,2.51)+vec3(.2,.65,.55)*pow(sin(UV.x*3.1415),3.);
	ALPHA=.83*lit;
}
