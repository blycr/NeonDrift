shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform float clock;
uniform float charged;
uniform float submerge;
uniform sampler2D spray : repeat_enable, filter_linear_mipmap;
varying float crest;
varying vec3 world;
void vertex(){
	float t=UV.x*.045;
	float h=UV.y;
	crest=smoothstep(.51,1.,h);
	float a=sin(t+clock+12.2*h)+.6*cos(t*2.26-clock*1.35-7.3*h);
	VERTEX.y+=a*(.66+.98*crest)+.28*sin(t*5.-clock*2.+h*37.);
	VERTEX.x+=a*1.06;
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	float s=UV.x*.0085;
	float h=UV.y;
	vec2 p=vec2(s,h);
	vec2 flow=vec2(clock*.039,-clock*.067);
	float large=texture(spray,p*.64+flow*.39).r;
	float swell=sin(s*3.+h*8.6-clock*1.5+large*6.);
	float v=h*1.52+.105*swell+.82*large;
	vec2 roil=vec2(s*.75+.3*large,v);
	vec2 a=texture(spray,roil+flow).rg;
	vec2 b=texture(spray,roil*vec2(1.75,2.13)-flow.yx).rg;
	vec2 c=texture(spray,roil*vec2(5.3,4.2)+flow*1.21).rg;
	float vapour=dot(vec3(a.x,b.y,c.x),vec3(.56,.28,.16));
	float light=sin(17.3*s+swell+large*7.+h*4.1+clock*.65);
	float focus=pow(.5+.5*light,5.);
	float foam=smoothstep(.52,.74,vapour+.19*crest+.24*smoothstep(.926,1.,h));
	float grazing=pow(max(0.,1.-abs(dot(normalize(VIEW),normalize(NORMAL)))),2.3);
	vec2 path=vec2(34.*s,44.*v)+a*5.;
	float net=abs(.49*sin(path.x+2.*a.x+clock)+.51*cos(path.y+5.*b.x-clock));
	float sun=exp(-18.*net)*(.14+.86*vapour);
	float scroll=.5+.5*sin(7.1*s-4.*clock+7.*large);
	vec3 deep=mix(vec3(.012,.019,.12),vec3(.032,.042,.167),submerge);
	vec3 sea=mix(vec3(.015,.18,.55),vec3(.018,.71,.68),a.x);
	vec3 col=mix(deep,sea,smoothstep(.25,.79,vapour)*(.44+.43*crest));
	col+=vec3(.008,.25,.38)*grazing;
	col+=vec3(.071,.57,.54)*(focus*.39+sun*.69+scroll*.17)*(.65+charged);
	col+=vec3(.49,1.25,1.36)*foam*(.24+crest*.82);
	col+=vec3(.21,.69,.92)*smoothstep(.971,1.,h)*(.75+charged*.64);
	float night=submerge*smoothstep(1920.,3420.,UV.x)*(1.-smoothstep(5360.,6250.,UV.x));
	col=mix(col,col*vec3(.44,.26,.63)+vec3(.016,.006,.04)+sun*vec3(.01,.36,.47),night);
	// The skyline shows through below the lip. Waxing reflections break up
	// along the flow field and turn cool white under a lightning strike.
	float pane=smoothstep(.14,.37,h)*(1.-smoothstep(.54,.81,h));
	float reflection=pow(.5+.5*sin(s*4.26+large*6.+.52*swell+v*.68),5.);
	float comb=pow(.5+.5*sin(s*16.+a.y*2.+4.6*v),4.);
	vec3 neon=mix(vec3(.93,.018,.252),vec3(1.2,.25,.061),smoothstep(.34,.68,large));
	col+=neon*(.22+.76*pane)*reflection*(.16+.37*comb+.53*sun);
	col+=mix(vec3(.291,.041,.62),vec3(.031,.48,.67),charged)*(.13+crest*.48)*(.19+foam);
	float dist=length(VERTEX);
	float keep=1.-smoothstep(370.,896.,dist);
	ALBEDO=mix(col,mix(vec3(.028,.084,.231),vec3(.016,.018,.118),night),smoothstep(45.,588.,dist)*.75);
	ALPHA=keep*clamp(.57-.31*pane+.25*foam+.23*crest+.08*grazing+.065*charged,.21,1.);
}
