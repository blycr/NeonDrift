shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;
uniform float throttle;
uniform float rudder;
uniform float bank;
uniform float mach;
uniform float flow;
uniform float sprint;
uniform float burst;
uniform float launch;
uniform float pulse;
#include "res://shaders/jet_path.gdshaderinc"
uniform float clock;
varying float layer;
void vertex(){
	layer=round(COLOR.r*3.);
	float x=(round(COLOR.g*2.)-1.)*1.215;
	float t=UV.y;
	float lobe=sin(19.*t-clock*22.+layer*.9)*.064+.053*cos(UV.x*37.699+clock*13.);
	float neck=1.-max(mach,.9*sprint)*(layer>2.?.22:.12)*smoothstep(.045,.24,t);
	VERTEX.xy=vec2(x,.024)+(VERTEX.xy-vec2(x,.024))*(.78+lobe)*neck*pow(max(.007,1.-t),.54);
	VERTEX.z=2.416+t*(.42+max(0.,-rudder*x)*1.08+throttle*(2.68+.44*min(2.,layer))+.1*pulse+.84*burst+.75*mach+1.1*launch+.39*flow+1.65*sprint);
	VERTEX.xy+=jet_offset(VERTEX.z,t,.82);
	VERTEX.x+=t*t*.039*sin(12.*t+clock*19.);
	VERTEX.y+=.044*t*sin(23.*t+clock*12.);
}
void fragment(){
	float t=UV.y;
	float a=UV.x*6.283185;
	float waves=sin(32.*t-clock*31.+sin(a*4.+clock*6.))*sin(a*9.-t*18.+clock*4.);
	float k=.68+.22*waves+.15*cos(21.*t-clock*8.);
	float diamonds=pow(.5+.5*cos(t*34.+waves*.27),3.);
	float power=(.26+.72*throttle)*(.93+.09*pulse);
	vec3 core=mix(vec3(3.9,.59,1.21),vec3(1.92,3.05,4.04),burst);
	vec3 sheath=mix(vec3(1.86,.009,.407),vec3(.016,1.27,2.5),burst);
	vec3 charge=mix(vec3(.02,.84,2.9),vec3(1.3,.035,2.9),smoothstep(1.,2.,bank));
	charge=mix(charge,vec3(3.,.89,.035),smoothstep(2.,3.,bank));
	sheath=mix(sheath,charge,smoothstep(0.,1.,bank));
	core=mix(core,mix(charge,vec3(3.),.55),smoothstep(0.,1.,bank));
	core=mix(core,vec3(3.7,4.,4.4),max(mach,sprint)*.67);
	sheath=mix(sheath,vec3(.012,1.58,2.9),sprint*.75);
	sheath=mix(sheath,vec3(2.45,.69,.044),flow);
	core=mix(core,vec3(3.8,2.77,1.06),flow);
	float hot=(layer>2.?.98:(.85-.62*layer)*(.46+.54*diamonds)*(.67+.37*k));
	// Keep the bright core inside a lower-energy coloured plume. Avoid
	// overlapping white cylinders hiding the engine bells in overdrive.
	float skin=layer>2.?1.:.48;
	hot*=mix(1.,skin,max(mach,.58*sprint));
	ALBEDO=mix(sheath,core,hot)*(.79+.72*diamonds)*mix(1.,.56+.18*skin,max(mach,.46*sprint));
	ALPHA=power*(.46+.62*k)*(.12+.88*smoothstep(.02,.30,t))*(1.-smoothstep(.20,1.,t))*(FRONT_FACING?.64:.45);
}
