// Shared by the realistic land and the grass standing on it, so the two always match.
// The photographed layers all average MIDDLE; the theme's colours do the rest.
const float MIDDLE = 0.32;
const float LAWN = 0.0;
const float MEADOW = 1.0;
const float STONE = 2.0;
const float SAND = 3.0;
const float SNOW = 4.0;
const float LITTER = 5.0;             // needles, moss and twigs under trees

vec2 to_map(vec2 p, float half_size, float samples) {
	return ((p + half_size) / (half_size * 2.0) * (samples - 1.0) + 0.5) / samples;
}

// Wild grass, from dry (0) to lush (1), as painted by art_src/make_scenery.py.
vec3 wild_tone(vec3 low, vec3 high, float lush, float grain) {
	vec3 c = mix(high, low, smoothstep(0.1, 0.9, lush + (grain - 0.5) * 0.5));
	return mix(c * vec3(1.16, 1.0, 0.74), c, smoothstep(0.0, 0.4, lush));
}

// A canyon's layers of rock at a height. The strip repeats every BEDS metres.
const float BEDS = 96.0;
vec3 bed_colour(sampler2D strip, float y, float wobble) {
	return textureLod(strip, vec2(0.5, (y + (wobble - 0.5) * 3.0) / BEDS), 0.0).rgb;
}
