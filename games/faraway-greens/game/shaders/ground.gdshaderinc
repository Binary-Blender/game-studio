// Shared by the realistic land and the grass standing on it, so the two always match.
// The photographed layers all average MIDDLE; the theme's colours do the rest.
const float MIDDLE = 0.32;
const float LAWN = 0.0;
const float MEADOW = 1.0;
const float STONE = 2.0;
const float SAND = 3.0;
const float SNOW = 4.0;

vec2 to_map(vec2 p, float half_size, float samples) {
	return ((p + half_size) / (half_size * 2.0) * (samples - 1.0) + 0.5) / samples;
}

// Wild grass from two sizes of noise: sweeps of green and straw, thinning with height.
vec3 wild_tone(vec3 low, vec3 high, vec3 earth, vec4 mid, vec4 wide, float y, float snow_line) {
	vec3 c = mix(low, high, clamp(mid.r * 0.9 + wide.r * 1.1 - 0.5, 0.0, 1.0));
	c = mix(c, c * vec3(1.2, 0.98, 0.7), smoothstep(0.52, 0.8, wide.b));
	return mix(c, earth * 0.8, smoothstep(snow_line * 0.45, snow_line, y + mid.r * 30.0) * 0.6);
}
