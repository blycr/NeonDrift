shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
#include "res://shaders/ribbon.gdshaderinc"
uniform float blackout;
varying vec3 local;
void vertex(){
	local=VERTEX;
	VERTEX=on_road(VERTEX);
}
void fragment(){
	float edge = abs(UV.y-.5)*2.;
	ALBEDO = pow(COLOR.rgb,vec3(2.2))*1.6;
	ALPHA = (1.-blackout)*(.10+.38*pow(edge,4.))*(.83+.17*cos(local.y*45.));
}
