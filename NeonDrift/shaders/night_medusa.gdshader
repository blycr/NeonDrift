shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform float clock;
uniform float charged;
instance uniform vec4 anim;
varying float throb;
varying float kind;
varying vec3 original;
void vertex(){
	original=VERTEX;
	kind=round(COLOR.a*3.);
	float age=clock*1.58+anim.a;
	float pulse=sin(age);
	throb=.5+.5*pulse;
	if(kind<2.5){
		float tentacle=smoothstep(0.,15.,-VERTEX.y);
		float phase=age+VERTEX.y*.35+VERTEX.x*.22;
		VERTEX.xz*=1.+.13*pulse;
		VERTEX.y*=1.-.079*pulse;
		VERTEX.xz+=tentacle*vec2(1.79*cos(phase),2.31*sin(phase-.87));
		VERTEX.y+=.46*cos(age*2.+VERTEX.z*.61)*smoothstep(3.,8.,length(VERTEX.xz));
	}else{
		VERTEX.y+=.39*sin(clock*3.+VERTEX.z*.71);
		VERTEX.x+=.41*sin(VERTEX.y*3.+clock*4.2);
	}
}
void fragment(){
	float d=length(VERTEX);
	float edge=pow(max(0.,1.-abs(dot(normalize(NORMAL),normalize(VIEW)))),2.);
	float veins=pow(.5+.5*sin(atan(original.z,original.x)*20.+length(original.xz)*.32),9.);
	float ring=pow(.5+.5*cos(original.y*1.34-clock*4.7+anim.a),9.);
	vec3 tint=anim.rgb;
	float bright=.16+.67*throb+.86*charged;
	vec3 color=tint*(.32+1.32*edge+.47*veins)+vec3(.2,.85,1.)*pow(edge,4.);
	float alpha=.26+.33*edge+.21*veins;
	if(kind<.5){
		// Phosphor rings follow the contractions of the bell.
		float latitude=original.y*.89;
		float arc=1.-smoothstep(.014,.024+fwidth(latitude),abs(fract(latitude+.5)-.5));
		color+=mix(vec3(.46,.33,1.18),vec3(1.14,.21,.54),throb)*arc*(.4+.46*edge);
		alpha+=.18*arc;
	}else{
		color=tint*(.51+bright*.85+ring*.4)+vec3(.82,1.07,.94)*ring*.95;
		alpha=kind>1.5?.87:.67;
		if(kind>2.5) color*=.43+1.04*edge;
	}
	ALBEDO=color*(.85+.27*bright);
	ALPHA=alpha*(1.-smoothstep(127.,487.,d));
}
