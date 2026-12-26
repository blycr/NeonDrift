shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://shaders/halo.gdshaderinc"
uniform vec2 phase;
uniform float abyss;
uniform float causeway;
uniform float river;
uniform float dawn;
uniform float occult;
uniform float tide;
uniform float ruins;
uniform vec3 palette;
uniform float clock;
varying vec3 world;
void vertex(){
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec2 p = vec2(world.x,-world.z)+phase;
	vec2 uv = p/5.;
	vec2 dx = max(fwidth(uv),vec2(.00001));
	vec2 grid = abs(fract(uv+.5)-.5)/dx;
	vec2 line = (1.-smoothstep(vec2(.06),vec2(.95),grid))*(1.-smoothstep(vec2(.28),vec2(1.),dx));
	float scan = pow(max(cos(p.y*.10471976+clock*3.),0.),12.);
	float fade = exp(-length(world.xz)*mix(.008,.003,abyss));
	vec3 glow = mix(vec3(.16,.026,.48),vec3(.014,.68,.97),scan);
	glow = mix(glow,vec3(.95,.013,.39),.22+.22*cos(p.x*.1256637));
	vec3 base = mix(vec3(.095,.012,.14),vec3(.006,.002,.033),fade);
	vec2 major = abs(fract(p/25.+.5)-.5)*5./dx;
	float horizon = 1.-smoothstep(.0,1.35,min(major.x,major.y));
	vec3 col = base*(1.-abyss*.82)+(max(line.x,line.y)+.06*scan)*glow*fade*(1.-abyss*.71);
	col += abyss*horizon*vec3(.06,.76,1.07)*fade;
	if(halo_on>.5){
		float range=length(world.xz);
		float bass=exp(-abs(range-14.-halo_cue.x*70.)*.108)*(1.-halo_cue.x);
		float drop=exp(-abs(range-14.-halo_cue.w*216.)*.051)*halo_cue.z;
		col+=mix(vec3(.91,.013,.37),vec3(.12,.63,1.61),halo_hit.y)*fade*
			(.12+max(line.x,line.y))*(bass*1.13+drop*3.1)*(1.-.69*halo_cue.y);
	}
	vec3 space = col*palette.x+(col*vec3(.16,.88,1.07)+col.r*vec3(0.,.26,.41))*palette.y
		+(col*vec3(.82,.28,1.35)+col.g*vec3(.32,.0,.16))*palette.z;
	if(river>.001){
		vec3 ray=normalize(world-CAMERA_POSITION_WORLD);
		float chop=sin(p.y*.439823+clock+sin(p.x*.230383))*.61
			+sin(p.x*.335103+p.y*.733038-clock*1.31)*.39;
		float angle=atan(ray.x,-ray.z)+chop*.021;
		float bays=pow(.5+.5*cos(angle*63.+sin(angle*41.)*3.),6.);
		float strand=pow(.5+.5*sin(angle*157.+chop*3.),3.);
		vec3 lights=mix(vec3(.015,.46,1.15),vec3(1.41,.014,.48),smoothstep(-.4,.4,sin(7.*angle+1.2)));
		vec3 water=vec3(.002,.006,.024)+vec3(.012,.016,.066)*exp(ray.y*7.);
		water+=lights*(.028+bays*.64+strand*.23)*(.14+.74*smoothstep(.06,.96,chop))*exp(ray.y*2.7);
		water+=vec3(.032,.002,.11)*exp(ray.y*3.)+.42*space*exp(ray.y);
		water+=vec3(1.6,.019,.27)*exp(-abs(angle-.31)*8.)*(.15+.17*chop);
		space=mix(space,water,river);
	}
	if(causeway>.001){
		vec3 r=normalize(world-CAMERA_POSITION_WORLD);
		vec2 surf=vec2(r.x,-r.y)/max(.052,-r.z);
		float chop=.004*sin(p.y*5.84336+clock*1.23+sin(p.x*1.529))+.003*sin(p.y*2.094395-clock*1.7+p.x*.41);
		float shiver=.003*cos(p.x*2.199+p.y*3.141593+clock*.6);
		surf+=vec2(shiver,chop)*min(5.,1.+length(world)*.03);
		float rad=length(surf-vec2(0.,.193));
		float solar=length(surf-vec2(.313*2.55*(1.-occult),.193));
		float path=exp(-abs(surf.x)*5.);
		float ombre=1.-smoothstep(.24,.35,rad);
		vec3 ocean=vec3(.006,.002,.019)+vec3(.25,.011,.047)*exp(-abs(r.y)*13.);
		ocean+=vec3(1.18,.192,.037)*ombre*smoothstep(.28,.315,solar)*(.7+chop*37.);
		ocean+=vec3(1.2,.097,.022)*exp(-abs(rad-.313)*48.)*occult;
		ocean+=vec3(.73,.048,.052)*path*(1.-occult);
		float glass=abs(abs(world.x)-11.36);
		ocean+=mix(vec3(1.1,.014,.14),vec3(.02,.39,.76),.5+.5*sin(p.y*.21))*exp(-glass*.089)*(.21+shiver*26.);
		ocean+=vec3(2.,.18,.034)*ruins*exp(-abs(abs(world.x)-42.)*.04-abs(world.z+34.)*.022);
		float band=abs(surf.x+.295);
		float rays=exp(-band*8.);
		float facet=smoothstep(-.002,.005,chop+shiver*.79);
		vec3 sunrise=mix(vec3(.033,.096,.24),vec3(.61,.283,.31),exp(-abs(r.y)*6.9));
		sunrise+=vec3(.13,.142,.16)*facet;
		sunrise+=vec3(1.83,.68,.129)*rays*(.35+.65*facet);
		sunrise+=vec3(3.52,2.1,.56)*exp(-band*14.)*smoothstep(.001,.0052,chop+shiver);
		space=mix(space,mix(ocean,sunrise,dawn),causeway);
	}
	ALBEDO=space*(1.-.96*grid_loss.x+.84*grid_loss.z);
}
