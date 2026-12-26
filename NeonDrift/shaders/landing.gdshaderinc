// Track-space landing point, remaining life, impulse radius. The leading
// front reads during hitstop, even when the player travels 4.4 m per tick.
uniform vec4 slam;
vec3 landing_light(vec2 road, float grain) {
	if (slam.z <= 0.) return vec3(0.);
	float t=1.-slam.z;
	float d=length(road-slam.xy);
	float arc=d-slam.w*(.32+.68*(1.-pow(slam.z,8.)));
	float lip=exp(-abs(arc)*3.8);
	float wake=exp(-abs(arc+1.25)*2.2);
	float pressure=exp(-abs(arc)*.59)*(.36+.64*grain);
	return (vec3(.22,2.6,3.6)*lip+vec3(.012,.56,1.78)*(wake+pressure)
		+vec3(.016,.25,.6)*exp(-d*.38-7.*t))*slam.z;
}
