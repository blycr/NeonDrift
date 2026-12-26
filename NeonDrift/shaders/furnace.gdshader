shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform float clock;
varying vec4 data;
void vertex(){
	data=INSTANCE_CUSTOM;
	vec2 r=vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
	vec4 c=VIEW_MATRIX*MODEL_MATRIX[3];
	POSITION=PROJECTION_MATRIX*(c+vec4(VERTEX.xy*r,0.,0.));
}
float h(vec2 p){vec3 a=fract(p.xyx*vec3(.1031,.1030,.0973));a+=dot(a,a.yzx+33.33);return fract((a.x+a.y)*a.z);}
float n(vec2 p){
	vec2 i=floor(p),u=fract(p);u=u*u*(3.-2.*u);
	return mix(mix(h(i),h(i+vec2(1,0)),u.x),mix(h(i+vec2(0,1)),h(i+vec2(1)),u.x),u.y);
}
void fragment(){
	vec2 p=UV*2.-1.;
	float r=length(p);
	if(r>1.)discard;
	vec2 x=p*2.51+vec2(data.b*32.,clock*2.7+data.b*24.);
	float fog=n(x)*.52+n(x*2.18)*.28+n(x*4.66)*.14+n(x*11.3)*.09;
	float cloud=clamp(1.-r+.71*(fog-.54),0.,1.);
	float f=data.x;
	float ash=smoothstep(.18,.84,f);
	float heat=clamp(1.6*cloud-.77*f+.41*(fog-.41),0.,1.);
	vec3 fire=mix(vec3(.036,.014,.039),vec3(1.94,.053,.004),smoothstep(.05,.38,heat));
	fire=mix(fire,vec3(3.8,.81,.013),smoothstep(.36,.74,heat));
	fire=mix(fire,vec3(4.4,2.4,1.34),smoothstep(.73,1.,heat));
	if(data.y>.5)fire=mix(vec3(.064,.074,.18),vec3(.72,.49,.66),cloud)+vec3(.34,.61,.87)*smoothstep(.38,.83,fog);
	if(data.y>1.5)fire=vec3(.04,1.4,2.6)*(1.34-f);
	ALPHA=smoothstep(.0,.38,cloud)*(1.-smoothstep(.69,1.,r))*(1.-smoothstep(.54,1.,f))*data.a;
	ALBEDO=fire;
}
