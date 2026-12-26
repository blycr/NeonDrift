// Sky anchored to the actual view ray, including the back of the loop.
// x is the 1-based course. y is distance since the last district.
uniform vec4 night_sky;
uniform sampler2D night_clouds : repeat_enable,filter_linear_mipmap;

float night_band(float a,float w){
	return exp(-abs(a)*w);
}
vec3 night_stars(vec3 r){
	vec3 a=abs(r);
	vec2 p=(a.y>max(a.x,a.z)?r.xz:(a.x>a.z?r.zy:r.xy))/max(a.x,max(a.y,a.z));
	return vec3(.68,.8,1.25)*(stars(p,41.)*1.26+stars(p*1.76+4.,35.)*.51);
}
float night_mist(vec2 uv){
	float n=texture(night_clouds,uv).r;
	n+=.5*texture(night_clouds,uv*2.3+.127).g;
	n+=.25*texture(night_clouds,uv*5.43+vec2(.127,.32)).r;
	return n*.57;
}

// Sample the music that was audible a few frames ago. At an edit both
// decks contribute with the same gains as the live spectrum in halo.gd.
vec4 solar_history(float u,float delay){
	float column=(2.5+127.*clamp(u,0.,1.))/130.;
	vec2 rows=max(halo_rows.xy-vec2(delay/max(halo_duration,.001)),vec2(0.));
	vec4 value=textureLod(halo_map,vec2(column,rows.x),0.);
	if(halo_rows.z>0.) value=mix(value,textureLod(halo_map,vec2(column,rows.y),0.),halo_rows.z);
	return value;
}

// Fractional coverage of the fine gaps matters more at driving distance.
float solar_bar(float lane,float width,float aa){
	return 1.-smoothstep(width-aa,width+aa,abs(fract(lane)-.5));
}
float solar_window(float x,float lo,float hi,float aa){
	return smoothstep(lo-aa,lo+aa,x)*(1.-smoothstep(hi-aa,hi+aa,x));
}
float solar_line(float x,float px){
	return (1.-smoothstep(.003,.009+px,abs(x)))+.24*exp(-abs(x)*45.);
}

