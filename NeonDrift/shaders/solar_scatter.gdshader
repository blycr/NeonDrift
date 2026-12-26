shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 sun_axis;
uniform vec3 tint;
uniform float strength;
void vertex(){
	POSITION=vec4(VERTEX.xy,1.,1.);
}
void fragment(){
	vec4 origin=PROJECTION_MATRIX*vec4(mat3(VIEW_MATRIX)*sun_axis,0.);
	vec2 center=origin.xy/max(origin.w,.001)*vec2(.5,-.5)+.5;
	vec2 ray=center-SCREEN_UV;
	float radius=length(ray*vec2(VIEWPORT_SIZE.x/VIEWPORT_SIZE.y,1.));
	float visibility=0.;
	if(radius<1.05 && origin.w>.1){
		float jitter=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.005838))));
		for(int i=0;i<24;i++){
			float f=(float(i)+jitter)/24.;
			vec2 p=SCREEN_UV+ray*f*.94;
			// Forward+ reverse Z. Only rays that clear the skyline contribute.
			float depth=textureLod(scene_depth,p,0.).r;
			visibility+=(1.-smoothstep(.00005,.00068,depth))*(1.-f*.58);
		}
		visibility/=17.;
	}
	float z=textureLod(scene_depth,SCREEN_UV,0.).r;
	float air=1.-smoothstep(.003,.014,z);
	ALBEDO=tint*strength*air*visibility*(.36*exp(-radius*4.6)+.05*exp(-abs(ray.y)*65.-radius*2.));
	ALPHA=1.;
}
