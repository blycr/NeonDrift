shader_type spatial;
render_mode unshaded,cull_disabled;
void fragment(){
	float falloff=1.-smoothstep(450.,745.,length(VERTEX));
	vec3 c=pow(COLOR.rgb,vec3(2.2));
	ALBEDO=mix(vec3(.007,.006,.027),c*(COLOR.a>.1?1.94:.32),falloff);
}
