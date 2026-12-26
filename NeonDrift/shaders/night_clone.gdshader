shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform float clock;
instance uniform vec4 anim;
varying vec3 local;
void vertex(){
	local=VERTEX;
}
void fragment(){
	// Screen-door coverage prevents layers of the same hull from blowing out
	// at grazing angles and still lets the road show through a close pass.
	ivec2 xy=ivec2(FRAGCOORD.xy);
	float coverage=float(((xy.x&1)*2+(xy.y&1))*4+(((xy.x>>1)^(xy.y>>1))&3))*.0625+.03125;
	if(coverage>anim.a) discard;
	float rim=1.-abs(dot(normalize(NORMAL),normalize(VIEW)));
	float band=smoothstep(.67,.86,.5+.5*sin(local.y*116.+clock*26.));
	float sweep=pow(.5+.5*cos(local.z*3.6+clock*6.),11.);
	vec3 c=anim.rgb*(.17+.35*band+sweep*.47+2.21*pow(rim,2.7));
	c+=vec3(.6,.95,1.)*pow(rim,5.)*1.09;
	ALBEDO=c;
}
