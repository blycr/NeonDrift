shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D posters : source_color, filter_linear_mipmap, repeat_disable;
uniform float clock;
uniform sampler2D bays:filter_linear_mipmap_anisotropic,repeat_enable;
uniform float thunder;
// Fog colour from the environment. The district fogs on its own, more
// gently than the global fog, so its far end keeps windows and posters.
uniform vec3 haze=vec3(.53,.19,.51);
varying vec3 city;
varying vec3 norm;
void vertex(){
	city=VERTEX;
	norm=NORMAL;
	// Blocks at the far end of the streamed span grow out of the ground
	// instead of popping in as a fogged slab.
	float d=length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz);
	float sink=smoothstep(430.,640.,d);
	VERTEX.y=mix(VERTEX.y,-16.-(VERTEX.y+16.)*.02,sink*sink*(3.-2.*sink));
}
float h21(vec2 p){
	vec3 a=fract(p.xyx*vec3(.128,.103,.147));
	a+=dot(a,a.yzx+32.457);
	return fract((a.y+a.z)*a.x);
}
void fragment(){
	float kind=round(COLOR.a*3.);
	vec3 c=COLOR.rgb;
	vec3 blue=vec3(.015,.68,1.21);
	vec3 hot=vec3(1.63,.01,.42);
	vec3 white=vec3(.75,1.12,1.32);
	vec3 ink=pow(c,vec3(2.2));
	if(kind<.5){
		vec2 face=vec2(abs(norm.x)>.45?city.z:city.x,city.y);
		vec2 f=face*vec2(.047,.021)+c.rg;
		vec3 wall=texture(bays,f).rgb;
		vec3 view=mat3(INV_VIEW_MATRIX)*VIEW;
		vec2 axis=vec2(abs(norm.x)>.45?view.z:view.x,view.y);
		vec3 interior=texture(bays,f-axis*vec2(.031,.017)).rgb;
		float col=abs(fract(face.x/2.36)-.5);
		float fin=(1.-smoothstep(.013,.039,col))*.8;
		float lit=h21(floor(f*vec2(8.,16.))+c.rr*151.);
		float window=wall.g*interior.b;
		vec3 neon=mix(blue,hot,step(.45,c.r));
		vec3 lamp=mix(blue,white,lit*.81);
		float far=smoothstep(31.,276.,length(VERTEX));
		ink=vec3(.003,.007,.018)+neon*(.026*wall.r+.021*fin);
		ink+=lamp*window*(.18+lit*.46)*(1.-fin)*(.54+.46*abs(norm.x));
		ink+=wall.g*vec3(.009,.026,.061)*pow(abs(view.y),.44);
		ink+=thunder*(vec3(.13,.26,.39)+window*.23)*(.27+abs(norm.z)*.69);
		if(c.b>.18)ink+=neon*.029*wall.r;
		ink=mix(ink,vec3(.016,.092,.21),far*.38);
		if(abs(norm.y)>.7) ink=vec3(.007,.012,.028)+white*thunder*.18;
	}else if(kind<1.5){
		ink*=2.16;
	}else if(kind<2.5){
		ink*=.37+1.72*pow(.5+.5*sin(city.y*.46+city.z*.26-clock*5.2),4.);
	}else{
		vec2 uv=vec2(UV.x,1.-UV.y);
		vec2 quadrant=step(vec2(.5),c.rg);
		vec3 poster=texture(posters,quadrant*.5+.004+uv*.492).rgb;
		float hum=sin(uv.y*280.+clock*4.);
		float flick=.90+.10*step(.08,h21(vec2(floor(clock*12.),c.r+c.g*4.)));
		float scan=exp(-60.*abs(fract(clock*.21+uv.y)-.55));
		ink=(poster*.55+vec3(.004,.018,.056))*(.89+.11*hum)*flick;
		ink+=blue*(scan*.17+.043*hum);
		vec2 curtain=vec2(uv.x*413.,uv.y*7.+clock*6.1);
		float spray=h21(floor(curtain));
		ink+=white*step(.941,spray)*pow(1.-fract(curtain.y),3.)*.235;
	}
	NORMAL=dot(NORMAL,VIEW)<0.?-NORMAL:NORMAL;
	METALLIC=kind<.5?.65:.21;
	ROUGHNESS=kind<.5?.235:.32;
	ALBEDO=kind<.5?vec3(.062,.065,.098):vec3(.018,.016,.029);
	float recession=smoothstep(30.,158.,length(VERTEX));
	EMISSION=mix(ink,vec3(dot(ink,vec3(.21,.72,.07))),.22*recession)*mix(.9,.6,recession);
	float dist=length(VERTEX);
	FOG=vec4(haze,(1.-exp(-dist*.0027))*.94);
}
