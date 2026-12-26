shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled;
uniform sampler2D frame : hint_screen_texture, filter_linear, repeat_disable;
uniform float clock;
instance uniform vec4 anim;
varying float side;

void vertex(){
	side=sign(VERTEX.x);
	float t=UV.y;
	vec2 neck=vec2(side*.595,-.053);
	float ripple=.045*sin(t*28.-clock*32.+side)+.04*sin(UV.x*18.85+t*9.);
	float width=(.82+.32*anim.w+ripple)*(1.-.79*smoothstep(.02,.84,t))+.36*smoothstep(.7,1.,t);
	VERTEX.xy=neck+(VERTEX.xy-neck)*width;
	VERTEX.xy+=t*t*vec2(side*.14+.048*sin(t*14.+clock*16.),.063*cos(t*22.-clock*18.));
	VERTEX.z=2.05+t*(1.3+anim.w*2.65+.18*sin(19.*clock+side));
}

void fragment(){
	float t=UV.y;
	float a=UV.x*6.283185;
	vec2 eddy=vec2(sin(a*3.+t*19.-clock*22.),cos(a*4.-t*16.+clock*26.));
	vec3 haze=texture(frame,SCREEN_UV+eddy*.0023*anim.w).rgb;
	float core=pow(.5+.5*cos(t*34.-clock*6.+eddy.y*.6),2.);
	float burn=(.9+.13*eddy.x+.11*core)*(1.-smoothstep(.14,.81,t));
	vec3 flame=mix(anim.rgb*1.68,vec3(2.75,2.5,2.4),(.24+.36*core)*(1.-t));
	ALBEDO=mix(haze,flame,burn);
	ALPHA=(.17+.52*anim.w)*(1.-smoothstep(.41,1.,t))*smoothstep(0.,.075,t);
}
