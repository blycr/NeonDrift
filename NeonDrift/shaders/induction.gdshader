shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float level=1.;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
	vec3 n=dot(NORMAL,VIEW)<0.?-NORMAL:NORMAL;
	NORMAL=n;
	vec3 wn=mat3(INV_VIEW_MATRIX)*n;
	vec3 r=reflect(-VIEW,n);
	vec3 tint=pow(COLOR.rgb,vec3(2.2));
	float kind=round(COLOR.a*3.);
	float dist=length(VERTEX);
	vec3 stock=texture(grain,UV*vec2(.23,1.3)).rgb;
	float ridge=abs(fract(UV.x*.53)-.5);
	float seam=(1.-smoothstep(.006,.015+fwidth(ridge),ridge))*(1.-smoothstep(35.,85.,dist));
	float rim=pow(1.-clamp(dot(n,VIEW),0.,1.),3.);
	float wash=1.-smoothstep(26.,220.,dist);
	float halo=.15+.85*wash;
	float radial=length(local.xy);
	float angle=atan(local.y,local.x);
	float side=.5+.5*sin(angle*3.+radial*.024);
	vec3 neon=mix(vec3(.15,.025,.95),vec3(.006,.64,1.5),side);
	float sheen=pow(max(0.,dot(r,normalize(vec3(-.45,.7,.28)))),18.);
	float top=pow(max(0.,wn.y),3.);
	float mirror=exp(-abs(r.y-.16)*12.);
	ALBEDO=tint*(.56+.5*stock.r)*(1.-.83*seam);
	METALLIC=.76;
	ROUGHNESS=clamp(.18+.23*stock.g+.37*seam,.16,.79);
	SPECULAR=.48;
	CLEARCOAT=.38;
	AO=1.-.8*seam;
	EMISSION=(vec3(.035,.066,.17)*(.14+top)+neon*(.088*rim+.23*mirror+.037*side)
		+vec3(.45,.77,1.)*sheen)*(.45+.55*wash)*(.47+stock.r)*(1.-seam);
	vec3 axis=normalize(vec3(dFdy(UV.y),-dFdx(UV.y),.00001));
	// Anodised front plate with a shallow rolled shoulder and light spilling from the recess.
	if(kind>2.5){
		float v=UV.y;
		float ribs=abs(fract(UV.x*1.06)-.5);
		float bevel=exp(-v*26.)+.52*exp(-(1.-v)*31.);
		float ao=smoothstep(.0,.32,v)*(1.-.8*smoothstep(.72,1.,v));
		float machining=(1.-smoothstep(.018,.044+fwidth(ribs),ribs))*(1.-smoothstep(.05,.14,fwidth(ribs)));
		float tilt=dot(axis.xy,vec2(.72,.69));
		float reflection=tilt+.29*r.x-.23*r.y+.38*(v-.55);
		float key=exp(-abs(reflection-.48)*6.)+exp(-abs(reflection+.71)*13.);
		float brushed=.66+stock.g*.6+.11*stock.r;
		vec3 metal=mix(vec3(.12,.21,.42),vec3(.48,.77,.96),key);
		EMISSION=(metal*(.048+.85*key+.7*bevel)*(.23+.77*ao)+neon*exp((v-1.)*5.)*.46)
			*brushed*(1.-.82*seam-.12*machining)*(.16+.84*wash);
		ROUGHNESS=.22+.22*stock.g;
		ALBEDO*=ao;
		AO*=ao;
	} else if(kind>1.5){
		float inner=exp(-UV.y*6.);
		EMISSION+=neon*(.04+.34*inner)*halo;
	}
	if(kind>.5&&kind<1.5){
		float bulb=smoothstep(.0,.28,UV.y)*(1.-smoothstep(.7,1.,UV.y));
		float pulse=.72+.28*cos(UV.x*.93+TIME*2.);
		EMISSION=tint*(.78+2.45*bulb)*pulse*halo+vec3(.3,.52,.77)*bulb*wash;
		METALLIC=.22;
	}
	EMISSION*=level;
}
