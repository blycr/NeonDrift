shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;
uniform float station;
uniform float clock;
uniform float speed;
uniform float pilot;
uniform vec3 spray; // road contact, water film, lateral velocity
uniform float rain;
uniform float boost;
uniform float burst;
uniform bool full;
varying vec3 ink;
varying float opacity;
varying float style;
void vertex(){
	vec3 seed=COLOR.rgb;
	style=round(COLOR.a*3.);
	float side=seed.x>.5?1.:-1.;
	float z=mod(seed.z*72.+station,72.)-62.;
	float x=side*(2.7+abs(seed.x-.5)*17.8);
	float drift=sin(1.33*clock+seed.z*54.);
	float y=.12+seed.y*seed.y*6.8;
	vec3 p;
	vec2 uv=UV-.5;
	vec3 cyan=vec3(.21,1.03,1.52),amber=vec3(1.34,.27,.22);
	ink=mix(cyan,amber,step(.67,seed.y));
	if(style<.5){
		float span=(.03+speed*speed*.85+boost*.88)*(.21+seed.x*.57);
		p=vec3(x+.18*drift,y+.19*sin(seed.x*52.+clock*1.3),z);
		p+=vec3(uv.x*(.021+.032*seed.y),uv.y*.021,uv.y*span);
		opacity=smoothstep(.24,.94,speed)*(.22+seed.y*.52)*smoothstep(-59.,-17.,z)*smoothstep(0.,3.,8.5-z);
		opacity*=smoothstep(1.45,3.6,abs(p.x-pilot));
	}else if(style<1.5){
		// Spray leaves the outer nacelle tangentially, then falls back to the road.
		float t=fract(clock*(2.9+seed.y*1.5)+seed.z);
		float mist=step(.52,seed.y);
		float reach=t*(3.5+speed*2.9);
		float fan=(.14+abs(seed.x-.5)*.64)*(.72+.71*spray.y);
		float lift=(.18+(.24+.86*seed.z)*spray.y)*4.*t*(1.-t);
		p=vec3(pilot+side*(1.32+reach*fan)-spray.z*t*1.48,.095+lift,1.17+reach);
		p.xy+=uv*mix(vec2(.021+.035*seed.r,.057),vec2(.18+t*.95),mist);
		p.z+=uv.y*(1.-mist)*(.26+.45*seed.z);
		ink=mix(vec3(.34,.61,.91),vec3(.84,.32,.61),.47+.4*drift);
		ink=mix(ink,vec3(.19,.79,1.37),spray.y);
		opacity=rain*spray.x*speed*mix(.78,.18,mist)*(.45+1.04*spray.y)
			*smoothstep(.01,.18,t)*(1.-smoothstep(.36,1.,t));
	}else{
		float t=1.-burst;
		p=vec3(pilot+(seed.x-.5)*(5.+16.*t),seed.y*(2.+t*4.),seed.z*5.+t*4.);
		p.xy+=uv*(.34+t*.6);
		ink=vec3(.033,1.42,1.03);
		opacity=burst*.15;
	}
	opacity*=full||seed.z<.62?1.:0.;
	VERTEX=p;
}
void fragment(){
	float k=max(0.,1.-length(UV*2.-1.));
	ALBEDO=ink;
	ALPHA=opacity*k*(style>.5?k:1.);
}
