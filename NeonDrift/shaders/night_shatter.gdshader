shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;
uniform float clock;
uniform vec4 beat;
uniform vec3 impact; // contact on the pane (xy) and incoming speed (z)
instance uniform vec4 anim; // seconds of flight, white window, dissolution, countdown
varying vec3 shard;
varying vec3 paper;
varying float seed;
varying float flight;
void vertex(){
	paper=VERTEX;
	vec3 p=vec3((COLOR.rg-.5)*82.,0.);
	seed=COLOR.b;
	vec2 offset=p.xy-impact.xy;
	float radius=length(offset);
	float t=clamp(anim.x-.0016*radius-.003*seed,.0,1.);
	vec3 axis=normalize(vec3(sin(313.*seed),1.-2.*seed,cos(37.*seed)));
	float turn=t*(seed-.31)*15.;
	vec3 a=VERTEX-p;
	vec3 spun=a*cos(turn)+cross(axis,a)*sin(turn)+axis*dot(axis,a)*(1.-cos(turn));
	// Shards nearest the nose travel with the craft as the opening spreads.
	vec2 outward=offset/max(.1,radius);
	float carry=1.-.8*smoothstep(4.,22.,radius);
	vec3 momentum=vec3(outward*(40.+54.*seed),-impact.z*(.7+.34*seed)*carry);
	VERTEX=p+spun+t*momentum+vec3(0.,-34.*t*t,0.);
	flight=t;
	shard=spun;
}
void fragment(){
	vec3 bary=vec3(UV,1.-UV.x-UV.y);
	vec3 edge_dist=bary/max(vec3(.001),fwidth(bary));
	float edge=1.-smoothstep(.16,1.18,min(edge_dist.x,min(edge_dist.y,edge_dist.z)));
	float d=length(paper.xy);
	float a=atan(paper.x,paper.y);
	float level=anim.y;
	float arc=smoothstep(.21,.48,cos(8.*a-.7*clock));
	float cut=abs(d-(3.8+anim.w*24.));
	float ring=exp(-cut*1.29)*(.53+arc);
	float disc=exp(-abs(d-4.)*5.);
	float pulse=.5+.5*cos(seed*51.+clock*4.6);
	float music=.45+beat.x*.68+beat.z*.49;
	vec3 base=mix(vec3(.043,.13,1.47),vec3(1.73,.012,.73),.5+.5*sin(a*3.+d*.48));
	base=mix(base,vec3(1.72,1.76,2.21),level*.87);
	vec3 face=base*(.1+.096*seed+.083*pulse)*music;
	face+=base*(edge*.83+ring*1.55+disc);
	face+=level*(.16+edge*.55)+vec3(.38,.04,.66)*pow(pulse,3.)*.28;
	vec3 shatter=mix(vec3(.03,.63,2.1),vec3(2.73,.037,.51),seed);
	face=mix(face,shatter*(.52+pulse+1.52*edge)+vec3(.81,.43,.87)*smoothstep(-1.,2.,shard.z),smoothstep(.0,.073,flight));
	ALBEDO=face;
	ALPHA=(1.-anim.z)*(1.-smoothstep(.47,.89,flight))*clamp(.64+edge*.44+ring*.4+level*.18+flight,.01,1.);
}
