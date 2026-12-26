shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform float clock;
uniform vec4 beat;
uniform sampler2D dent : repeat_enable,filter_linear_mipmap;
varying vec3 coords;
varying vec3 axis;
void vertex(){
	coords=VERTEX;
	axis=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec3 eye=normalize((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz-CAMERA_POSITION_WORLD);
	vec3 ray=reflect(eye,axis);
	float fresnel=pow(1.-abs(dot(eye,axis)),2.4);
	float cell=texture(dent,ray.xy*.26+clock*.001).r;
	vec3 ice=vec3(.025,.59,1.16);
	vec3 rose=vec3(1.27,.013,.47);
	vec3 facet=mix(ice,rose,clamp(.52+.46*ray.x+.21*ray.y,.0,1.));
	float bend=abs(ray.y+.19*ray.x+.16*sin(clock*.48+ray.z));
	vec3 bc=vec3(UV,1.-UV.x-UV.y);
	vec3 nn=bc/max(fwidth(bc),vec3(.00001));
	float edge=1.-smoothstep(.0,1.05,min(nn.x,min(nn.y,nn.z)));
	float shine=1.-smoothstep(.0,.031,bend);
	float freq=abs(sin(12.*ray.z+ray.x*8.));
	float strip=pow(freq,18.)*(.91*beat.x+.42);
	vec3 col=facet*(.031+.38*fresnel+.13*cell*cell+.48*exp(-bend*13.));
	col+=facet*(.22*strip+1.18*edge+.74*shine);
	col+=vec3(.73,.77,1.)*fresnel*shine;
	// Look into the stone: refracted inclusions drift against the facet,
	// a lit core runs along the axis and the colour shifts toward the tips.
	vec3 inward=refract(eye,axis,.66);
	vec2 deep=coords.xz*.043+coords.y*vec2(.011,.017)+inward.xz*.55;
	float veil=texture(dent,deep).r;
	float flaw=smoothstep(.64,.86,texture(dent,deep*2.7+inward.xy*.3).g);
	float core=exp(-length(coords.xz)*.21);
	float tip=smoothstep(-20.,30.,coords.y);
	vec3 depth_tint=mix(vec3(.03,.25,.62),vec3(.78,.06,.42),tip);
	float inside=1.-fresnel;
	col+=depth_tint*inside*(.12+.42*veil*veil+.55*core);
	col+=vec3(.95,.9,1.15)*flaw*inside*(.18+.5*core);
	col*=.82+.36*smoothstep(.2,.8,veil);
	ALBEDO=mix(col,vec3(.127,.035,.27),.79*smoothstep(104.,870.,length(VERTEX)));
}