// A shallow glass prism. Keep the edges straight in the sun's frame,
// even when the racing camera rolls. Its three faces carry separate banks.
vec3 glass_faces(vec2 p){
	return vec3(-p.y,.8660254*p.x+.5*p.y,-.8660254*p.x+.5*p.y);
}
float glass_max(vec3 v){
	return max(v.x,max(v.y,v.z));
}
vec3 solar_prism(vec3 sky,vec2 q,float d,float px){
	if(d<=.99 || d>=2.74) return sky;
	float kick=halo_hit.x;
	float bass=halo_hit.y;
	float snap=halo_hit.z;
	float hat=halo_hit.w;
	float beat=halo_cue.x;
	float drop=halo_cue.z;
	float energy=1.-.49*halo_cue.y;
	// The song clock carries the rotation through every beat and crossfade.
	// Advance early on the beat, then ease back to the clock without
	// reversing. Both ends have zero offset and zero offset velocity.
	float push=smoothstep(0.,.30,beat)*(1.-smoothstep(.30,1.,beat));
	float theta=PI/3.+.96*halo_row*halo_duration+.133*push;
	vec2 axis=vec2(cos(theta),sin(theta));
	vec2 depth=vec2(-.281,.135);
	vec2 p=vec2(dot(q,vec2(axis.x,-axis.y)),dot(q,axis.yx))+.5*depth;
	float r=1.119+.024*bass;
	vec3 face=glass_faces(p)-vec3(r);
	vec3 rear=glass_faces(p-depth)-vec3(r);
	float front=glass_max(face);
	float back=glass_max(rear);
	float edge=glass_max(min(face,rear));
	vec3 ice=vec3(.05,1.38,2.43);
	vec3 rose=vec3(2.08,.018,.48);
	vec3 lilac=vec3(.68,.078,2.27);
	vec3 white=vec3(1.46,1.91,2.27);
	float outside=smoothstep(.99,1.034,d);
	vec3 light=vec3(0.);
	float shade=0.;
	float left=smoothstep(-.108,.108,face.z-max(face.x,face.y));
	float right=smoothstep(-.108,.108,face.y-max(face.x,face.z));
	vec3 ink=mix(mix(lilac,rose,right),ice,left);
	float plane=1.-smoothstep(-.004,px,front);
	float wall=smoothstep(-px,.005,front)*(1.-smoothstep(-.008,px,back));
	// Reflections stay in sky space so highlights slide across the turning facets.
	float shine=q.x+.52*q.y;
	float frost=night_band(shine+.76,16.)+.57*night_band(shine-.6,21.);
	float flare=night_band(shine+.59,7.)+.6*night_band(shine-1.1,12.);
	light+=ink*(plane*(.027+.102*flare+.073*night_band(front,10.))+wall*(.097+.17*flare+.1*frost));
	light+=white*frost*(.043*plane+.14*wall);
	light+=mix(rose,ice,smoothstep(-.6,.69,p.x))*(.58*solar_line(back,px)+.17*night_band(back,19.));
	light+=(ink+.42*white)*(solar_line(front,px)*(.64+.43*kick)+.16*night_band(front,23.));
	light+=ink*solar_line(front+.042,px)*(.42+.37*hat);
	// Connect corresponding corners on the front and back planes.
	for(int i=0;i<3;i++){
		vec2 tip=r*(i==0?vec2(0.,2.):vec2(i==1?1.732051:-1.732051,-1.));
		vec2 local=p-tip;
		float t=clamp(dot(local,depth)/dot(depth,depth),0.,1.);
		float seam=length(local-t*depth);
		light+=ice*(.87*solar_line(seam,px)+.23*night_band(seam,23.));
		float gleam=night_band(length(local),27.)+.42*night_band(length(local-depth),35.);
		light+=white*gleam*(1.01+kick+.48*snap);
		// A narrow glint trails each corner during the accented part of the turn.
		vec2 corner=tip-.5*depth;
		vec2 tangent=vec2(-corner.y,corner.x)/length(corner);
		float behind=dot(local,tangent);
		float tail=.085+.22*push+.083*kick;
		float trace=solar_window(behind,0.,tail,px)*(1.-smoothstep(0.,tail,length(local)));
		light+=mix(ice,lilac,.48)*trace*night_band(d-length(corner),73.)*(.26+push+.42*kick);
	}
	// Bars grow perpendicular to each cut. Taper at the corners to
	// leave the three glass vertices legible, even on the drop.
	vec3 hull=min(face,rear);
	vec2 n=edge==hull.x?vec2(0.,-1.):vec2(edge==hull.y?.8660254:-.8660254,.5);
	float along=dot(p-.5*depth,vec2(-n.y,n.x));
	float lane=along*22.+44.;
	float u=(floor(lane)+.5)/88.;
	vec4 f=music_band(.028+.939*fract(u+(n.y<0.?.0:(n.x>0.?.34:.67))));
	float taper=1.-smoothstep(1.09,1.97,abs(along));
	float tip=.039+taper*(.063+.46*f.r*f.r+.14*f.b+.072*f.g+.133*kick+.068*drop)*energy;
	float peak=max(tip+.038,.132+taper*(.49*f.a*f.a+.153*kick+.075*hat));
	float bar=solar_bar(lane,.245,clamp(px*15.,.046,.32));
	vec3 meter=mix(ink,white,.14+.55*smoothstep(.047,.49,edge));
	light+=meter*bar*solar_window(edge,.046,tip,px)*(.86+.45*f.g)*taper;
	light+=mix(rose,ice,1.-left)*bar*solar_window(edge,peak,peak+.029+.045*f.b,px)*taper*(.84+hat);
	light+=ice*.59*night_band(d-1.026,62.);
	shade=.72*plane+.48*wall+.64*smoothstep(0.,.045,edge)*(1.-smoothstep(.12,.75,edge))*taper;
	float mask=outside*(1.-smoothstep(2.49,2.74,d));
	return sky*(1.-mask*shade)+mask*light;
}

