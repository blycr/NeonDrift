shader_type canvas_item;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform float pause_mix;
void fragment(){
	vec2 uv = SCREEN_UV;
	vec3 sharp = texture(scene,uv).rgb;
	vec3 c = sharp;
	if(pause_mix>.001){
		vec2 d = SCREEN_PIXEL_SIZE*(pause_mix*1.1);
		vec3 blurred = sharp*0.24;
		blurred += .13*(texture(scene,uv+d).rgb+texture(scene,uv-d).rgb
				+texture(scene,uv+vec2(d.x,-d.y)).rgb+texture(scene,uv-vec2(d.x,-d.y)).rgb);
		blurred += .06*(texture(scene,uv+vec2(d.x*2.,0.)).rgb+texture(scene,uv-vec2(d.x*2.,0.)).rgb
				+texture(scene,uv+vec2(0.,d.y*2.)).rgb+texture(scene,uv-vec2(0.,d.y*2.)).rgb);
		c = mix(sharp,blurred,pause_mix);
	}
	float light = smoothstep(.04,.57,UV.x+UV.y*.075);
	float shade = (.10+.77*light)*(1.-pause_mix*.44);
	shade *= 1.0-.46*smoothstep(.26,.55,abs(UV.y-.5));
	COLOR = vec4(mix(vec3(.024,.012,.082),c,shade),1.);
}
