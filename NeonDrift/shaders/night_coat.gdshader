shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform sampler2D plating : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D windows : repeat_enable,filter_linear_mipmap;
uniform vec4 beat;
uniform vec4 showtime;
uniform vec3 colour;
uniform vec3 mist;
varying vec3 world;
varying vec3 local_pos;
varying vec3 side;
varying vec3 nrml;
instance uniform vec4 anim;
void vertex(){
	local_pos=VERTEX;
	side=NORMAL;
	nrml=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
float rand(vec2 v){
	vec3 j=fract(v.xyy*vec3(.1267,.1131,.1099));
	j+=dot(j,j.zxy+31.21);
	return fract((j.x+j.z)*j.y);
}
void fragment(){
	float d=length(VERTEX);
	vec3 n=normalize(nrml);
	vec3 base=pow(max(COLOR.rgb,vec3(.01)),vec3(2.12));
	vec3 cam=normalize(world-CAMERA_POSITION_WORLD);
	float glow=showtime.z;
	float clock=showtime.x;
	float b=beat.x*.41+beat.y*.39;
	float kind=round(COLOR.a*3.);
	vec2 grid=abs(side.y)>.58?local_pos.xz:vec2(abs(side.x)>.58?local_pos.z:local_pos.x,local_pos.y);
	float turn=abs(dot(cam,n));
	float rim=pow(1.-turn,3.);
	float f=sin(dot(world,vec3(.04,.083,.031))+clock*3.)*.5+.5;
	vec3 c;
	if(kind<.5){
		vec3 metal=texture(plating,grid*.053).rgb;
		float light=max(.04,dot(n,normalize(vec3(.55,.86,.32))));
		vec2 cell=grid*.18;
		vec2 seams=abs(fract(cell)-.5);
		float edge=max(seams.x,seams.y);
		float panel=rand(floor(cell));
		float factor=(.71+metal.r*.57+metal.g*.27)*(.69+.41*panel);
		c=base*factor*(.26+light*.86);
		c+=colour*(.012+.061*rim+.069*metal.b)*(.21+.79*f);
		c+=vec3(.093,.097,.153)*rim;
		c*=1.-.34*smoothstep(.485,.499,edge);
		c+=base*pow(turn,12.)*.41;
	}else if(kind<1.5){
		c=base*(1.73+b+glow*.78+f*.26);
		if(anim.w>.5) c*=.4+2.8*anim.z;
	}else if(kind<2.5){
		vec2 id=grid*vec2(.44,.31)+base.rg*14.;
		vec2 borders=abs(fract(id)-.5);
		vec3 glass=texture(windows,id*vec2(.125,.0625)).rgb;
		float floor_lamp=rand(vec2(floor(id.y*.4),base.b));
		float panes=(1.-smoothstep(.32,.47,borders.x))*(1.-smoothstep(.26,.39,borders.y));
		float room=rand(floor(id)+.23*base.rg);
		float shine=.5+.5*cos(turn*5.+base.b*2.73);
		c=vec3(.014,.006,.047)+base*(.091*shine+glass.r*.135);
		c+=(.054+glass.b+.19*shine)*panes*smoothstep(.31,.86,room)*(.12+.91*floor_lamp)*base*(1.5+2.*glow);
		c+=colour*(.032+pow(shine,6.)*.13)*(.65+glow*.59);
		if(abs(side.y)>.73) c*=.46;
	}else{
		float sweep=pow(.5+.5*cos(local_pos.y*.47+clock*3.1+local_pos.x*.113),6.);
		float wave=smoothstep(.25,.29,fract(local_pos.y*.84));
		c=base*(.21+b*.63+sweep+glow*.71)*(.7+.3*wave);
		c+=base*(.065+.44*rim);
	}
	if(abs(showtime.w-4.)<.1){
		c*=.28+.72*glow+.26*beat.w;
		if(kind>2.5) c+=colour*beat.x*beat.x*.21;
	}
	float fade=smoothstep(54.,1060.,d);
	c=mix(c,mist,.68*fade);
	c+=mist*.18*exp(-abs(world.y)*.046);
	ALBEDO=c;
}
