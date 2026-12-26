// Local meshes run from +25 to -25. Every cross section shares the exact
// doubles-to-local conversion published by Track, including at a chunk seam.
uniform vec4 ribbon[1443];
uniform vec4 joints[481];
instance uniform float span_start;
instance uniform vec2 deck_route;
uniform float half_road;
uniform float flare;
float deck_width(float width) {
	return mix(width,half_road,deck_route.y);
}
vec3 on_road(vec3 p) {
	float u = clamp((span_start+25.-p.z)*.4,0.,480.);
	int i = min(479,int(floor(u)));
	float f = u-float(i);
	i *= 3;
	vec3 center = mix(ribbon[i].xyz,ribbon[i+3].xyz,f);
	vec3 right = mix(ribbon[i+1].xyz,ribbon[i+4].xyz,f);
	vec3 up = mix(ribbon[i+2].xyz,ribbon[i+5].xyz,f);
	float width=deck_width(mix(ribbon[i+1].w,ribbon[i+4].w,f));
	float climb=mix(ribbon[i+2].w,ribbon[i+5].w,f)*deck_route.x;
	// Translate the whole rail extrusion, preserving its physical thickness.
	p.x+=clamp(p.x/(half_road-.6),-1.,1.)*(width-half_road);
	p.x+=deck_route.x*half_road*2.+climb*flare;
	if(deck_route.x!=0.){
		vec4 joint=mix(joints[i/3],joints[i/3+1],f);
		p.xy+=deck_route.x<0.?joint.xy:joint.zw;
	}
	return center + right*p.x + up*(p.y-climb);
}
