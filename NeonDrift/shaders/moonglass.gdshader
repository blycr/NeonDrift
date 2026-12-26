shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D film : repeat_enable,filter_linear_mipmap_anisotropic;
uniform vec4 jets[9];
uniform float tick;
instance uniform float along;
varying vec2 sheet;
void vertex(){sheet=vec2(-VERTEX.x,along-VERTEX.z);}
void fragment(){
	vec2 p=sheet;
	vec3 map=texture(film,vec2(p.x,UV.y*50.)*vec2(.28,.08)).rgb;
	vec2 seam=abs(fract(vec2(p.x*.238095,UV.y*5.))-.5);
	float ao=smoothstep(.473,.499,max(seam.x,seam.y));
	float wet=.24+.76*map.r;
	float band=abs(p.x);
	float rim=abs(band-11.9);
	vec3 neon=mix(vec3(1.73,.035,.27),vec3(.017,1.34,1.67),smoothstep(-1.,1.,p.x));
	vec3 light=neon*(exp(-rim*10.)+.23*exp(-rim*1.4)*wet);
	float run=pow(.5+.5*cos(p.y*.33-tick*6.),5.);
	light+=neon*(.02+.54*run)*exp(-abs(band-10.37)*12.);
	light+=vec3(.17,.36,.69)*exp(-abs(band-4.2)*7.)*wet;
	for(int i=0;i<9;i++){
		vec2 d=vec2(p.x-jets[i].x,p.y-jets[i].y+1.5);
		vec3 c=mix(vec3(.07,.49,1.7),vec3(1.8,.05,.49),jets[i].w);
		light+=jets[i].z*c*wet*(.6*exp(-abs(d.x)*.79-.15*abs(d.y))+1.28*exp(-abs(abs(d.x)-.65)*3.1-.35*abs(d.y)));
	}
	ALBEDO=vec3(.046,.081,.15)*(.45+wet)*(1.-.74*ao);
	ROUGHNESS=.21+.25*map.g;
	METALLIC=.65;
	CLEARCOAT=.53;
	AO=1.-.83*ao;
	EMISSION=light*(1.-.66*ao)+vec3(.012,.02,.063)*map.g;
}
