uniform sampler2D halo_map: filter_linear,repeat_disable;
uniform float halo_on = 0.0;
uniform float halo_row;
uniform vec3 halo_rows; // incoming row, outgoing row, outgoing power
uniform float halo_city;
uniform int halo_route = 0; // Zero-based race in driving order
uniform float halo_duration;
vec3 city_tint(){
	if(halo_city<.5) return vec3(1.12,.064,.36);
	if(halo_city<1.5) return vec3(.023,.72,1.54);
	if(halo_city<2.5) return vec3(.67,.075,1.62);
	if(halo_city<3.5) return vec3(.017,1.04,.79);
	return vec3(1.1,.18,.021);
}
uniform vec4 halo_hit; // drum, sub, mid percussion, hats
uniform vec4 halo_cue; // beat phase, buildup, drop, drop phase
uniform vec4 grid_loss; // outage amount, beat, power return, local metres
vec4 music_band(float u) {
	float column=(2.5+127.0*clamp(u,0.,1.))/130.;
	vec4 value=textureLod(halo_map,vec2(column,halo_rows.x),0.);
	if(halo_rows.z>0.) value=mix(value,textureLod(halo_map,vec2(column,halo_rows.y),0.),halo_rows.z);
	return value;
}
