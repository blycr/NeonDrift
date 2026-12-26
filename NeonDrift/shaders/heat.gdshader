shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled;
uniform float clock;
#include "res://shaders/jet_path.gdshaderinc"
uniform float throttle;
uniform sampler2D frame:hint_screen_texture,filter_linear,repeat_disable;
void vertex(){
	float x=(round(COLOR.g*2.)-1.)*1.215;
	float t=UV.y;
	VERTEX.xy=vec2(x,.024)+(VERTEX.xy-vec2(x,.024))*(1.+.18*sin(14.*t-23.*clock))*(1.-t*.7);
	VERTEX.z=2.415+t*(.59+throttle*3.34);
	VERTEX.xy+=jet_offset(VERTEX.z,t,1.);
}
void fragment(){
	vec2 m=vec2(sin(UV.x*19.+UV.y*17.-clock*21.),cos(UV.y*27.-clock*33.));
	ALBEDO=texture(frame,SCREEN_UV+m*.0034*throttle).rgb;
	ALPHA=.33*throttle*sin(3.14159*UV.y);
}
