shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;
uniform float clock;
uniform float power;
#include "res://shaders/jet_path.gdshaderinc"
varying float amount;
void vertex(){
	float seed = COLOR.r;
	float t = fract(seed+clock*(3.0+COLOR.g*1.9));
	float side = sign(VERTEX.x);
	VERTEX.z += t*(2.7+power*.82);
	VERTEX.xy += jet_offset(VERTEX.z,t,.71);
	VERTEX.x += side*t*(COLOR.g*.72-.21)*max(1.,power*1.22);
	VERTEX.y += t*(COLOR.b-.5)*.77;
	amount = (1.-t)*(.36+power)*smoothstep(.0,.16,t);
}
void fragment(){
	ALBEDO = mix(vec3(.065,1.9,2.8),vec3(2.4,.016,.58),step(.4,COLOR.g));
	ALPHA = amount * (1.-abs(UV.x*2.-1.))*(1.-UV.y);
}
