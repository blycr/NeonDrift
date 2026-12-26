shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
// Asteroids: smooth normals, one key light, grain and a sky-tinted rim.
uniform sampler2D grains : repeat_enable,filter_linear_mipmap;
uniform vec3 colour;
uniform vec3 mist;
varying vec3 local_pos;
varying vec3 nrml;
varying vec3 world;
void vertex(){
	local_pos=VERTEX;
	nrml=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec3 n=normalize(nrml);
	vec3 base=pow(max(COLOR.rgb,vec3(.01)),vec3(2.12));
	float d=length(VERTEX);
	if(COLOR.a>.2){
		ALBEDO=mix(base*2.4,mist,.6*smoothstep(54.,1060.,d));
	}else{
		vec3 w=abs(normalize(local_pos+vec3(.0001)));
		w/=w.x+w.y+w.z;
		vec3 q=local_pos*1.9;
		float g=texture(grains,q.yz).r*w.x+texture(grains,q.xz).r*w.y+texture(grains,q.xy).r*w.z;
		vec3 k=local_pos*7.3;
		float fine=texture(grains,k.yz).r*w.x+texture(grains,k.xz).r*w.y+texture(grains,k.xy).r*w.z;
		vec3 cam=normalize(world-CAMERA_POSITION_WORLD);
		float turn=abs(dot(cam,n));
		float rim=pow(1.-turn,3.);
		vec3 sun=normalize(vec3(.55,.86,.32));
		float key=max(0.,dot(n,sun));
		float wrap=.5+.5*dot(n,sun);
		vec3 c=base*(.55+.9*g)*(.85+.35*fine)*(.1+key*1.12+wrap*.16);
		c+=colour*(.018+.2*rim);
		c+=vec3(.04,.045,.08)*rim;
		c=mix(c,mist,.68*smoothstep(54.,1060.,d));
		ALBEDO=c;
	}
}
