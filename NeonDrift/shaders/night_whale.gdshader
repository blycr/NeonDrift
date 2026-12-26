shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform float clock;
uniform sampler2D clouds : repeat_enable,filter_linear_mipmap;
uniform vec4 music;
instance uniform vec4 anim;
varying vec3 skin;
varying vec3 side;
void vertex(){
	skin=VERTEX;
	side=NORMAL;
	float a=clock*1.68+anim.x;
	float w=abs(skin.x);
	float tail=smoothstep(-9.,64.,skin.z);
	float twist=smoothstep(10.,52.,w)*(1.-smoothstep(31.,45.,skin.z));
	float swing=sin(a-skin.z*.046);
	// Flippers sweep slowly from the shoulder; they do not flap like wings.
	VERTEX.y+=swing*(1.9+tail*11.)+twist*(4.6*sin(a-.05*w)+1.2);
	VERTEX.x+=cos(a*.63-skin.z*.063)*tail*3.;
	VERTEX.z+=twist*(.5-1.4*cos(a-.05*w));
	VERTEX.y+=sin(skin.x*.065+a)*.86;
	NORMAL.yz=mat2(vec2(1.,-.24*tail*swing),vec2(.24*tail*swing,1.))*NORMAL.yz;
}
void fragment(){
	float channel=round(COLOR.a*3.);
	float d=length(VERTEX);
	float edge=pow(max(0.,1.-abs(dot(normalize(NORMAL),normalize(VIEW)))),2.36);
	vec3 q=vec3(abs(skin.x),skin.yz);
	vec3 base=pow(COLOR.rgb,vec3(2.2));
	float phase=clock*1.3+q.z*.18+anim.x;
	float breathe=.5+.5*cos(phase);
	vec3 light=mix(vec3(.026,1.41,1.64),vec3(1.72,.73,.155),anim.y);
	vec3 c;
	if(channel<.5){
		vec2 uv=vec2(q.x+q.y*1.08,q.z);
		float noise=texture(clouds,uv*.012).r;
		float stars=texture(clouds,uv*.094).r;
		float belly=1.-smoothstep(-3.,3.,q.y+.094*q.z);
		c=mix(vec3(.01,.004,.055),vec3(.008,.074,.299),noise*.68+breathe*.16);
		c+=base*(.145+.25*noise);
		float crease=pow(abs(cos((q.x-q.y*.29+q.z*.06)*1.12)),14.);
		float gill=1.-smoothstep(-44.,-16.,q.z);
		c=mix(c,vec3(.075,.13,.37)+vec3(.15,.103,.126)*gill,belly*.68);
		c*=1.-crease*belly*gill*.55;
		c+=light*smoothstep(.71,.85,stars)*(.46+1.25*breathe);
		c+=light*(.07+.27*breathe)*smoothstep(.59,.71,noise);
		c+=vec3(.074,.049,.13)*max(side.y,.0);
		c+=light*edge*(.4+.23*breathe);
		if(UV.x>2.){
			vec2 step_uv=max(fwidth(UV),vec2(.0001));
			vec2 trace=abs(fract(UV+.5)-.5);
			vec2 ink=(1.-smoothstep(vec2(.0),vec2(.016)+step_uv*1.08,trace))*(1.-smoothstep(vec2(.11),vec2(.6),step_uv));
			float pulse=pow(.5+.5*cos(skin.z*.099-clock*2.36+anim.x),7.);
			vec3 rim=mix(vec3(.043,.91,1.33),vec3(1.62,.135,.537),smoothstep(-4.,10.,skin.y+skin.z*.074));
			c+=rim*max(ink.x,ink.y)*(.26+.38*pulse+.18*music.x);
			c+=rim*ink.x*ink.y*.34;
			c+=vec3(.53,.044,.135)*smoothstep(1.,11.,skin.y)*(.29+.62*edge);
		}
	}else if(channel<1.5){
		c=base*(1.7+breathe+.7*music.x);
		c+=light*.22;
	}else if(channel<2.5){
		c=vec3(.002,.009,.023)+base*.069+edge*.33*light;
	}else{
		c=mix(light,vec3(1.92,.115,.493),.62*smoothstep(15.,51.,q.x))*(.59+1.18*breathe)+base*.77;
	}
	c=mix(c,vec3(.225,.16,.49),smoothstep(118.,850.,d)*.79);
	ALBEDO=c;
}
