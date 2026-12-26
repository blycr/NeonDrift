// X retains the light steering wash. YZ is the bank-corrected drift arc.
uniform vec3 drift;

vec2 jet_offset(float z, float age, float wash) {
	// Measure from the bells in metres so layers of different lengths
	// follow one curve. Keep a straight throat and limit the slope at boost.
	float d = max(z - 2.64, 0.);
	return vec2(-drift.x * wash * age * age, 0.) + drift.yz * (d*d / (d+5.8));
}
