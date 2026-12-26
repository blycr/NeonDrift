shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D metal : filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://shaders/halo.gdshaderinc"
uniform sampler2D bays : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float flash;
uniform float clock;
uniform float crossing;
uniform bool suspended;
varying vec3 local;
varying vec3 face;
varying vec3 eye;

void vertex(){
	local=VERTEX;
	face=NORMAL;
	eye=(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz-VERTEX;
}

float noise21(vec2 p) {
	vec3 a=fract(p.xyx*vec3(.128,.103,.147));
	a+=dot(a,a.yzx+32.457);
	return fract((a.y+a.z)*a.x);
}

void fragment(){
	float kind=round(COLOR.a*3.);
	vec3 c=pow(COLOR.rgb,vec3(2.2));
	vec3 n=dot(NORMAL,VIEW)<0.?-NORMAL:NORMAL;
	vec3 wn=mat3(INV_VIEW_MATRIX)*n;
	vec3 r=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
	float rim=pow(1.-clamp(dot(n,VIEW),0.,1.),3.);
	float far=smoothstep(96.,465.,length(VERTEX));
	float reach=1.-far*.81;
	vec3 normal=dot(eye,face)<0.?-face:face;
	vec3 tangent=abs(normal.y)>.95?vec3(1.,0.,0.):normalize(cross(vec3(0.,1.,0.),normal));
	vec3 up=cross(normal,tangent);
	vec2 plane=vec2(dot(local,tangent),dot(local,up));
	vec3 grain=texture(metal,plane*.21).rgb;
	vec3 blue=vec3(.022,.46,1.5), rose=vec3(1.4,.015,.27);
	vec3 neon=mix(blue,rose,smoothstep(-.54,.73,r.x));
	float haze=exp(-abs(r.y-.12)*7.4);
	float band=exp(-abs(r.y+.22*r.x-.14)*28.)+.31*exp(-abs(r.y-.45*r.x-.24)*45.);
	float solar=pow(max(.0,dot(r,normalize(vec3(.32,.178,-1.)))),58.);
	vec3 sky=mix(vec3(.018,.016,.079),vec3(.088,.126,.29),smoothstep(-.45,.61,r.y));
	sky+=neon*(band*.69+.15*haze)+vec3(2.19,.49,.107)*solar;
	sky+=vec3(.37,.76,1.14)*pow(max(0.,dot(r,normalize(vec3(-.62,.79,.3)))),23.);
	float shade=.13+.49*max(0.,dot(wn,normalize(vec3(.42,.69,.39))))+.22*abs(wn.x);
	float ao=1.,coat=.28,finish=.76,rough=.19+.18*grain.g;
	vec3 e=c*shade*(.61+.42*grain.r)+sky*(.058+rim*.32);
	if(kind<.5){
		float cut=abs(fract(plane.x*.113+floor(plane.y*.27)*.26)-.5);
		float seam=(1.-smoothstep(.005,.014+fwidth(cut),cut))*(1.-far);
		ao=1.-.71*seam;
		e+=sky*(.25*grain.r+.19*sqrt(c.b))+.058*neon*rim;
		e+=vec3(.06,.019,.14)*(.55+.45*sin(local.y*.32))*reach;
		e*=ao;
		rough+=.27*seam;
	}else if(kind<1.5){
		e=c*mix(2.08,.8,far)*(.74+.42*abs(face.z));
		if(suspended){
			e*=1.78;
		}else if(abs(local.x)>53. && abs(local.x)<120. && abs(local.y)<26.){
			float energy=exp(-abs(local.x-crossing-16.)*.047);
			e+=energy*(c*3.1+vec3(.14,.86,1.4));
		}
		finish=.16;
	}else if(kind<2.5){
		// Intersect the view ray with the inner walls of each office bay.
		// Floor changes, mullions and the outer glass stay in separate planes.
		// Keep the per-bay seed stable under subpixel camera movement.
		vec3 paint=round(COLOR.rgb*255.)/255.;
		vec2 grid=plane/vec2(3.75,4.17)+paint.rg;
		vec2 uv=fract(grid);
		vec2 cell=floor(grid);
		vec2 slope=-vec2(dot(eye,tangent),dot(eye,up))/max(.1,abs(dot(eye,normal)));
		vec2 wall=abs(step(vec2(0.),slope)-uv)/max(abs(slope),vec2(.0001));
		float depth=min(.76,min(wall.x,wall.y));
		vec2 hit=uv+slope*depth;
		float id=noise21(cell+paint.gb*174.);
		vec2 inner=hit;
		if(depth<.76){
			inner=wall.x<wall.y?vec2(depth,hit.y):vec2(hit.x,depth);
		}
		vec2 atlas=(mod(cell,vec2(8.,16.))+.07+.86*inner)/vec2(8.,16.);
		vec3 interior=textureLod(bays,atlas,2.45+far*2.).rgb;
		float reveal=mix(.19,1.,smoothstep(0.,.74,depth));
		float wall_lamp=exp(-abs(hit.y-.86)*22.);
		float aperture=1.-smoothstep(.36,.41,abs(uv.y-.56));
		float vertical=abs(fract(2.*grid.x)-.5);
		float frame=1.-smoothstep(.42,.46,vertical);
		float pane=frame*aperture;
		float row=noise21(vec2(cell.y,paint.g*20.));
		vec3 lamp=mix(blue,rose,smoothstep(.26,.83,paint.g+row*.22-.11));
		lamp=mix(lamp,vec3(.67,.84,1.),smoothstep(.76,.91,id));
		float intensity=smoothstep(.39,.6,id*.83+row*.27);
		float rooms=(.061+.58*interior.g+.43*wall_lamp)*reveal;
		float lit=intensity*mix(rooms*pane,.053+.21*aperture,far*.73);
		float ledge=exp(-abs(uv.y-.167)*61.);
		float bezel=exp(-abs(vertical-.456)*97.);
		float glass=(.063+.32*rim+.078*pane);
		e=vec3(.006,.012,.039)+sky*glass*reach;
		e+=lamp*(lit*(.77-.38*far)+.028*row);
		e+=vec3(.04,.085,.19)*(ledge+.41*bezel)*reach;
		e+=lamp*ledge*smoothstep(.81,.88,row)*.49*reach;
		if(suspended){
			float deck=smoothstep(25.,94.,local.y);
			e+=mix(vec3(.013,.043,.165),vec3(.007,.19,.34),deck)*(.37+.69*abs(wn.x));
			e+=vec3(.044,.74,1.18)*intensity*mix(rooms*pane,.24,far)*.73;
			e+=vec3(.28,.21,.81)*ledge*step(.65,row)*(.91+.39*deck);
		}
		if(halo_on>.5 && abs(face.y)<.94){
			// Trace the spectrum behind the mullions on both sides of the river.
			float vertical_band=fract(local.y*.0078+paint.g*.41);
			vec4 notes=music_band(vertical_band);
			float phase=halo_row*halo_duration*.37+paint.g*17.;
			float bend=.19*sin(6.*vertical_band+phase)+.087*cos(11.*vertical_band-phase);
			float ribbon=abs(fract(plane.x*.027+paint.r)+bend-.5);
			float trace=abs(ribbon-.033-notes.r*.337);
			vec3 ink=mix(blue,rose,smoothstep(.19,.84,vertical_band+.14*sin(phase)));
			float profile=exp(-trace*36.)*(.35+halo_hit.y)+exp(-trace*128.)*notes.a;
			e+=ink*profile*pane*reach*.88;
		}
		if(abs(face.y)>.94) e=vec3(.014,.024,.057)+sky*.08;
		ao=.38+.57*pane;
		c=vec3(.015,.028,.059);
		rough=.105+.22*(1.-pane);
		finish=.32;
		coat=.79;
	}else{
		// Light chasing along a recessed power rail.
		float angle=atan(local.z,local.x);
		float flow=pow(.5+.5*cos(9.*angle-clock*2.6),5.);
		float line=pow(.5+.5*cos(local.y*2.5-clock*3.),2.);
		e=c*(.64+2.81*flow+line)*(.41+.59*reach);
	}
	NORMAL=n;
	METALLIC=finish;
	ROUGHNESS=rough;
	CLEARCOAT=coat;
	CLEARCOAT_ROUGHNESS=.13;
	AO=ao;
	AO_LIGHT_AFFECT=.56;
	ALBEDO=c*.62;
	if(halo_on>.5) e*=.83+.28*halo_hit.y+.15*halo_hit.z+.32*halo_cue.z;
	EMISSION=e+flash*vec3(.14,.19,.34)*shade;
}
