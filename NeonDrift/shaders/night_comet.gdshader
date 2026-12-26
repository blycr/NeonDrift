shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, blend_add, depth_draw_never;
uniform float clock;
uniform sampler2D dust : filter_linear_mipmap, repeat_enable;
instance uniform vec4 anim;
void vertex(){
	VERTEX.x+=.12*sin(11.*UV.y-clock*5.41+anim.w)*UV.y;
	VERTEX.z+=.22*cos(15.*UV.y-clock*7.2)*UV.y;
}
void fragment(){
	float t=UV.y;
	float k=2.*UV.x-1.;
	vec2 flow=vec2(.27*k+anim.r*2.,t*.49-clock*.71);
	float cloud=texture(dust,flow).g;
	float f=texture(dust,flow*2.61).r;
	float flame=clamp(.5+cloud*.91+f*.61-t,0.,1.);
	float d=abs(k+.25*t*(.5-f));
	float center=exp(-d*7.);
	float plumes=pow(.5+.5*sin(k*28.+cloud*7.),5.);
	float head=exp(-t*35.);
	vec3 c=anim.rgb*(.18+center*2.1+.54*plumes)*(.6+f);
	c+=vec3(2.7,1.64,.74)*(center*(1.-t)+head*2.5);
	ALBEDO=c;
	ALPHA=anim.a*(1.-t)*flame*(1.-smoothstep(.23,.99,d));
}
