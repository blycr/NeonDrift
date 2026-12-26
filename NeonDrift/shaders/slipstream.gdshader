shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec4 edges[50];
uniform float clock;
uniform float reach;
varying float side;

void vertex() {
	int pair = int(round(VERTEX.z))*2;
	int idx = pair + (VERTEX.x>0. ? 1 : 0);
	side = edges[idx].w;
	vec3 outward = normalize(edges[pair+1].xyz-edges[pair].xyz)*side;
	float spread = 0.42 + 1.65*smoothstep(0.,12.,UV.y*reach);
	VERTEX = edges[idx].xyz + outward*(UV.x-0.57)*spread;
}

// Stagger the bright tips so each filament travels independently.
float filament(float x, float along, float offset, float width, float aa) {
	float phase = fract(along+offset);
	float arc = (phase-.5)*(phase-.5);
	float d = abs(x-offset+0.18*arc);
	float taper = smoothstep(0.,.63,phase)*(1.-smoothstep(.72,.83,phase));
	return taper*(1.-smoothstep(width*.3,width+aa,d))*width/(width+.45*aa);
}

void fragment() {
	float m = UV.y*reach;
	float x = UV.x;
	float aa = max(.002,fwidth(x));
	float travel = clock*32.-m;
	float flow = travel/13.+side*.13;
	float threads = filament(x,flow,.19,.011,aa)
		+ filament(x,travel/8.+.38,.36,.016,aa)
		+ filament(x,flow+.36,.51,.029,aa)
		+ filament(x,travel/17.,.64,.014,aa)
		+ filament(x,travel/10.+side*.22,.81,.009,aa);
	float mist = exp(-9.*abs(x-.52))*(.38+.17*cos(flow*6.283+x*4.));
	vec3 hue = mix(vec3(.26,.17,1.),vec3(.015,.94,1.),smoothstep(.15,.7,x));
	float fade = smoothstep(0.,.55,m)*(1.-smoothstep(.55,1.,UV.y));
	ALBEDO = hue*mist+(hue*1.45+vec3(.18,.42,.46))*threads;
	ALPHA = fade;
}
