shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
void fragment() {
	float x = 2.0*UV.x-1.0;
	float t = UV.y;
	float jet = exp(-t*15.0);
	float core = exp(-x*x*mix(52.0,5.0,jet));
	float glow = exp(-4.5*x*x);
	float decay = (1.0-t)*(1.0-t);
	vec3 tint = mix(COLOR.rgb*COLOR.rgb,vec3(1.0),jet*.84);
	ALBEDO = tint * (core*(.77+jet*3.1)+glow*(.18+jet*.58));
	ALPHA = COLOR.a*decay;
}
