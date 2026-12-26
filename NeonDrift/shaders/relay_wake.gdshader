shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;
uniform vec3 centers[17];
uniform vec3 spans[17];
uniform float reach;
uniform float clock;
instance uniform vec4 anim;
varying float along;
varying float spark;
varying float side;
varying vec3 radial;

void vertex(){
	side=sign(VERTEX.x);
	spark=step(.1,COLOR.a);
	float t=UV.y;
	if(spark>.5){
		// Keep each particle's phase continuous as the gap changes.
		t=fract(COLOR.r+clock*(.96+COLOR.g*.91));
		t=min(1.,t+UV.y*(.44+COLOR.b*1.36)/reach);
	}
	along=t;
	float m=t*reach;
	float k=t*16.;
	int i=min(15,int(k));
	vec3 center=mix(centers[i],centers[i+1],k-float(i));
	vec3 right=normalize(mix(spans[i],spans[i+1],k-float(i)));
	vec3 fwd=normalize(centers[i]-centers[i+1]);
	vec3 up=normalize(cross(right,fwd));
	float spread=1.-exp(-m*.145);
	float roll=.5*m-clock*5.1+side;
	float a=6.283185*(spark>.5?COLOR.b:UV.x)+roll*.46;
	float r=.14+spread*(.66+.13*sin(m*.77-clock*7.+side));
	float lateral=.595+spread*(2.17+.21*sin(roll*.67));
	float lift=.1*spread*sin(roll);
	if(spark>.5){
		r*=.55+COLOR.g*1.17;
		lateral+=(UV.x-.5)*(.026+COLOR.g*.048);
	}
	VERTEX=center+right*side*(lateral+r*cos(a))+up*(lift+r*.74*sin(a));
	radial=mat3(MODELVIEW_MATRIX)*(right*side*cos(a)+up*1.35*sin(a));
}

void fragment(){
	float m=along*reach;
	float travel=m-clock*29.;
	float fade=anim.a*smoothstep(.18,1.4,m)*(1.-smoothstep(.47,1.,along));
	vec3 hue=mix(anim.rgb,vec3(.61,.83,1.),.13);
	if(spark>.5){
		ALBEDO=mix(hue,vec3(1.),.52)*2.35;
		ALPHA=fade*(1.-UV.y);
	}else{
		float phase=UV.x*6.283185;
		float wave=sin(phase*3.+travel*.72+side)+.6*sin(phase*7.-m*.58+clock*9.);
		float swirl=.5+.5*cos(phase*5.+wave*.74);
		float curl=pow(swirl,12.)*pow(.5+.5*sin(phase*2.+travel*.61),2.);
		float mist=.5+.5*sin(phase*4.+wave+travel*.33);
		ALBEDO=hue*(.64+.42*mist)+vec3(.28,.36,.39)*curl;
		float soft=smoothstep(.0,.24,abs(dot(normalize(radial),VIEW)));
		ALPHA=fade*(.023+.067*mist+.48*curl)*soft;
	}
}
