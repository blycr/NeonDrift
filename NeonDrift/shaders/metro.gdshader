shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://shaders/halo.gdshaderinc"
varying vec3 pos;
varying vec2 coord;
uniform vec3 palette;
uniform sampler2D bays : filter_linear_mipmap_anisotropic,repeat_enable;
void vertex(){
	if (VERTEX.y < -3.9) { VERTEX.y -= 16.; }
	pos = VERTEX;
	coord = vec2(VERTEX.x+VERTEX.z,VERTEX.y);
}
float hash(vec2 p){
	vec3 q = fract(p.xyx*.1031);
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
void fragment(){
	float dist = max(-pos.z,1.);
	float y = max(0.,pos.y/dist);
	float haze = exp(-y*35.);
	float center = exp(-abs(pos.x/dist)*7.);
	float far = smoothstep(100.,325.,dist);
	vec3 blue = vec3(.015,.52,.91);
	vec3 pink = vec3(.93,.013,.23);
	vec3 light = mix(blue,pink,step(.61,COLOR.r));
	vec3 col = mix(vec3(.005,.001,.023), vec3(.085,.009,.095),far);
	col += vec3(.061,.015,.195)*haze + vec3(.31,.022,.061)*center*(.55+haze);
	if(COLOR.a < .1){
		vec2 f=coord*vec2(.171,.103)+COLOR.rg*4.2;
		vec3 sheet=texture(bays,f).rgb;
		float strip=abs(fract(coord.x*1.17+.24)-.5);
		float post=1.-smoothstep(.018,.09,strip);
		vec3 lamp=mix(light,vec3(.62,.72,1.06),step(.794,COLOR.g));
		float glazing=sheet.b*(.625+.92*COLOR.g);
		col+=lamp*glazing*(1.-far*.84)*(1.-post*.75);
		if(halo_on>.5){
			vec4 band=music_band(COLOR.g);
			float stop=.014+.144*band.x+.018*halo_hit.y;
			float rows=1.-smoothstep(.21,.42,abs(fract(pos.y*.85)-.5));
			float strip_light=rows*(1.-post*.89)*(.25+sheet.b*1.3);
			float edge=1.-smoothstep(0.,.016,abs(y-stop));
			float level=smoothstep(-.008,.003,stop-y);
			col+=light*strip_light*(.59*level+edge*1.8+.86*halo_cue.z)*
				(.45+band.g+halo_hit.w*.3)*(1.-halo_cue.y*.77);
		}
		col+=sheet.r*vec3(.049,.034,.108)+vec3(.041,.046,.118)*post*(1.-far);
		col+=light*.31*(1.-smoothstep(.0,.034,min(UV.x,1.-UV.x)))*(1.-far*.8);
		if(COLOR.g>.82) col+=light*.52*step(.962,UV.y)*(1.-far*.75);
		col=mix(col,vec3(.134,.027,.208)+.097*vec3(center,center*.14,center*.49),far*.44);
	} else {
		col += light*1.25;
	}
	float facing=abs((mat3(INV_VIEW_MATRIX)*NORMAL).x);
	col*=mix(.22,.65,facing)*(.88+.12*COLOR.g);
	col+=vec3(.56,.052,.081)*pow(center,1.4)*(.11+far*.46);
	// Keep distant windows below the moving cars, with a backlit skyline.
	float depth=smoothstep(44.,287.,length(VERTEX));
	float luma=dot(col,vec3(.21,.72,.07));
	col=mix(col,vec3(luma),.28*depth)*mix(.88,.35,depth);
	col+=mix(vec3(.018,.005,.059),vec3(.24,.039,.087),center)*depth*(.48+.52*haze);
	ALBEDO = col*palette.x+(col*vec3(.20,.83,1.07)+col.r*vec3(.0,.2,.62))*palette.y
		+(col*vec3(.74,.43,1.14)+col.g*vec3(.96,.0,.15))*palette.z;
	float district=smoothstep(.11,.42,grid_loss.x*1.6-1.+min(.92,abs(pos.z)*.0029)+.08*sin(floor(pos.x*.052)));
	ALBEDO*=1.-.933*district;
	ALBEDO+=district*vec3(.001,.004,.013);
	ALBEDO*=1.+grid_loss.z*(1.1+.8*sin(pos.y*.12));
}
