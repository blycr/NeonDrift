shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float side;
uniform float time;
varying vec3 wave;
varying float force;
float hash(vec2 p) {
	vec3 a=fract(p.xyx*vec3(.1031,.1030,.0973));
	a+=dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
float surf(vec2 p) {
	vec2 f=fract(p), i=floor(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);
}
void vertex(){
	float z=mix(-101.,24.,UV.x);
	float h=UV.y;
	float q=clamp((time-.017*(z+101.))/2.22,0.,1.);
	float lift=sin(3.14159*q);
	float u=z+side*43.;
	float shape=surf(vec2(u*.21,q*3.))+surf(vec2(u*.51,q*4.))*.36;
	float height=lift*(16.+12.*shape+2.5*sin(.21*u));
	float crest=h*h*h;
	float x=15.3+(q-.42)*7.+crest*(5.2+2.1*shape)+2.*sin(h*6.+u*.26+q*4.)+1.4*shape;
	x+=sin(7.*h+z*.43)*.53+cos(h*19.+z*.54)*.35;
	VERTEX=vec3(side*x,-4.62+h*height,z+crest*(1.5*shape+q*5.));
	force=lift;
	wave=vec3(u,VERTEX.y-q*22.+q*q*20.,q);
}
void fragment(){
	vec2 p=wave.xy;
	float t=wave.z;
	float h=UV.y;
	float bank=surf(p*.32+vec2(0.,t*4.));
	vec2 curl=p+vec2(2.*bank,1.68*surf(p*.17+t*3.));
	float froth=.42*surf(curl*.62)+.28*surf(curl*1.51-t)+.18*surf(p*3.2)+.12*surf(p*8.4);
	// Sheets of water running down the face of the wave.
	float run=surf(vec2(p.x*1.9,p.y*.12-t*6.))*.6+surf(vec2(p.x*4.3,p.y*.25-t*9.))*.4;
	float edge=h+.47*(froth-.55)+.2*(bank-.48);
	float foam=smoothstep(.76,.95,edge)+smoothstep(.62,.82,froth)*.6*h*h;
	float lace=smoothstep(.8,1.,edge)+smoothstep(.76,1.,h)*(.33+.67*smoothstep(.38,.58,bank));
	vec3 n=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	float fres=pow(1.-abs(dot(n,normalize(-VERTEX))),3.);
	// Values are linear: keep the body dark and saturated so it reads as
	// deep sea water lit by a red sunset, not as pale ice.
	vec3 water=mix(vec3(.0012,.004,.011),vec3(.002,.022,.036),clamp(.1+.6*h+.3*bank,0.,1.));
	water*=.6+.8*run;
	vec3 sky=mix(vec3(1.,.13,.04),vec3(.55,.025,.11),clamp(1.-h+.3*bank,0.,1.));
	water+=sky*(.02+.32*fres)*(.35+.65*run);
	water+=vec3(.02,.16,.2)*pow(max(0.,run-.5)*2.,2.)*(1.-h)*.5;
	water+=vec3(1.6,.55,.16)*pow(max(0.,run-.58)*2.4,3.)*h*.28;
	// Sunset light coming through the thin upper part of the wave.
	water+=vec3(1.,.24,.04)*smoothstep(.6,.96,h)*(.12+.38*run)*.6;
	vec3 white=vec3(1.,.78,.66)*(.42+.4*froth);
	ALBEDO=mix(water,white,clamp(foam,0.,1.));
	ALPHA=mix(.9+.08*bank,.9,clamp(foam,0.,1.))*(1.-min(1.,lace*.85))*(1.-smoothstep(.9,1.,h))*smoothstep(.0,.12,force)*smoothstep(0.,.14,h);
}
