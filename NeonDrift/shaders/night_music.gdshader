shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
#include "res://shaders/halo.gdshaderinc"
uniform float clock;
uniform float rebuilt;
uniform float sparkle;
varying float height;
varying float key;
varying float channel;
varying float music;
varying vec3 axis;
void vertex(){
	key=COLOR.r;
	channel=round(COLOR.a*3.);
	vec4 fft=music_band(clamp(key,.0,1.));
	music=halo_on>.5?fft.g*.42+fft.a*.34+fft.r*.44:.29;
	float strength=music*(.29+rebuilt*1.16)+sparkle*.47;
	axis=NORMAL;
	float t=clock*.74+key*23.;
	VERTEX.y*=.23+strength*1.87;
	VERTEX.y+=6.*(sin(t)-.44)*smoothstep(.56,.95,key);
	height=VERTEX.y;
}
void fragment(){
	float depth=length(VERTEX);
	float f=mod(height,1.43);
	float bar=smoothstep(.066,.22,f)*(1.-smoothstep(.83,1.39,f));
	float over=smoothstep(9.,44.,height);
	float rim=pow(1.-abs(dot(normalize(VIEW),normalize(NORMAL))),2.);
	vec3 low=mix(vec3(.11,.003,.56),vec3(.019,.27,1.19),key);
	vec3 hi=mix(vec3(1.17,.012,.49),vec3(1.82,.42,.094),key);
	vec3 c=mix(low,hi,over);
	float power=(.112+.73*rebuilt+.83*sparkle)*(.34+music+.38*halo_hit.x);
	float cap=smoothstep(.72,1.,axis.y);
	vec3 surface=c*(.14+.54*rim+bar*(.36+power*.41)+cap)*power;
	if(channel>.5) surface=c*(.61+power*1.83);
	if(channel>1.5) surface=mix(c,vec3(1.,.89,.85),.53)*(1.2+sparkle*.71);
	surface=mix(surface,vec3(.026,.003,.091),smoothstep(113.,850.,depth)*.84);
	ALBEDO=surface;
}
