shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/halo.gdshaderinc"
uniform sampler2D alloy : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 gems[8];
uniform int gem_count;
uniform vec3 ship;
uniform vec3 hurdles;
uniform float speed;
#include "res://shaders/landing.gdshaderinc"
varying vec2 deck;
void vertex(){
	deck=vec2(VERTEX.x-4.2,-VERTEX.z);
}
float line(float d,float width){
	float aa=max(.003,fwidth(d)*.56);
	return 1.-smoothstep(width-aa,width+aa,abs(d));
}
void fragment(){
	vec3 grain=texture(alloy,deck*vec2(.54,.16)).rgb;
	float x=abs(deck.x);
	float gap=abs(mod(deck.y+5.,10.)-5.);
	float side=smoothstep(2.39,2.43,x);
	float slot=min(abs(x-2.42),gap);
	float seam=line(slot,.023);
	float bevel=line(slot-.049,.012);
	float tread=line(mod(deck.y+.21,.42)-.21,.067)*side;
	float edge=abs(x-3.12);
	float arrow=abs(mod(deck.y-6.+x*1.176+10.,20.)-10.);
	float lamp=min(edge,max(arrow*.56,x-1.59));
	vec3 ahead=hurdles-vec3(deck.y);
	float bar=min(abs(ahead.x),min(abs(ahead.y),abs(ahead.z)));
	float runup=(1.-smoothstep(19.,27.,bar))*step(.5,dot(step(vec3(0.),ahead),step(abs(ahead),vec3(28.))));
	// Distance is in deck space. Match the same time-to-contact used by the pilot HUD.
	float next=hurdles.x>ship.y?hurdles.x:(hurdles.y>ship.y?hurdles.y:hurdles.z);
	float eta=(next-ship.y)/max(1.,speed);
	float arming=step(1.,speed)*step(.0,eta)*(1.-smoothstep(1.10,1.26,eta));
	float approach=arming*step(ship.y,deck.y)*step(deck.y,next)*smoothstep(2.5,2.9,x);
	float danger=1.-smoothstep(.63,.72,eta);
	float chasing=line(mod(next-deck.y+deck.x*.26,7.)-3.5,.88);
	float ink=line(lamp,.071);
	float trim=line(lamp,.142);
	float grainy=.35+grain.r;
	float bolt=line(abs(deck.x)-2.23,.085)*line(gap-.27,.099);
	float occlusion=1.-.80*seam-.09*tread-.52*bolt;
	vec2 d=(deck-ship.xy)*vec2(.76,.43);
	float shadow=exp(-dot(d,d)-max(0.,ship.z)*.71);
	occlusion*=1.-.84*shadow;
	NORMAL=dot(NORMAL,VIEW)>0.?NORMAL:-NORMAL;
	ALBEDO=mix(vec3(.046,.063,.116),vec3(.13,.15,.21),side)*grainy*(1.-.74*trim-.39*tread)+bevel*.16;
	ALBEDO*=occlusion;
	AO=occlusion;
	// Satin composite, with polished metal only at the edges.
	METALLIC=.20+.52*side;
	ROUGHNESS=.47+.14*grain.g-.19*side+.11*tread+.14*seam;
	SPECULAR=.22;
	CLEARCOAT=.065+.21*side;
	CLEARCOAT_ROUGHNESS=.43;
	float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
	vec3 glow=vec3(.012,.049,.14)*(.21+rim)*grainy;
	glow+=vec3(.005,.65,1.)*shadow*(1.-shadow)*.68;
	for(int i=0;i<gem_count;i++){
		vec2 p=deck-gems[i].xy;
		p.x+=(grain.g-.5)*.32;
		float pool=exp(-dot(p,p)*1.6);
		p*=vec2(5.,.46);
		float streak=exp(-length(p))*grainy;
		glow+=vec3(.005,.46,1.)*(.38*pool+.83*streak)/max(1.,gems[i].z*gems[i].z);
	}
	float alert=max(runup,exp(-bar*1.2));
	vec3 tint=mix(vec3(1.,.31,.024),vec3(2.4,.006,.038),max(alert,approach*danger));
	float safeSide=(abs(ahead.y)==bar?1.:-1.)*deck.x;
	tint=mix(tint,vec3(.01,1.67,.64),smoothstep(-.16,.21,safeSide)*max(alert,arming));
	glow+=tint*approach*chasing*(.37+.61*danger);
	float stripe=line(mod(bar+.95,3.8)-1.9,.18)*step(1.72,x);
	float hatch=line(mod(bar-x*1.26,4.6)-2.3,.37)*step(x,1.69);
	float wash=exp(-bar*.52)*grainy;
	glow*=1.-.62*alert;
	EMISSION=glow*occlusion+tint*(.29*exp(-lamp*6.)*grainy+ink*(.87+.61*grain.r)*(1.-runup*step(x,2.))
		+runup*(stripe*.84+hatch*.68)+wash*.75);
	if(halo_on>.5){
		float band=music_band(fract(floor(deck.y*.19)*.032)).r;
		float trace=exp(-abs(deck.y-ship.y-69.*halo_cue.x)*.085)*(1.-halo_cue.x);
		EMISSION+=city_tint()*side*(.3*band+.9*trace+.5*halo_cue.z)*(1.-alert);
	}
	EMISSION+=landing_light(vec2(deck.x+4.2,deck.y-ship.y),grain.r);
}
