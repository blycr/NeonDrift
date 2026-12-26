shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform vec4 tide; // clock, submersion, lightning, music
instance uniform vec4 anim;
varying vec3 pos;
varying vec3 face;
void vertex(){
	pos=VERTEX;
	face=NORMAL;
}
float room(vec2 p){
	vec3 q=fract(p.xyx*vec3(.173,.295,.11));
	q+=dot(q,q.zyx+19.19);
	return fract((q.x+q.y)*q.z);
}
void fragment(){
	float kind=round(COLOR.a*3.);
	vec3 ink=pow(COLOR.rgb,vec3(2.2));
	float d=length(VERTEX);
	float s=tide.x;
	float wet=tide.y;
	float lamp=tide.z;
	float surge=tide.w;
	float refraction=sin(pos.y*.22+sin(pos.x*.19)+s*1.43);
	vec3 c;
	if(kind<.5){
		c=ink*.32+vec3(.007,.003,.028);
	}else if(kind<1.5){
		float shine=.98+.16*surge+.62*lamp;
		c=ink*shine*(1.18+.25*wet+.16*refraction);
	}else if(kind<2.5){
		vec2 xy=vec2(abs(face.x)>.5?pos.z:pos.x,pos.y);
		vec2 coords=xy*vec2(.41,.29)+vec2(anim.x,.14);
		vec2 pane=abs(fract(coords)-.5);
		vec2 width=fwidth(coords);
		vec2 trim=1.-smoothstep(vec2(.33,.21)-width*.45,vec2(.36,.27)+width*.45,pane);
		float lit=room(floor(coords));
		float floor_lamp=room(vec2(floor(coords.y*.34),anim.x));
		float stripe=pow(.5+.5*sin(.183*xy.x+pos.y*.014+anim.x),5.);
		vec3 sky=mix(vec3(.018,.006,.059),vec3(.086,.027,.129),stripe);
		c=sky*(.68+.32*abs(face.z))+.019*ink;
		vec3 tint=mix(ink,vec3(1.,.36,.093),smoothstep(.87,.96,lit));
		float window=trim.x*trim.y*smoothstep(.34,.58,lit)*(.11+.83*floor_lamp);
		c+=tint*window*(.43+lamp*.39)*(1.-smoothstep(.55,1.15,max(width.x,width.y)));
		c+=ink*(.038+.017*surge)*sin(pos.y*.078+anim.x)*stripe;
		c+=vec3(.064,.34,.68)*lamp*pow(.5+.5*sin(xy.x*.31+5.*refraction),5.)*wet;
		if(abs(face.y)>.5)c*=.24;
	}else{
		// Enamel marquee: an illuminated slatted sun above reflected ripples.
		vec2 p=UV*2.-1.;
		float r=length(p);
		float w=max(.006,fwidth(p.y));
		float groove=fract(p.y*5.1+.25);
		float cut=mix(.56,.0,smoothstep(-1.,.39,p.y));
		float slat=mix(smoothstep(cut-.05,cut+.05,groove),1.,smoothstep(.09,.37,p.y));
		float disc=(1.-smoothstep(.736,.74+w,r))*slat;
		vec3 sun=mix(vec3(1.45,.027,.23),vec3(2.29,.87,.11),smoothstep(-.67,.71,p.y));
		float ring=1.-smoothstep(.009,.012+w,abs(r-.862));
		c=vec3(.029,.005,.052)+sun*(disc+.159*exp(-abs(r-.73)*5.));
		c+=vec3(.83,.063,.57)*ring*(.86+surge*.54);
	}
	// Subtle shimmer on the glass, never on the lane markings.
	c*=1.+wet*.19*refraction;
	vec3 haze=mix(vec3(.095,.023,.147),vec3(.017,.042,.154),wet);
	c=mix(c,haze,smoothstep(72.,832.,d)*.91);
	ALBEDO=max(c,vec3(0.));
}
