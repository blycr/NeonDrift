shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;
uniform float clock;
varying float height;
void vertex(){height=VERTEX.y;}
void fragment(){
	float core=pow(abs(dot(normalize(NORMAL),VIEW)),4.);
	float scan=pow(.5+.5*cos(height*35.-clock*43.),5.);
	float band=smoothstep(.88,.99,fract(height*.76-clock*1.75));
	ALBEDO=vec3(3.5,.019,.038)+vec3(.8,.35,.028)*scan+vec3(2.,1.04,.5)*(core+band);
	ALPHA=.48+.24*core+.19*scan;
}
