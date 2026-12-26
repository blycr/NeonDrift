shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float time;
varying float fade;
varying float mist;
void vertex(){
	vec4 k=INSTANCE_CUSTOM;
	float side=k.a*2.-1.;
	float z=mix(-92.,15.,k.r);
	float v=time-.017*(z+101.)-.26*k.g;
	float q=clamp(v/2.14,0.,1.);
	float height=4.*q*(1.-q)*(9.+30.*k.b);
	float x=14.+v*(k.g*19.-6.)+4.*cos(k.r*357.);
	float u=fract(k.b*52.136);
	mist=step(.975,u);
	float size=mix(.03+.16*u*u,3.4+5.*k.g,mist);
	vec3 pos=vec3(side*x,-3.62+height,z+v*(5.+k.b*8.));
	vec2 d=vec2(side*(k.g*19.-6.),(1.-2.*q)*37.);
	d=normalize(d+vec2(.001));
	vec2 local=mat2(vec2(d.y,-d.x),d)*VERTEX.xy*vec2(1.,mix(1.+abs(1.-q*2.)*3.,1.,mist));
	VERTEX=pos+mat3(INV_VIEW_MATRIX)*vec3(local*size,0.);
	fade=smoothstep(0.,.2,q)*(1.-smoothstep(.69,1.,q))*smoothstep(1.,6.,length(pos-CAMERA_POSITION_WORLD));
}
void fragment(){
	float r=length(UV-.5)*2.;
	ALBEDO=mix(vec3(1.25,.92,.78),vec3(.62,.24,.22),mist);
	ALPHA=mix(.62*(1.-smoothstep(.25,1.,r)),.1*pow(max(0.,1.-r),2.),mist)*fade;
}
