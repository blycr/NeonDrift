shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform float clock;
uniform float travel;
uniform float speed;
uniform float density;
uniform float lightning;
varying float power;
void vertex(){
	vec3 seed=VERTEX;
	vec3 p=seed;
	p.y=mod(seed.y-clock*(29.+seed.x*.15),24.)-2.;
	p.z=mod(seed.z+travel,65.)-58.;
	p.x+=1.15*sin(seed.y*7.+p.y*.24);
	float edges=smoothstep(3.8,11.,abs(p.x));
	float lit=exp(-abs(abs(p.x)-11.3)*.29-abs(mod(p.z-travel,25.)-12.5)*.29);
	float far=smoothstep(1.,12.,-p.z);
	power=(.08+.25*fract(seed.y*6.1))*density*smoothstep(.16,1.8,p.y);
	power*=.081+edges*.62+lit*2.24+far*.21;
	power*=.12+.88*smoothstep(-1.,6.,-p.z);
	VERTEX=p+vec3((UV.x-.5)*(.016+.016*edges)+.097*UV.y,-UV.y*(.41+speed*.54),UV.y*(.11+speed*1.37));
}
void fragment(){
	ALBEDO=vec3(.36,.69,.94)*(1.+lightning*.68);
	ALPHA=power*(.38+.56*UV.y);
}
