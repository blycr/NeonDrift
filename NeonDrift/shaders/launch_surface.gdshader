shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D alloy : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float clock;
instance uniform float link = 0.;
varying vec2 deck;
void vertex(){
	deck=VERTEX.xz;
}
float band(float d,float size){
	float w=max(0.005,fwidth(d)*0.56);
	return 1.-smoothstep(size-w,size+w,abs(d));
}
void fragment(){
	vec3 grain=texture(alloy,deck*vec2(1.17,.64)).rgb;
	float x=abs(deck.x);
	float z=deck.y-3.1;
	float edge=abs(x-1.56);
	float rail=band(edge,.075);
	float groove=band(edge,.132);
	float tread=band(mod(z+.10,.2)-.1,.03);
	float plate=band(mod(z+.57,1.14)-.57,.022);
	float inset=band(x-1.15,.029);
	float alloy_edge=smoothstep(1.38,1.48,x);
	float occlusion=1.-.54*plate-.23*tread-.56*inset;
	float face=step(.95,COLOR.r);
	float run=z-.48-x*.74;
	float chevron=band(mod(run+.98,1.96)-.98,.197)
		*smoothstep(-.18,.02,run)*(1.-smoothstep(4.23,4.39,run))
		*(1.-smoothstep(.98,1.1,x))*face;
	float pulse=pow(.5+.5*cos(run*1.06+clock*6.),3.);
	float glint=exp(-edge*5.)*.35;
	vec3 amber=mix(vec3(2.3,.94,.025),vec3(2.7,1.36,.035),link);
	NORMAL=dot(NORMAL,VIEW)<0.?-NORMAL:NORMAL;
	ALBEDO=mix(vec3(.023,.038,.068),vec3(.31,.42,.54),alloy_edge)
		*(.43+grain.r)*occlusion*(1.-.86*groove);
	AO=max(.1,occlusion);
	METALLIC=.67+.21*alloy_edge;
	ROUGHNESS=.24+grain.g*.19+.12*tread;
	CLEARCOAT=.33;
	EMISSION=amber*(glint+rail*1.13+chevron*(.68+1.25*pulse))
		+vec3(.71,.42,.025)*chevron*pulse;
	EMISSION+=link*amber*band(z-6.64,.075)*face;
}
