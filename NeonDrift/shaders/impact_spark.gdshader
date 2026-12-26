shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec3 ember=vec3(1.75,.38,.042);
uniform float life=1.;
varying float heat;
varying float strand;
void vertex(){
	heat=clamp(.5-VERTEX.z*2.,0.,1.);
	strand=fract(float(INSTANCE_ID)*.618034);
	VERTEX.z*=.32+1.24*strand;
	VERTEX.xy*=.36+.69*heat;
}
void fragment(){
	vec3 white=vec3(1.65,1.55,1.21)*smoothstep(.78,1.,heat);
	ALBEDO=(ember*(.42+heat*.86)+white)*(.64+.56*strand);
	ALPHA=life*smoothstep(0.,.44,heat);
}
