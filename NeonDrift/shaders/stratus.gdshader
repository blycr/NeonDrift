shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D density : repeat_enable,filter_linear_mipmap;
uniform vec2 wind;
void vertex(){
	vec2 uv=(UV-.5)*4.7+vec2(wind.x*.027,-wind.x*1.51);
	float bank=textureLod(density,uv,3.).r+.24*textureLod(density,uv*1.8,3.).r;
	VERTEX.y+=wind.y*smoothstep(29.,130.,abs(VERTEX.x))*(bank-.54)*44.;
}
// Sample a scrolling bank at different ray depths. A second, sunward
// sample distinguishes the hot silver lining from the shaded interior.
void fragment(){
	vec2 uv=(UV-.5)*4.7+vec2(wind.x*.027,-wind.x*1.51);
	vec2 slope=(UV-.5)*.84;
	vec3 cloud=vec3(.86,.37,.36);
	float opacity=0.;
	for(int i=0;i<8;i++){
		float t=float(i)*.125;
		vec2 p=uv-slope*t;
		float coarse=texture(density,p).r;
		float folds=texture(density,p*3.49+vec2(t*.029,.52)).r;
		float steam=texture(density,p*11.6+vec2(.28,t*.23)).r;
		float mass=.68*coarse+.23*folds+.09*steam;
		float ray=texture(density,p+vec2(-.009,-.027)).r;
		float rim=clamp((coarse-ray)*2.35+.39+steam*.14,0.,1.);
		float body=smoothstep(.24+t*.43,.36+t*.43,mass);
		vec3 lit=mix(vec3(.071,.042,.34),vec3(1.6,.485,.205),rim);
		lit+=vec3(1.2,.69,.47)*pow(t,2.)*(.38+rim);
		cloud=mix(cloud,lit,body*.89);
		opacity+=body*.37;
	}
	float far_mix=smoothstep(97.,580.,length(VERTEX));
	ALBEDO=mix(cloud,vec3(1.24,.54,.41),far_mix*.72);
	ALPHA=wind.y*clamp(opacity,.35,.99)*(1.-smoothstep(614.,1090.,length(VERTEX)));
}
