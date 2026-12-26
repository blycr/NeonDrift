shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec3 color=vec3(2.9,.003,.008);
uniform float power=1.;
uniform float clock;
uniform int pattern;
void fragment(){
	vec2 p=UV*2.-1.;
	float r=length(p);
	float mask=0.;
	if(pattern==0){
		mask=.18*pow(max(0.,1.-r),.64)+exp(-abs(r-.87)*42.)+exp(-abs(r-.60)*64.)*.6;
		mask+=.75*step(.72,r)*step(r,.98)*smoothstep(.52,.83,sin(atan(p.y,p.x)*16.+clock*5.));
	}else if(pattern==1){
		mask=(.18+.72*smoothstep(.79,.95,abs(p.x))+.49*step(.71,fract(abs(p.x)*1.5+UV.y*11.+clock*2.)))*(1.-smoothstep(.66,1.,abs(p.y)));
	}else if(pattern==2){
		mask=exp(-r*r*6.)+.47*exp(-abs(p.y)*38.-abs(p.x)*2.);
	}else{
		mask=pow(max(0.,1.-r),.42)*(.47+.28*sin(UV.y*78.+clock*7.))+.73*exp(-abs(r-.96)*52.);
	}
	ALBEDO=color*power;
	ALPHA=min(1.,mask);
}
