shader_type canvas_item;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform float boost;
uniform float hit;
uniform float scrape_side;
uniform vec3 hit_tint;
uniform float wind;
uniform float sonic;
uniform float launch;
uniform vec2 flow;
uniform float blackout;
uniform float hyper;
uniform float sprint;
uniform vec4 motion_centres = vec4(.5,.44,.5,.63);
uniform float clock;
uniform float impact;
uniform float surge;
uniform float damage;
uniform float damage_side;
uniform float charge;
uniform float rainfall;
uniform float bolt;
void fragment(){
	vec2 p = UV - vec2(.5,.44);
	float v = 16.*UV.x*UV.y*(1.-UV.x)*(1.-UV.y);
	float edge = (1.-smoothstep(.0,.95,v))*.39;
	float r = length(p);
	// Keep normal cruise sharp; reserve subtle radial shutter for transient events.
	float front=sonic*exp(-abs(r-(1.-sonic)*.77-.09)*37.);
	float shutter=(.035*front+.022*launch)*smoothstep(.24,.56,r);
	// Passes streak along the close wing. Leave the vanishing point readable.
	float lateral=mix(1.,smoothstep(-.16,.29,p.x*scrape_side),abs(scrape_side));
	float outer_hit=hit*smoothstep(.13,.41,r)*lateral;
	float ring=outer_hit*exp(-abs(r-(1.-hit)*.56-.14)*31.);
	shutter+=outer_hit*.028+ring*.032;
	// Sides pass close to the camera. Keep the driving line, body and HUD clear.
	vec2 travel = UV - motion_centres.xy;
	float flank = smoothstep(.155,.48,abs(travel.x)+.26*abs(travel.y));
	float hull = smoothstep(.95,1.45,length((UV-motion_centres.zw)/vec2(.146,.098)));
	float rush=sprint*flank*hull;
	shutter=mix(shutter,shutter*hull,sprint)+rush*.014;
	vec2 delta=mix(p,travel,sprint)*shutter;
	vec3 col = texture(scene,SCREEN_UV).rgb;
	if(rush>.04){
		// Subtle peripheral streak during sprint while keeping sides legible.
		float jitter=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.005837))))-.5;
		vec3 trail=vec3(0.);
		for(int i=0;i<8;i++){
			float t=(float(i)+.5+jitter*.35)/8.-.5;
			trail+=texture(scene,SCREEN_UV+delta*t).rgb;
		}
		col=mix(col,trail/8.,.20);
	}else if(shutter>.00025){
		for(int i=1; i<=5; i++){
			vec2 shift=delta*(.1*float(i));
			col += texture(scene,SCREEN_UV+shift).rgb;
			col += texture(scene,SCREEN_UV-shift).rgb;
		}
		col /= 11.;
	}
	// Peripheral dispersion only during near-miss/impact hits; none at cruise.
	vec2 fringe=p*SCREEN_PIXEL_SIZE*(outer_hit*14.)*smoothstep(.25,.70,r);
	col.r=mix(col.r,texture(scene,SCREEN_UV+fringe).r,.29);
	col.b=mix(col.b,texture(scene,SCREEN_UV-fringe).b,.29);
	col+=vec3(.24,.65,.84)*front*smoothstep(.13,.36,r);
	if(wind+hyper+launch>.001){
		float angle=atan(p.y,p.x);
		float ray=floor(angle*67.);
		float seed=fract(sin(ray*17.47)*543.33);
		float streak=pow(max(0.,1.-abs(fract(angle*67.)-.5)*2.),6.);
		float airflow=smoothstep(.48,.96,fract(r*2.8-clock*(2.4+seed*3.)+seed));
		col+=vec3(.32,.84,1.)*max(max(wind,hyper*.86),launch*1.32)*streak*airflow*smoothstep(.24,.53,r)*step(.52,seed);
	}
	col+=hit_tint*(ring*.42+outer_hit*.075);
	col=mix(vec3(dot(col,vec3(.22,.71,.07))),col,1.069);
	col=smoothstep(vec3(.001),vec3(1.04),col)*.24+col*.76;
	col = mix(col,vec3(.019,.0,.049),edge);
	col += vec3(.0,.43,.64)*edge*(charge*.22+surge*.86);
	col*=1.-hyper*smoothstep(.32,.51,abs(p.x))*(.72-.21*sprint);
	if(rush>.001){
		// Individually timed highlights on the two outer fans.
		float band=atan(travel.y,abs(travel.x))*44.;
		float id=floor(band)+step(0.,travel.x)*171.;
		float seed=fract(sin(id*23.761)*4164.93);
		float pixel=44.*SCREEN_PIXEL_SIZE.y/max(.18,length(travel));
		float width=.036+seed*.05;
		float line=(1.-smoothstep(max(0.,width-.5*pixel),width+.65*pixel,abs(fract(band)-.5)))*min(1.,1.6*width/pixel);
		float phase=fract(length(travel)*1.65-clock*(1.65+seed*2.15)+seed*7.);
		float glint=smoothstep(.35,.87,phase)*(1.-smoothstep(.87,.99,phase));
		vec3 ice=mix(vec3(.12,.64,1.),vec3(.89,.96,1.),seed);
		col+=ice*rush*line*glint*step(.22,seed)*.84;
	}
	float outer=smoothstep(.14,.52,r);
	col*=1.-blackout*smoothstep(.08,.43,r)*.65;
	col=mix(col,vec3(dot(col,vec3(.22,.71,.07))),flow.x*outer*.22);
	col+=vec3(1.,.54,.08)*outer*flow.x*(.032+.033*abs(sin(atan(p.y,p.x)*62.+clock)));
	col+=flow.y*vec3(.65,.4,.15)*exp(-abs(r-(1.-flow.y)*.94)*30.)*outer;
	float border=pow(1.-v,3.)*mix(1.,smoothstep(-.35,.33,(UV.x-.5)*damage_side),abs(damage_side));
	col=mix(col,vec3(1.,.015,.125),damage*(border*.74+.023));
	col+=damage*border*vec3(.28,.042,.01)*(.55+.45*sin(UV.y*920.));
	if(rainfall>.001) {
		col+=bolt*vec3(.09,.14,.18)*(1.-UV.y);
	}
	COLOR = vec4(mix(col,vec3(1.,.68,.79),impact),1.);
}
