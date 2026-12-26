shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float clock;
uniform float flare;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
	float f=abs(dot(VIEW,NORMAL));
	float a=atan(local.y,local.x);
	float t=clock*3.;
	float swirl=sin(a*9.+t+f*22.)*.23+.41*sin(a*4.+f*28.-t)+.07*sin(a*47.-f*101.);
	vec3 c=vec3(1.71,.009,.037)+vec3(.96,.268,.06)*(swirl+.5);
	c+=vec3(1.7,.43,.072)*pow(f,7.)+vec3(1.7,.045,.67)*pow(1.-f,3.);
	ALBEDO=c*(1.+flare*1.8)+vec3(.3,4.,5.)*flare;
}
