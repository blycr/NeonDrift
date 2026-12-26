shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D metal : repeat_enable, filter_linear_mipmap_anisotropic;
void fragment(){
	vec3 n=normalize(NORMAL);
	float rim=1.-clamp(dot(n,VIEW),0.,1.);
	float lat=UV.y*32.;
	float seam=abs(fract(lat)-.5);
	float cuts=abs(fract(UV.x*24.+.47*floor(lat))-.5);
	float groove=min(seam,cuts);
	float aa=min(.12,fwidth(lat));
	float trim=1.-smoothstep(.0,.025+aa,groove);
	vec3 mill=texture(metal,UV*vec2(28.,16.)).rgb;
	vec3 r=reflect(-VIEW,n);
	float sky=smoothstep(-.2,.42,r.y);
	vec3 dusk=mix(vec3(.16,.014,.08),vec3(.013,.045,.13),sky);
	float key=pow(max(0.,dot(r,normalize(vec3(-.53,.7,-.4)))),14.);
	vec3 fire=vec3(2.4,.47,.06);
	vec3 corona=mix(vec3(.16,.5,2.4),fire,smoothstep(-.56,.41,n.y-n.x*.52));
	ALBEDO=vec3(.06,.044,.103)*(.5+mill.g);
	ROUGHNESS=.17+.14*mill.r;
	METALLIC=.87;
	EMISSION=(dusk+fire*(.21*exp(-abs(r.y+.1)*9.)+.54*key))*(1.-trim*.76)*(.57+mill.r);
	EMISSION+=corona*(1.9*pow(rim,3.)+.24*trim*exp(-abs(lat-15.)*.36));
}