// Coordinates are in solar radii so the spectrum follows the disc on
// bends, during camera rolls and in the alternate skies.
vec3 solar_music(vec3 sky,vec2 delta,float radius,vec3 tint){
	vec2 q=delta/radius;
	float d=length(q);
	float px=clamp(fwidth(d),.002,.024);
	if(halo_route==5 && halo_on>.5) return solar_prism(sky,q,d,px);
	if(halo_on<.5 || d<.94 || d>2.45) return sky;
	float a=atan(q.y,q.x);
	float kick=halo_hit.x;
	float bass=halo_hit.y;
	float phase=halo_cue.x;
	float song=halo_row*halo_duration;
	float fade=smoothstep(.96,1.03,d)*(1.-smoothstep(2.12,2.44,d));
	vec3 light=vec3(0.);
	float shade=0.;
	if(halo_route==4){
		float hex=d*cos(mod(a+.523599,1.047198)-.523599);
		light=tint*(night_band(hex-1.08-.13*bass,56.)+night_band(hex-1.21-phase*.66,35.)*(1.-phase));
	}else if(halo_route==0){
		float u=abs(sin(a));
		vec4 f=music_band(.04+.91*u);
		float loop=.5+.5*sin(11.*a+song*.71+3.*sin(a*5.-song*.34));
		float flame=1.02+(.11+.42*f.r+.24*kick)*loop;
		light=tint*(night_band(d-flame,36.)*(.43+f.a)+night_band(d-1.,7.)*(.32+1.7*loop*bass));
		light+=vec3(2.,.38,.04)*night_band(d-1.-halo_cue.w*1.4,24.)*halo_cue.z;
		return sky+fade*light;
	}else{
		float hit=halo_hit.z;
		float hat=halo_hit.w;
		float drop=halo_cue.z;
		float open=(1.-.56*halo_cue.y)*(1.+.23*drop);
		float swell=.09*bass+.115*kick+.075*drop;
		float aa=clamp(20.*px/d,.042,.38);
		float wake=(1.-phase)*(1.-phase);
		vec3 rim=vec3(.24,1.45,2.28);
		float wave=d-1.045-phase*1.14;
		if(halo_route==1){
			// A fan of swept filaments. Each note bends into the slipstream,
			// the peak markers keep travelling after the strings retract.
			float v=d-1.065;
			float spin=a+.22*song-.56*v+.21*v*v;
			float lane=spin*168./TAU;
			float slot=(floor(lane)+.5)/168.;
			float u=abs(fract(slot*3.)-.5)*2.;
			vec4 f=music_band(.035+.92*u);
			float strand=solar_bar(lane,.227,aa);
			float gust=.5+.5*cos(slot*TAU*3.);
			float tip=.065+swell+open*(.47*f.r*f.r+.13*f.b+.19*gust*f.g);
			float peak=max(tip+.035,.13+swell+.60*f.a*f.a+.07*hat);
			rim=vec3(2.46,.33,.058);
			vec3 gold=mix(vec3(1.83,.018,.31),vec3(2.69,1.35,.27),smoothstep(.03,.39,v));
			float core=solar_window(v,0.,tip,px);
			light=gold*strand*(core*(.86+.41*f.g)+.22*night_band(v-tip,23.));
			light+=vec3(.13,1.52,2.67)*strand*solar_window(v,peak,peak+.026+.042*f.b,px)*(.72+hat);
			light+=vec3(2.22,.045,.37)*solar_bar(lane+.47,.108,aa)*solar_window(v,.04,tip*.71,px)*.65;
			light+=rim*.62*night_band(v-.04,17.);
			shade=.79*(1.-smoothstep(.29,.89,v));
		}else if(halo_route==2){
			// Four mirrored banks. Every bar is quantised into individual
			// blue meter cells with a separate per-band violet peak hold.
			float angle=abs(mod(a+PI*.25,PI*.5)-PI*.25);
			float lane=angle*27./(.25*PI);
			float u=(floor(lane)+.5)/27.;
			vec4 f=music_band(.04+.92*fract(u*1.32+.03));
			float corner=1./mix(1.,cos(angle),.79);
			float v=(d-1.064)/.055;
			float top=(swell+open*(.05+.415*f.r*f.r+.11*f.b)+.97*(corner-1.))/.055;
			float peak=max(floor(top)+1.,floor((.123+swell+.473*f.a*f.a+.97*(corner-1.))/.055));
			float led=solar_bar(lane,.383,aa)*solar_bar(v,.325,clamp(px*12.,.07,.31));
			float cells=1.-smoothstep(top-.44,top+.44,floor(v)+.5);
			rim=vec3(.038,1.14,2.45);
			vec3 meter=mix(vec3(.088,.084,1.32),rim,smoothstep(.02,.41,d-1.));
			light=led*step(0.,v)*meter*cells*(.78+.68*f.g);
			light+=led*vec3(.81,.21,2.42)*max(0.,1.-abs(floor(v)-peak))*(1.+hit);
			light+=vec3(.32,1.79,2.6)*led*night_band(floor(v)-top+.76,1.3)*1.44;
			light+=meter*.19*night_band(v-top,.85);
			wave-=.91*(corner-1.)*phase;
			shade=.77*(1.-smoothstep(.32,.92,d-1.));
		}else if(halo_route==3){
			// Time slices of the same mirrored signal. Reconstruct each
			// crest between neighbouring bins so it reads as a wire at speed.
			float x=abs(fract(a/TAU+.75)-.5)*2.;
			float lane=x*32.;
			float frac=smoothstep(.0,1.,fract(lane));
			float wing=pow(abs(cos(a)),4.);
			rim=vec3(.04,1.51,1.82);
			vec3 copper=vec3(2.42,.65,.17);
			for(int j=0;j<9;j++){
				float k=float(j)/8.;
				float delay=.20*(1.-k);
				vec4 l=solar_history(.045+.028*floor(lane),delay);
				vec4 r=solar_history(.073+.028*floor(lane),delay);
				vec4 f=mix(l,r,frac);
				float span=.125+.24*wing+swell+open*(.32*f.r+.16*f.g+.17*f.b+.11*f.r*f.r);
				float edge=d-1.071-(.11+.89*k)*span;
				float slope=abs(r.r-l.r)*k*4.9;
				vec3 wire=mix(vec3(.024,.35,1.6),rim,smoothstep(.0,.56,k));
				wire=mix(wire,copper,smoothstep(.53,1.,k));
				float line=night_band(edge,1./(.005+px*.46+.003*slope));
				light+=wire*(.52+.62*k*k+.24*hit)*line;
				if(j==8){
					light+=copper*(.32*night_band(edge,18.)+.89*solar_line(edge,px)*solar_bar(lane+.5,.09,aa));
					light+=rim*night_band(edge-.055-.095*f.a,85.)*(.55+hat);
					light+=vec3(.55,1.47,2.4)*solar_bar(lane*2.+.5,.126,aa)*solar_line(edge-.106-.113*f.a,px)*(.67+hat);
				}
			}
			shade=.69*(1.-smoothstep(.32,1.04,d-1.));
		}else if(halo_route==6){
			// Droplets on a staggered matrix. The peak beads fall towards
			// the disc as the held note decays, with treble lighting the tips.
			float lane=atan(abs(q.x),q.y)*76./PI;
			float j=floor(lane);
			float u=(j+.5)/76.;
			vec4 f=music_band(.035+.93*fract(1.62*u+.19));
			float v=(d-1.082)/.064;
			float row=v+.5*mod(j,2.);
			float bias=pow(abs(sin(a)),5.)*(.09+.185*bass);
			float span=(.077+open*(.49*f.r*f.r+.12*f.b)+swell+bias)/.064;
			float peak=max(span+1.,(.17+.54*f.a*f.a+swell+bias)/.064);
			vec2 uv=abs(fract(vec2(lane,row))-.5);
			float size=uv.x+uv.y*.82;
			float bead=1.-smoothstep(.24-px*9.,.41+px*9.,size);
			float lamp=bead+.19*exp(-size*4.);
			float cap=night_band(floor(row)-floor(peak),2.7);
			float body=smoothstep(-.2,.11,v)*(1.-smoothstep(span-.7,span+.3,floor(row)+.5));
			rim=vec3(.021,1.72,2.02);
			vec3 rose=vec3(2.13,.034,.59);
			vec3 ink=mix(rose,rim,smoothstep(.10,.51,d-1.1));
			light=ink*lamp*body*(.89+.48*f.g+.49*hat);
			light+=vec3(.29,1.45,2.65)*lamp*cap*(1.19+1.23*hat);
			light+=rose*solar_bar(lane,.135,aa)*night_band(v-span,1.68)*(.67+hit);
			light+=rim*night_band(v-.2,1.71)*.43;
			shade=.74*(1.-smoothstep(.41,1.09,d-1.));
		}else if(halo_route==7){
			// Horizontal mirrored meters stack above and below the horizon.
			// The leading cap and the slower inner ribbon share the same note.
			vec2 m=abs(q);
			float lane=m.y*23.;
			float u=(floor(lane)+.5)/23.;
			float x=sqrt(max(0.,1.115*1.115-u*u));
			vec4 f=music_band(.038+.92*fract(.028+u*1.36));
			float far=1.-smoothstep(.25,1.45,u);
			float base=sqrt(max(0.,1.31*1.31-u*u));
			float envelope=smoothstep(0.,.48,1.34-u);
			float width=(.036+.08*far+.92*swell+open*(.71*f.r*f.r+.18*f.b))*envelope;
			float v=m.x-base;
			float bar=solar_bar(lane,.285,clamp(px*16.,.055,.37));
			float front=solar_window(m.x,x+.06*far,base+width,px)*bar;
			float groove=1.-solar_window(v,-.038*far,.03*far,px);
			rim=vec3(2.3,.57,.087);
			vec3 gold=vec3(2.93,1.39,.38);
			vec3 ink=mix(vec3(.19,.25,2.39),rim,smoothstep(-.15,.185,v));
			ink=mix(ink,gold,smoothstep(.19,.55,v));
			light=ink*front*groove*(.8+.49*f.g+.45*hit);
			float cap=max(width+.041,(.10+.72*f.a*f.a+.14*kick)*envelope);
			light+=gold*bar*solar_window(v,cap,cap+.042+.061*f.b,px)*(.75+hat)*envelope;
			light+=rim*bar*solar_window(v,cap+.124,cap+.156,px)*(.81+.67*hit)*envelope;
			light+=gold*bar*night_band(v-width,46.)*.53;
			light+=rim*night_band(m.y,83.)*night_band(d-1.,1.79)*(.55+hit);
			light*=1.-smoothstep(1.26,1.322,m.y);
			shade=.76*(1.-smoothstep(.0,.35,v-width))*(1.-smoothstep(1.25,1.36,m.y));
		}else{
			// Totality. Two interlocked sets of hot filaments, with a
			// red afterimage from the spectrum 110 ms behind the beat.
			float lane=atan(abs(q.x),q.y)*108./PI;
			float u=(floor(lane)+.5)/108.;
			vec4 f=music_band(.022+.95*u);
			vec4 echo=solar_history(.022+.95*u,.11);
			float v=d-1.032;
			float bank=mod(floor(lane),2.);
			float arc=pow(.5+.5*cos(u*PI*12.),3.);
			float power=f.r*f.r*(.27+.16*bank+.51*arc)+.123*f.b+.065*arc;
			float tip=.042+open*power+swell*(.64+.69*arc)+.061*hit;
			float trail=.12+.52*echo.r*echo.r+.14*echo.b+.13*echo.a;
			float peak=max(tip+.048,.088+(.48+.48*arc)*f.a*f.a+.14*hit+.14*kick);
			float filament=solar_bar(lane,.197,aa);
			float core=solar_window(v,.062,tip,px)*filament;
			rim=vec3(2.41,.24,.013);
			vec3 ember=vec3(2.33,.012,.031);
			vec3 hot=mix(vec3(2.29,.076,.011),vec3(2.87,1.11,.19),smoothstep(.02,.51,v));
			light=hot*core*(.73+.49*f.g);
			light+=ember*solar_bar(lane+.5,.097,aa)*solar_window(v,.10,trail,px)*(.21+.28*echo.g);
			light+=vec3(2.76,.97,.23)*filament*solar_line(peak-v,px)*(1.+hat);
			light+=rim*.18*night_band(v-tip,22.)+ember*.16*night_band(v-peak,19.);
			light+=ember*solar_line(v-trail-.09,px)*(.43+.67*hit);
			light+=vec3(2.74,.61,.083)*filament*solar_window(v,tip-.039,tip,px)*(.81+hat);
			light+=vec3(2.67,1.48,.38)*night_band(v,52.)*(.52+.42*bass);
			shade=.79*(1.-smoothstep(.21,1.04,v));
		}
		// A transient travels out once per beat. The drop has a
		// separate, wider pulse. Both decay before the phase wraps.
		light+=rim*((.56+.56*kick+.23*hit)*night_band(d-1.024,71.)
			+wake*(.53*night_band(wave,61.)+.14*night_band(wave,8.))
			+drop*.94*night_band(d-1.02-halo_cue.w*3.8,19.));
	}
	return sky*(1.-fade*shade)+fade*light;
}
// The same low sun as the city, seen above a broken sea of cloud.
// The grid lives under the vapour, in perspective, not on the screen.
vec2 wind_disk(float az,float y,float late){
	return vec2(az-.32,y-mix(.151,.119,late));
}
vec3 windward(vec3 r,float az,float s,float beat){
	float y=r.y;
	float late=smoothstep(1750.,6700.,s);
	vec2 disk=wind_disk(az,y,late);
	float rad=length(disk);
	float halo=exp(-4.3*rad);
	float h=exp(-abs(y+.025)*6.5);
	vec3 top=mix(vec3(.024,.116,.33),vec3(.022,.019,.164),late);
	vec3 c=mix(top,vec3(.29,.078,.37),exp(-abs(y-.18)*6.2));
	c+=mix(vec3(.63,.154,.095),vec3(.8,.062,.139),late)*h+vec3(1.18,.24,.045)*halo;
	c=mix(c,c*vec3(.51,1.,1.)+vec3(.0,.134,.253),smoothstep(-.035,.3,y)*(1.-late));
	c+=vec3(.013,.13,.28)*night_band(y-.43,5.)*(1.-late*.7);
	c+=night_stars(r)*smoothstep(.24,.59,y)*(.19+.68*late);
	vec2 wind=vec2(az*.31+clock*.0018,y*2.48-.11*sin(az*2.));
	float gauze=night_mist(wind);
	float high=night_mist(wind*vec2(.86,3.)+.14*gauze);
	float layer=smoothstep(.42,.79,.52*gauze+.48*high)*night_band(y-.125,3.);
	c=mix(c,vec3(.32,.19,.525)+vec3(2.,.56,.2)*halo,layer*.7);
	c+=vec3(.79,.21,.125)*smoothstep(.58,.7,high)*layer;
	// Increasing analog shutter gaps below the equator.
	float latitude=disk.y/.161;
	float scan=fract(latitude*6.2+.18);
	float gap=(1.-smoothstep(-1.,.27,latitude))*.59;
	float stripe=smoothstep(gap-.047,gap+.047,scan)*(1.-smoothstep(.948,1.,scan));
	stripe=mix(stripe,1.,smoothstep(.03,.27,latitude));
	vec3 sun=mix(vec3(2.5,.092,.132),vec3(3.15,1.92,.51),smoothstep(-.94,.88,latitude));
	float inside=1.-smoothstep(.158,.161,rad);
	c=mix(c,mix(vec3(.31,.023,.133)+.17*c,sun,stripe),inside);
	c+=vec3(1.12,.32,.064)*night_band(rad-.169,460.)*(.56+beat*.18);
	c+=vec3(.84,.155,.057)*night_band(rad-.177,106.)*.37;
	c=solar_music(c,disk,.161,vec3(1.74,.32,.18));
	if(y<.035){
		vec2 floor_uv=r.xz/max(.047,-y);
		float cloud=night_mist(floor_uv*.106+vec2(.002,-.0009)*clock);
		float fleck=night_mist(floor_uv*.33+cloud*.47+clock*.002);
		float fill=smoothstep(.26,.77,cloud*.75+fleck*.25);
		float glint=night_band(disk.x,5.8)*(.32+.68*h);
		vec3 sea=mix(vec3(.015,.046,.193),vec3(.148,.412,.66),fill);
		sea+=mix(vec3(.49,.38,.61),vec3(.72,.24,.52),late)*smoothstep(.39,.75,cloud)*(.61+h);
		sea+=vec3(1.63,.38,.096)*glint*(.26+cloud);
		sea+=vec3(.39,.044,.148)*h;
		vec2 uv=floor_uv*1.16+vec2(0.,mod(s*.004,1.));
		vec2 size=max(fwidth(uv),vec2(.0001));
		vec2 lines=(1.-smoothstep(vec2(.0),vec2(1.16),abs(fract(uv+.5)-.5)/size))*(1.-smoothstep(vec2(.066),vec2(.35),size));
		sea+=mix(vec3(.17,.42,.79),vec3(.92,.15,.37),h)*max(lines.x,lines.y)*(1.-fill)*.67;
		c=mix(c,sea,smoothstep(.045,.223,-y));
	}
	return c;
}
vec3 night_panorama(vec3 base,vec3 r){
	int i=int(round(night_sky.x))-1;
	float s=night_sky.y;
	float flare=night_sky.w;
	float beat=halo_hit.x+halo_hit.y*.29;
	float y=r.y;
	float az=atan(r.x,-r.z);
	float h=night_band(y,5.5);
	vec2 p=vec2(az,y);
	vec3 c=base;
	if(i==0){
		// A gold hour that becomes deep violet after the second ridge.
		float dusk=smoothstep(580.,5460.,s);
		c*=mix(vec3(1.18,.79,.82),vec3(.38,.22,.55),dusk);
		c+=vec3(1.,.22,.045)*h*(.14+.24*flare);
		c+=night_stars(r)*smoothstep(.08,.52,y)*dusk;
	}else if(i==1){
		c=windward(r,az,s,beat);
	}else if(i==3){
		float a=-.29;
		vec2 disk=p-vec2(a,.127);
		float radius=length(disk);
		vec3 horizon=vec3(.98,.45,.16);
		vec3 top=vec3(.031,.053,.26);
		c=mix(top*.39,horizon,exp(-abs(y+.065)*5.8));
		c+=top*(.36+.75*smoothstep(.01,.34,y));
		c+=vec3(.067,.42,.62)*night_band(y-.178,9.);
		c+=vec3(.77,.36,.09)*exp(-radius*5.);
		c=mix(c,vec3(2.9,1.93,.79),1.-smoothstep(.127,.132,radius));
		c+=vec3(1.3,.64,.19)*night_band(radius-.147,310.);
		vec2 uv=vec2(az*.22+clock*.0017,y*1.61-.05*sin(az*3.));
		float clouds=night_mist(uv);
		c=mix(c,vec3(.44,.4,.6)+vec3(1.6,.65,.25)*exp(-radius*4.),smoothstep(.49,.81,clouds)*night_band(y-.06,4.2));
		c=solar_music(c,disk,.132,vec3(1.85,.67,.11));
		if(y<-.03){
			vec2 floor_uv=r.xz/max(.05,-y)*.104+vec2(.003,-.00035)*clock;
			float cloud=night_mist(floor_uv);
			vec3 ocean=mix(vec3(.019,.06,.23),vec3(.093,.46,.74),cloud);
			ocean+=vec3(.58,.52,.57)*smoothstep(.39,.74,cloud)*(.43+.57*h);
			ocean+=vec3(1.5,.59,.079)*night_band(az-a,5.)*h*cloud;
			c=mix(c,ocean,smoothstep(.03,.212,-y));
		}
	}else if(i==2){
		vec3 axis=normalize(vec3(-.45,1.,.23));
		float w=dot(r,axis);
		vec2 nebula=vec2(dot(r,vec3(.91,.2,.3)),w)+clock*.0005;
		float neb=night_mist(nebula*.81);
		c=vec3(.0024,.0026,.023)+night_stars(r);
		c+=vec3(.044,.077,.37)*night_band(w-.18,4.8)*(.16+neb*neb*4.);
		c+=vec3(.37,.025,.39)*night_band(w-.09,9.)*smoothstep(.32,.81,neb);
		// A blue planet under the road. Its horizon sweeps overhead.
		vec3 pole=normalize(vec3(.15,-1.,.38));
		float dotp=dot(r,pole);
		float rim=dotp-.44;
		// Map the clouds on the sphere itself so they foreshorten toward the
		// limb instead of smearing into streaks.
		float b=max(0.,dotp*dotp-.194);
		vec3 n=(r*(dotp-sqrt(b))-pole)/.898;
		vec3 e1=normalize(cross(pole,vec3(0.,0.,1.)));
		vec3 e2=cross(e1,pole);
		vec2 geo=vec2(atan(dot(n,e1),-dot(n,pole)),asin(clamp(dot(n,e2),-1.,1.)));
		float light=clamp(.5+.75*dot(n,normalize(vec3(-.53,.58,.62))),.05,1.);
		float k=night_mist(geo*vec2(.62,.9)+clock*.00021);
		float swirl=night_mist(geo*vec2(1.7,2.6)+k*.35+vec2(.3,.1));
		float land=smoothstep(.5,.62,night_mist(geo*vec2(.41,.58)+vec2(.61,.27)));
		vec3 planet=mix(vec3(.003,.015,.105),vec3(.028,.26,.64),k)*(.24+.76*light);
		planet=mix(planet,vec3(.03,.09,.16)*(.3+.7*light),land*.55);
		planet+=vec3(.85,1.,1.3)*smoothstep(.5,.74,k*.7+swirl*.4)*light;
		planet+=vec3(1.6,.62,.16)*smoothstep(.8,.92,texture(night_clouds,geo*5.3).r)*land*(1.-smoothstep(.15,.45,light));
		planet+=vec3(.028,.32,.98)*exp(-max(0.,rim)*9.);
		c=mix(c,planet,smoothstep(-.005,.001,rim));
		c+=vec3(.037,.44,1.2)*(night_band(rim,38.)+.13*night_band(rim,8.))*(.32+light);
		c+=vec3(.73,1.1,1.52)*night_band(rim-.005,230.)*light;
		vec3 axis_moon=normalize(vec3(-.31,.23,-1.));
		float limb=distance(r,axis_moon);
		vec2 uv=(r.xy+vec2(.34,-.22))*1.28;
		float surface=night_mist(uv);
		vec3 moon=vec3(.53,.75,.92)*(.32+surface*1.1)*smoothstep(-.49,-.08,r.x+.71*y);
		c=mix(c,moon,1.-smoothstep(.174,.178,limb));
		c+=vec3(.23,.66,1.14)*(night_band(limb-.176,162.)+.23*night_band(limb-.176,15.));
		// Project onto the lunar tangent plane, independent of the cloud UVs.
		vec3 east=normalize(cross(axis_moon,vec3(0.,1.,0.)));
		vec2 disk=vec2(dot(r,east),dot(r,cross(east,axis_moon)));
		c=solar_music(c,disk*(limb/max(.00001,length(disk))),.176,vec3(.11,.72,1.5));
	}else if(i==4 || i==5){
		float fold=i==5?abs(y):y;
		float arc=length(vec2(az,fold-.17));
		vec3 a=i==5?vec3(.015,.67,1.32):vec3(.33,.018,.96);
		vec3 b=i==5?vec3(.85,.039,.74):vec3(1.1,.002,.225);
		float wave=sin(az*5.+clock*.54)*.1;
		float mist=night_mist(vec2(az*.29+clock*.005,fold*.87+wave));
		c=night_stars(r)*.39+vec3(.006,.002,.028);
		c+=mix(a,b,mist)*mist*mist*night_band(fold-.08+wave,4.4)*1.6;
		c+=a*.28*night_band(fold-.07,8.);
		c+=b*(.03+night_band(arc-.213,121.)+night_band(arc-.235,60.)*.4);
		c+=a*(night_band(arc-.329,242.)+night_band(arc-.294,155.))*(.3+.7*beat);
		c=mix(c,mix(a,b,.5+.49*sin(9.*az))*(.26+beat*.37),1.-smoothstep(.14,.145,arc));
		c=solar_music(c,vec2(az,fold-.17),.145,mix(a,b,.48));
		if(i==4) c*=.155+flare*1.39+.095*beat;
		else c=mix(c,c.bgr,smoothstep(-.02,.02,y)*.47);
	}else if(i==6){
		float under=smoothstep(1020.,1850.,s)*(1.-smoothstep(5870.,6760.,s));
		vec2 p2=vec2(az*.4,y*.18)+clock*vec2(.0012,-.002);
		float rays=night_mist(p2*vec2(3.,.75));
		vec3 water=mix(vec3(.008,.009,.074),vec3(.013,.24,.53),smoothstep(-.08,.83,y));
		water+=vec3(.09,.83,.98)*pow(rays,3.)*smoothstep(-.2,.95,y);
		water+=vec3(.04,.28,.41)*night_band(y-.089,7.)*rays;
		water+=vec3(.274,.012,.174)*night_band(y-.064,6.8)*(.51+rays);
		vec3 city=base*vec3(.73,.52,.92)+vec3(.18,.012,.115)*h;
		if(halo_on>.5 && under>.001){
			// Refract the beat across the water when the skyline is submerged.
			float ripple=y-.08-.54*halo_cue.x+.048*sin(az*14.+rays*6.);
			water+=vec3(.08,.76,1.38)*night_band(ripple,53.)*(1.-halo_cue.x)*rays;
			water+=vec3(.04,.37,.65)*pow(rays,3.)*halo_hit.y;
		}
		c=mix(city,water,under);
		c+=flare*vec3(.012,.083,.096)*h;
	}else if(i==7){
		vec2 uv=p-vec2(.135,.123);
		float d=length(uv);
		vec3 sun=vec3(1.57,.32,.038);
		vec3 night=vec3(.008,.004,.038)+night_stars(r)*.75;
		float clouds=night_mist(p*vec2(.16,1.3)+clock*.003);
		c=night+vec3(.41,.021,.061)*night_band(y-.06,4.7)*(.14+clouds*1.6);
		c+=sun*exp(-d*5.)*(.42+1.4*clouds);
		float halo=noise(normalize(uv+vec2(.0001))*16.+d*18.+clock*.21);
		c+=sun*night_band(d-.215,23.)*(.38+.51*halo);
		c+=sun*night_band(uv.y,84.)*night_band(uv.x,2.);
		c=mix(c,vec3(2.74,.74,.15),1.-smoothstep(.213,.217,d));
		float black=distance(uv,vec2(-.29+.285*smoothstep(-1200.,8300.,s),.008));
		c=mix(c,night*.43,1.-smoothstep(.202,.206,black));
		c+=sun*.31*night_band(black-.207,138.);
		c=mix(c,solar_music(c,uv,.217,sun),smoothstep(.20,.21,black));
	}
	return mix(base,c,night_sky.z);
}
