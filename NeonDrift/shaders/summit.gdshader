shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D bays : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D density : repeat_enable,filter_linear_mipmap;
uniform sampler2D posters : source_color, filter_linear_mipmap,repeat_disable;
uniform float clock;
varying vec3 p;
varying vec3 axis;
varying vec3 rel;
void vertex() {
	p=VERTEX;
	axis=NORMAL;
	rel=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
float hash(vec2 id) {
	vec3 a=fract(vec3(id.xyx)*vec3(.105,.121,.097));
	a+=dot(a,a.zyx+31.99);
	return fract((a.x+a.y)*a.z);
}
void fragment() {
	vec3 tint=COLOR.rgb;
	float channel=round(COLOR.a*3.);
	float d=length(VERTEX);
	float sky=exp(-abs(rel.x)/max(6.,d)*2.5);
	vec3 haze=mix(vec3(.094,.038,.238),vec3(.79,.144,.086),sky);
	vec3 c;
	if(channel<.5){
		// Columnar rock. Facet lighting, horizontal mineral seams and a
		// sparse survey mesh share the same fixed mountain coordinates.
		vec3 n=axis;
		float sun=clamp(dot(n,normalize(vec3(.33,.61,-.72))),0.,1.);
		vec2 strata_uv=vec2(p.x*.635+p.z,p.y+p.x*.16);
		float weather=texture(density,strata_uv*.0021).r;
		float grain=texture(density,strata_uv*vec2(.031,.16)).r;
		float band=(p.y+p.x*.151+sin(p.z*.034)*4.+sin(p.x*.027)*2.+12.*weather+grain*.52)*.178;
		float stratum=fract(band);
		float strata=hash(vec2(floor(band),floor(p.z*.012)));
		float line=1.-smoothstep(.008,.016+fwidth(band),min(stratum,1.-stratum));
		vec3 tri=vec3(UV,1.-UV.x-UV.y);
		float wire=1.-smoothstep(.0,1.05,min(min(tri.x/max(.0001,fwidth(tri.x)),tri.y/max(.0001,fwidth(tri.y))),tri.z/max(.0001,fwidth(tri.z))));
		c=mix(vec3(.003,.004,.027),vec3(.069,.024,.151),tint.r*.68+strata*.31);
		c+=vec3(.66,.116,.056)*pow(sun,2.)*(.28+.38*strata);
		c*=.23+.61*grain+.46*weather;
		c+=mix(vec3(.024,.089,.245),vec3(.28,.033,.126),sun)*(wire*.56+line*.35);
		c+=vec3(.53,.083,.045)*smoothstep(.62,.89,weather)*strata*sun;
		c+=vec3(.041,.014,.108)*exp(-abs(rel.y+60.)*.011)*strata;
		c=mix(c,haze,smoothstep(70.,1040.,d)*.78);
	}else if(channel<1.5){
		// Faceted bronze glass. Each building gets a different window grid,
		// reflection angle, and sequence of illuminated office floors.
		vec2 face=vec2(abs(axis.x)>.58?p.z:p.x,p.y);
		vec2 cell=face*vec2(.45,.29)+tint.rg*25.;
		vec2 uv=cell/vec2(8.,16.);
		vec3 glass=texture(bays,uv).rgb;
		float on=hash(floor(cell)+tint.gb);
		float slab=hash(vec2(floor(cell.y*.42),tint.r));
		vec2 mullion=abs(fract(cell)-.5);
		float panes=(1.-smoothstep(.33,.47,mullion.x))*(1.-smoothstep(.29,.39,mullion.y));
		vec3 lamp=mix(vec3(.042,.48,.94),vec3(1.31,.47,.105),tint.g);
		float reflection=.5+.5*cos(dot(normalize(VERTEX),NORMAL)*5.3+tint.r*3.1);
		c=vec3(.008,.006,.032)+vec3(.086,.019,.14)*(glass.r+reflection*.66);
		c+=lamp*(.15+1.28*glass.b)*panes*smoothstep(.39,.85,on)*(.24+.82*slab);
		c+=vec3(.64,.084,.027)*pow(reflection,6.)*smoothstep(-18.,126.,p.y)*glass.g;
		c+=vec3(.56,.085,.057)*pow(max(axis.y,0.),6.);
		c*=.79+.21*abs(axis.z);
	}else if(channel<2.5){
		c=pow(tint,vec3(2.2))*2.8;
	}else{
		vec2 uv=vec2(UV.x,1.-UV.y);
		vec3 ink=texture(posters,uv*.49+.005+step(vec2(.5),tint.rg)*.5).rgb;
		c=ink*(.85+.14*cos(uv.y*347.))+.12*ink*sin(clock*3.7+uv.y*17.);
	}
	if(channel>.5){
		float depth=smoothstep(62.,810.,d);
		c=mix(c,haze,.73*depth);
		c+=vec3(.072,.009,.074)*exp(-abs(rel.y+17.)*.037);
		c=mix(c,haze*vec3(.65,.63,1.25),.64*smoothstep(970.,2400.,d));
	}
	ALBEDO=c;
}
