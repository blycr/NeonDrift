shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform float level;
void fragment(){
	ALBEDO=COLOR.rgb*COLOR.rgb*2.6;
	ALPHA=level*.64;
}
