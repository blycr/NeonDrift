shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Same panel atlas as the road fleet. The belly and the undersides of the foils
// carry the squadron markings, readable against the solar disc from below.
uniform sampler2D enamel : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D emit : filter_linear_mipmap, repeat_disable;
instance uniform vec4 livery : source_color;
instance uniform bool foil = false;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

float band(float d, float w){
	return 1.0-smoothstep(w,w+max(.001,fwidth(d)),abs(d));
}

void fragment() {
	float id = round(COLOR.r*15.0);
	vec2 uv = (vec2(mod(id,4.0),floor(id/4.0))+.009+.982*fract(UV))*.25;
	vec2 dx = dFdx(UV)*.2455, dy = dFdy(UV)*.2455;
	vec3 skin = textureGrad(enamel,uv,dx,dy).rgb;
	vec3 pack = textureGrad(orm,uv,dx,dy).rgb;
	float mask = textureGrad(emit,uv,dx,dy).r;
	vec3 n = normalize(NORMAL);
	if(dot(n,VIEW)<0.0) n = -n;
	float rim = pow(1.0-max(dot(n,VIEW),0.0),3.0);
	vec3 ink = livery.rgb;
	vec3 pearl = vec3(.72,.81,.93);
	float stripe, lamp;
	if(foil) {
		float a = local.x+.38*local.z;
		stripe = band(a-28.0,1.2)+band(a-32.0,.34);
		lamp = band(a-30.4,.29)+smoothstep(41.7,42.6,local.x);
		if(id==14.0) skin = mix(skin,pearl,.81);
		if(id==8.0 || id==10.0) skin = ink;
	} else {
		float x = abs(local.x);
		float d = local.z-x*1.48;
		float underside = 1.0-smoothstep(-.17,-.06,local.y);
		stripe = (band(d+.23,.14)+band(d-.08,.025))*underside;
		lamp = (band(d-.26,.028)+band(x-.235,.014)*step(.34,d))*underside;
		if(id==7.0) skin = mix(skin,vec3(.011,.016,.046),.74);
		if(id==9.0 || id==11.0) skin = mix(ink,pearl,.1);
	}
	float ao = clamp(pack.r*COLOR.g,.1,1.0);
	NORMAL = n;
	ALBEDO = mix(skin,pearl,clamp(stripe,0.,1.))*ao;
	METALLIC = .38+.42*pack.b;
	ROUGHNESS = clamp(pack.g,.22,.58);
	CLEARCOAT = .7;
	EMISSION = skin*mask*3.15+ink*lamp*1.5+vec3(.36,.46,.91)*rim*.54;
}
