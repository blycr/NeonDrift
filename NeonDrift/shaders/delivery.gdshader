shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
instance uniform float open_bay;
instance uniform float seconds;
void fragment(){
	float fall=fract(UV.y-seconds*1.37);
	float column=pow(.5+.5*cos(UV.x*75.3982),13.);
	float mist=(.044+.067*column+.17*exp(-abs(fall-.63)*29.))*(.58+.42*UV.y);
	ALBEDO=mix(vec3(1.85,.58,.06),vec3(2.,1.56,.51),pow(UV.y,5.));
	ALPHA=open_bay*mist*smoothstep(0.,.08,UV.y);
}
