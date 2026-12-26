shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled, shadows_disabled;
instance uniform vec4 anim;
varying float shine;
varying vec3 ink;

vec3 burst(vec3 v,float t){
	float r=1.-exp(-2.85*t);
	return v*r-vec3(0.,t*t*.43,0.);
}
void vertex(){
	// VERTEX stores the launch velocity of a piece of burning magnesium.
	float seed=fract(VERTEX.x*121.83+VERTEX.z*27.6);
	float time=anim.x-seed*.066;
	float life=anim.y;
	float t=clamp(time,0.,life);
	float along=UV.y;
	float tau=max(0.,t-along*(.044+seed*.142));
	vec3 v=VERTEX;
	vec3 p=burst(v,tau);
	vec3 tangent=burst(v,tau+.02)-p;
	vec3 facing=normalize((inverse(MODELVIEW_MATRIX)*vec4(0.,0.,0.,1.)).xyz-p);
	vec3 edge=normalize(cross(tangent,facing)+vec3(.00001));
	float weight=(.006+.0091*seed)*anim.z*(1.-.89*along);
	VERTEX=p+edge*(UV.x*2.-1.)*weight;
	shine=smoothstep(0.,.043,time)*(1.-smoothstep(.37+seed*.22,life,time));
	shine*=(.52+.48*cos(seed*210.+time*(11.+34.*seed)))*(1.-along*along);
	shine+=smoothstep(.0,.028,time)*(1.-smoothstep(.038,.17,time))*.18;
	ink=pow(COLOR.rgb,vec3(2.2));
}
void fragment(){
	float sides=1.-abs(UV.x*2.-1.);
	float head=pow(1.-UV.y,9.);
	vec3 hue=mix(ink,ink.bgr,anim.w);
	ALBEDO=mix(hue,vec3(1.,.96,.71),head*.33)*(.95+head*8.)*sides*shine;
	ALPHA=clamp(shine*4.,0.,1.);
}
