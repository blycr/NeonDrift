shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float blink;
varying vec2 panel;
void vertex(){ panel = VERTEX.xy; }
void fragment(){
	vec2 p = panel;
	float side = abs(p.x);
	float u = fract((side-p.y*.65)*1.32);
	float stripe = smoothstep(.04,.09,u)*(1.-smoothstep(.48,.53,u));
	vec3 pink = vec3(1.99,.003,.29);
	vec3 col = mix(vec3(.13,.003,.051),pink*.70,stripe);
	col *= .74 + .26*cos(p.y*124.);
	col += pink*.58*pow(abs(UV.y-.5)*2.,6.);
	vec2 border = min(UV,1.-UV);
	if (border.x<.012 || border.y<.041){col = vec3(2.65,.095,.39);}
	float badge = max(abs(p.y),side*.8+abs(p.y)*.37);
	col = mix(col,vec3(.014,.002,.034),1.-smoothstep(.64,.68,badge));
	float icon = abs(abs(p.y)-side);
	col += (1.-smoothstep(.052,.069,icon))*(1.-smoothstep(.31,.33,side))*vec3(3.,.73,.35)*(1.+blink*.46);
	ALBEDO = col;
}
