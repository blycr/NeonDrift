shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D surface_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float throttle = 0.;
uniform float pulse = 0.;
uniform float impact = 0.;
uniform float bore;
uniform float rain;
uniform vec3 palette = vec3(1,0,0);
uniform vec3 sun_axis = vec3(0.,.2,-1.);
uniform vec3 forward_axis = vec3(0,0,-1);
uniform float mint;
uniform float station;
uniform bool hero = false;
uniform bool full = true;
varying vec3 local;
varying vec3 world;
void vertex(){
	local=VERTEX;
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
float line(float t,float size){
	return (1.-smoothstep(size,size+max(fwidth(t),.001),abs(t)));
}
void fragment(){
	vec3 n=normalize(NORMAL);
	if(dot(n,VIEW)<0.) n=-n;
	float k=round(COLOR.a*3.);
	vec3 paint=pow(COLOR.rgb,vec3(2.2));
	bool glass=k>2.5;
	bool trim=k>.5 && !glass;
	bool carbon=paint.b<.061;
	float bright=smoothstep(.22,.7,paint.r);
	float livery=1.-smoothstep(.045,.19,paint.g);
	vec3 eye=normalize(CAMERA_POSITION_WORLD-world);
	vec3 wn=normalize(mat3(INV_VIEW_MATRIX)*n);
	float fresnel=pow(1.-clamp(dot(eye,wn),0.,1.),3.);
	vec3 r=reflect(-eye,wn);
	float joint=0.;
	float thread=0.;
	float rim=0.;
	float glaze=1.;
	float detail=1.-smoothstep(10.,39.,length(CAMERA_POSITION_WORLD-world));
	if(full && detail>.0 && !trim) {
		vec2 panel=vec2(abs(local.x)+local.y*.225,local.z+local.y*.39);
		vec3 fleck=texture(surface_map,panel*.46).rgb;
		paint*=1.+detail*dot(fleck-vec3(.42,.57,.5),vec3(.25,.12,.18));
		vec2 across=panel+vec2(panel.y*.18,panel.x*.31);
		vec2 cell = abs(fract(across*vec2(1.98,1.17))-.5)/vec2(1.98,1.17);
		float gap=min(cell.x,cell.y);
		float pixel=max(fwidth(gap),.0004);
		float mask = (hero?1.:.7)*detail*(glass?.0:1.);
		joint=(1.-smoothstep(.002,.003+pixel,gap))*mask;
		rim=line(gap-.008,.0023)*mask;
		float plate=step(cell.x,cell.y);
		float bevel=(line(gap-.005,.0038)*.22)*mask;
		float twist=sign(fract(mix(across.y*1.17,across.x*1.98,plate))-.5);
		vec2 weave=vec2(panel.x+panel.y,panel.y-panel.x)*245.;
		thread=sin(weave.x)*sin(weave.y)*detail*(1.-smoothstep(1.4,4.,fwidth(weave.x)));
		float seed=sin(panel.y*220.+sin(panel.x*454.)*2.);
		glaze+=.027*seed*detail;
		n=normalize(n+vec3(mix(.6,1.,plate),twist,0.)*bevel+vec3(.006,-.004,.001)*(thread+seed)*detail);
		wn=normalize(mat3(INV_VIEW_MATRIX)*n);
		r=reflect(-eye,wn);
	}
	NORMAL=n;
	vec3 sky_tint=vec3(1.,.26,.097)*palette.x+vec3(.11,.7,1.)*palette.y+vec3(.98,.065,.65)*palette.z;
	vec3 blue=vec3(.004,.86,1.42);
	vec3 red=vec3(1.29,.012,.29);
	vec3 dark=vec3(.005,.004,.018);
	// A soft reflected horizon and two thin strips extending past the screen.
	float horizon=exp(-abs(r.y-.083)*10.);
	float key=pow(clamp(dot(r,sun_axis),0.,1.),26.);
	float streak=exp(-abs(r.y-.13)*72.);
	float gleam=pow(clamp(dot(r,normalize(vec3(.21,.94,-.57))),0.,1.),9.);
	vec3 env=mix(vec3(.018,.005,.048),vec3(.12,.20,.38),smoothstep(.0,.84,r.y));
	env+=sky_tint*(.42*horizon+.58*streak+2.7*key)*(1.-bore)*(1.-rain*.83);
	env+=vec3(.38,.43,.58)*gleam;
	env+=mix(red,blue,smoothstep(-.5,.5,r.x))*(.08+.87*exp(-abs(r.y+.14)*18.))*(1.-abs(r.z)*.78);
	float along=station+dot(world,forward_axis);
	float sky_z=along+dot(r,forward_axis)*clamp((8.9-world.y)/max(.20,r.y),0.,19.);
	float y=mod(along-.9+3.125,50.);
	float z=mod(sky_z-.9+3.125,50.);
	float beam=abs(mod(y,6.25)-3.125);
	float rib=abs(mod(z,6.25)-3.125);
	vec3 lamp=mix(red,blue,step(1.,mod(floor(y/6.25),3.)));
	vec3 wall=mix(red,blue,step(1.,mod(floor(z/6.25),3.)));
	env+=bore*wall*(1.51*exp(-rib*5.1)+.35*exp(-rib*.89))*smoothstep(.1,.75,r.y);
	env+=rain*(red*.36+blue*.21)*(.21+max(0.,sin(r.x*33.+sin(sky_z*.19))));
	env=mix(env,vec3(.05,1.95,1.03),mint*.75);
	vec3 shell=paint;
	if(carbon) shell=mix(vec3(.034,.024,.062),vec3(.070,.048,.102),.5+thread*.47);
	shell=mix(shell,vec3(.015,.042,.084),float(glass));
	shell*=glaze*(1.-.89*joint)*.88;
	float hard=glass?.96:(carbon?.54:.37+(.22*livery));
	ALBEDO=trim?dark:shell;
	METALLIC=trim?.2:(glass?.41:hard);
	ROUGHNESS=trim?.27:(glass?.112:(carbon?.34+thread*.065:.235-.066*bright+.26*joint));
	SPECULAR=glass?.79:.52;
	CLEARCOAT=trim?.0:(carbon?.34:.94);
	CLEARCOAT_ROUGHNESS=glass?.072:.174;
	vec3 bounce=env*(glass?.33:(.045+.32*fresnel+.074*hard))*(1.-joint*.78);
	bounce+=rim*vec3(.09,.10,.14)+vec3(.005,.002,.012);
	// Narrow moving irradiance band on the body below each physical arch.
	bounce+=bore*lamp*exp(-beam*1.85)*max(.05,wn.y)*(.21+.54*bright);
	bounce+=sky_tint*fresnel*(.4+max(0.,dot(wn,sun_axis)))*(1.-bore)*(1.-rain);
	if(hero){
		bounce+=blue*(max(0.,-wn.y)*.34+.038)*(1.-smoothstep(-.26,.15,local.y));
		bounce+=red*exp(-abs(local.z-2.36)*5.3)*(.125+throttle*.125);
		bounce+=vec3(.074,.145,.24)*bright*max(0.,wn.y)*.48;
		if(glass) bounce+=vec3(.04,.19,.23)*pow(1.-abs(wn.x),4.);
	}
	if(trim){
		float e=k==2.?2.1+throttle*4.1+pulse:2.72;
		bounce=paint*e;
		if(hero && k==2.) bounce+=vec3(.36,.045,.057)*max(throttle,.3);
	}
	EMISSION=bounce+vec3(2.,.28,.10)*impact;
}
