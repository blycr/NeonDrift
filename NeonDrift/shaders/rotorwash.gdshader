shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
varying vec2 p;
void vertex(){
	p=VERTEX.xz;
	float r=length(vec2(p.x,abs(p.y)-23.));
	VERTEX.y-=5.9*smoothstep(0.,21.,r)+sin(r*.4-TIME*5.)*.58;
}
void fragment(){
	vec2 q=vec2(p.x,abs(p.y)-23.);
	float r=length(q);
	float a=atan(q.y,q.x);
	float line=pow(.5+.5*sin(1.69*r-14.*TIME+sin(6.*a+TIME*4.)),5.);
	float droplets=pow(.5+.5*sin(97.*a+2.*r-23.*TIME),13.);
	ALBEDO=vec3(.11,.71,1.21);
	ALPHA=(.18*line+.34*droplets+.06)*(1.-smoothstep(5.,27.,r))*smoothstep(0.,5.,34.-abs(p.y));
}
