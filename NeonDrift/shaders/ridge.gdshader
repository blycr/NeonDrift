shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://shaders/halo.gdshaderinc"
varying float harmony;
uniform float layer;
uniform vec3 palette;
varying vec3 pos;
void vertex(){
	harmony=0.;
	if(halo_on>.5){
		float depth=max(1.,-VERTEX.z);
		float pan=abs(VERTEX.x)/depth;
		harmony=music_band(fract(.05+.68*pan+.26*layer)).g;
		float mount=smoothstep(.18,.43,pan)*smoothstep(.001,.134,VERTEX.y/depth);
		VERTEX.y+=mount*depth*(.112*harmony+.023*halo_hit.y+.042*halo_cue.z-.049*halo_cue.y);
	}
	pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec3 edge = vec3(UV, 1.-UV.x-UV.y);
	vec3 lines = 1.0 - smoothstep(vec3(0),max(fwidth(edge),vec3(.00001))*.9,edge);
	float wire = max(max(lines.x,lines.y),lines.z);
	vec3 n=normalize(cross(dFdx(pos),dFdy(pos)));
	if(n.z<0.) n=-n;
	float y=max(0.,pos.y/max(-pos.z,1.));
	float ice=exp(-abs(pos.x/pos.z)*4.8);
	float sunward=clamp(dot(n,normalize(vec3(-pos.x*.002,.66,-.76))),0.,1.);
	float side=abs(n.x);
	float contours=pos.y/11.7;
	float topo=1.-smoothstep(.025,.033+fwidth(contours),abs(fract(contours)-.5));
	float haze=exp(-y*21.)*(.78+.22*sin(pos.x*.026+y*34.));
	float ridge=1.-smoothstep(.0,.007,COLOR.g+min(UV.y,UV.x)*.09);
	float silhouette=clamp((1.-abs(n.z))*.55+ridge*.35,0.,1.);
	vec3 rock=vec3(.008,.004,.03)+vec3(.077,.012,.104)*(n.y*.36+COLOR.r*.25+sunward*.51+.16*side);
	vec3 tint=mix(vec3(.094,.198,.56),vec3(.64,.033,.42),layer);
	tint=mix(tint,vec3(.94,.084,.29),.39*ice);
	vec3 fill=rock+vec3(1.,.212,.14)*silhouette*ice*(.14+.49*sunward);
	vec3 mist=vec3(.204,.024,.28)+vec3(.61,.072,.093)*ice;
	float visibility=clamp(haze*.54+layer*.368,0.,.81);
	vec3 col=mix(fill,mist,visibility);
	col+=tint*(wire*.28+topo*.094)*(.88-layer*.34);
	if(halo_on>.5){
		float h=smoothstep(.015,.22,y);
		float veil=1.-.74*halo_cue.y;
		float peak=exp(-abs(COLOR.g)*8.);
		vec3 hue=mix(vec3(.062,.34,1.18),vec3(1.31,.036,.44),layer);
		float sweep=exp(-abs(abs(pos.x/pos.z)-1.96*halo_cue.w)*8.)*halo_cue.z;
		col+=hue*h*veil*(.18+.78*harmony+halo_hit.y*.25+sweep*3.)*(wire*.53+topo*.134+peak*.174+.017);
	}
	ALBEDO = col*palette.x+(col*vec3(.08,.61,.91)+col.r*vec3(.0,.14,.37))*palette.y
		+(col*vec3(.7,.36,1.3)+col.b*vec3(.16,0.,0.))*palette.z;
	ALBEDO*=1.-.94*grid_loss.x+grid_loss.z*.77;
}
