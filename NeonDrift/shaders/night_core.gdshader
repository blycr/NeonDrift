shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform sampler2D grains : repeat_enable,filter_linear_mipmap;
uniform float clock;
uniform vec3 glow;
varying vec3 object_pos;
varying vec3 axis;
instance uniform vec4 anim;
void vertex(){
	object_pos=VERTEX;
	axis=NORMAL;
}
void fragment(){
	vec3 r=normalize(object_pos);
	float edge=1.-abs(dot(normalize(NORMAL),normalize(VIEW)));
	vec2 q=vec2(atan(r.x,r.z),asin(r.y));
	float n=texture(grains,vec2(q.x/TAU+clock*.03,q.y*.22)).r;
	float fine=texture(grains,object_pos.xy*.025+n*.18).r;
	float flame=pow(abs(sin(q.y*9.+n*3.14+fine+clock*1.35)),6.);
	vec3 hue=anim.rgb;
	float beat=glow.x*.3+glow.y*.4;
	vec3 c=vec3(.002,.007,.028)+hue*pow(n,3.)*.26;
	float fire=smoothstep(.38,.75,n+fine*.38)*flame*(.54+beat);
	c+=hue*(fire+.26*n)*(1.+glow.z*1.62)*(.051+anim.w);
	c+=hue*(.51*edge+2.82*pow(edge,3.2))*(.92+glow.z);
	c+=vec3(.51,.71,.81)*pow(max(0.,edge),6.3);
	ALBEDO=c;
}
