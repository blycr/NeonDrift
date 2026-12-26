shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D orm : filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic,repeat_disable;
uniform float clock;
uniform float crossing;
uniform float flash;
instance uniform float guide = 0.;
varying vec3 pos;
varying vec3 axis;

void vertex(){
	pos=VERTEX;
	axis=NORMAL;
}

void fragment(){
	float kind=round(COLOR.a*3.);
	bool glass=kind==2.;
	bool ceramic=COLOR.r>.73 && COLOR.g>.6 && kind==0.;
	bool bronze=COLOR.r>.8 && COLOR.b<.6 && kind==0.;
	float tile=glass ? 6. : (ceramic?0.:(COLOR.r<.17?3.:2.));
	vec2 local=vec2(pos.x,abs(axis.y)>abs(axis.z)?pos.z:pos.y);
	if(abs(axis.x)>.85) local=pos.zy;
	vec2 p=local*vec2(.096,.17);
	vec2 f=(vec2(mod(tile,4.),floor(tile*.25))+.009+.982*fract(p))*.25;
	vec2 dx=dFdx(p)*.2455;
	vec2 dy=dFdy(p)*.2455;
	vec3 surface=textureGrad(orm,f,dx,dy).rgb;
	vec2 nm=textureGrad(relief,f,dx,dy).rg*2.-1.;
	vec3 n=normalize(NORMAL);
	n=dot(n,VIEW)<0.?-n:n;
	vec3 u=cross(dFdy(VERTEX),n);
	vec3 v=cross(n,dFdx(VERTEX));
	vec3 t=u*dx.x+v*dy.x, b=u*dx.y+v*dy.y;
	float scale=inversesqrt(max(1e-11,max(dot(t,t),dot(b,b))));
	n=normalize(n+scale*(t*nm.x+b*nm.y)*(glass?.063:.34));
	vec3 wn=mat3(INV_VIEW_MATRIX)*n;
	vec3 r=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
	float rim=pow(1.-clamp(dot(n,VIEW),0.,1.),3.);
	vec3 pearl=pow(COLOR.rgb,vec3(2.2));
	vec3 pink=vec3(1.,.025,.24), blue=vec3(.026,.58,1.);
	float port=exp(-abs(crossing+57.)*.03);
	float dock=exp(-abs(crossing-58.)*.03);
	vec3 fill=pink*port+blue*dock;
	vec3 sun=normalize(vec3(.32,.19,-1.));
	float glint=pow(max(0.,dot(sun,r)),44.);
	float edge=pow(max(0.,dot(normalize(vec3(-.43,.81,.33)),r)),27.);
	float reflectors=exp(-abs(r.y-.18-r.x*.27)*23.)+.5*exp(-abs(r.y+.21)*49.);
	vec3 horizon=mix(blue,pink,smoothstep(-.45,.58,r.x));
	vec3 env=vec3(.041,.063,.17)+vec3(.31,.5,.88)*max(0.,r.y);
	env+=vec3(2.6,.82,.47)*glint+vec3(.88,1.1,1.56)*edge+horizon*reflectors;
	env+=fill*exp(-abs(r.y)*3.);
	env+=vec3(.81,.18,.13)*exp(-abs(r.y+.29+r.x*.29)*31.);
	float tight=smoothstep(7.2,9.9,abs(pos.z))*(1.-smoothstep(9.9,12.1,abs(pos.z)));
	float joint=exp(-abs(abs(pos.z)-13.)*.45-abs(pos.y-3.9)*.41);
	float ao=clamp(surface.r*(1.-.46*tight-.38*joint),.19,1.);
	vec3 lit=mix(vec3(.028,.026,.097),vec3(.47,.57,.89),smoothstep(-.65,.96,wn.y));
	lit+=vec3(.044,.16,.36)*max(0.,-wn.y);
	lit+=vec3(.75,.23,.11)*max(0.,dot(wn,sun))+.55*fill*max(0.,wn.z)+vec3(.17,.13,.32)*flash;
	float rough=clamp(surface.g*.65+.075,.14,.51);
	float metallic=ceramic?.14:(bronze?.92:clamp(surface.b,.55,.94));
	vec3 sheen=env*(.085+rim*.61+metallic*.24)*(1.-rough);
	vec3 light=pearl*lit+sheen*(.23+.77*smoothstep(.015,.22,pearl.b));
	if(glass){
		// Two layers of smoked glass, a silver film and a recessed light well.
		float pane=abs(fract((pos.x+.37*pos.y)/2.49)-.5);
		float mullion=1.-smoothstep(.392,.48,pane);
		float inner=exp(-abs(axis.y-.23)*10.);
		light=vec3(.002,.012,.036)+env*(.16+.41*rim);
		light+=blue*inner*(.14+.18*cos(pos.x*.47))*mullion;
		light+=vec3(.18,.58,.93)*exp(-abs(r.y-.06)*71.);
		light*=.34+.66*mullion;
		rough=.085;
		metallic=.29;
	}else if(kind==1.){
		light=pearl*(1.51+.84*pow(.5+.5*sin(pos.x*.51-clock*3.),5.));
		ao=1.;
	}else if(kind==3.){
		float pulse=.5+.5*cos(37.7*UV.x+11.*UV.y-clock*4.);
		float burn=pow(1.-UV.y,2.);
		light=mix(vec3(.009,.021,.16),vec3(.46,.046,1.8),pulse*.68+burn*.31);
		light+=vec3(.47,1.94,3.3)*burn*(.59+.41*cos(UV.y*22.-clock*8.));
		ao=1.;
		pearl=vec3(.026,.06,.28);
	}
	NORMAL=n;
	ALBEDO=pearl*.72;
	AO=ao;
	AO_LIGHT_AFFECT=.57;
	METALLIC=metallic;
	ROUGHNESS=rough;
	CLEARCOAT=glass?.95:(ceramic?.84:.29);
	CLEARCOAT_ROUGHNESS=glass?.052:.13;
	float beacon = guide*(.6+.4*sin(clock*5.))*(.14+rim*rim);
	EMISSION=light*ao+vec3(4.4,2.34,.18)*beacon;
}
