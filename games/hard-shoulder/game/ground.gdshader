shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The whole ground: desert, gravel shoulders, a worn four-lane highway.
// Two meshes share it. The big plane under everything sets desert_only. The road is a
// ribbon that follows the bends; its UV is (s, d), distance along the road and offset
// across it (see sim/road.gd), and its outer edge is plain desert, so the two meet with
// no seam. Textures and noise are looked up in world space.

uniform sampler2D noise_big : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_fine : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float road_half = 7.2;
uniform float shoulder = 10.0;
uniform bool desert_only = false;
uniform vec3 sand_a : source_color = vec3(0.78, 0.6, 0.42);
uniform vec3 sand_b : source_color = vec3(0.62, 0.45, 0.31);
uniform vec3 gravel : source_color = vec3(0.6, 0.53, 0.45);
uniform vec3 asphalt : source_color = vec3(0.16, 0.155, 0.15);
uniform vec3 paint_white : source_color = vec3(0.86, 0.84, 0.78);
uniform vec3 paint_yellow : source_color = vec3(0.88, 0.68, 0.2);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Both meshes are flat and unrotated: one tangent frame for the world-space normal map.
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

float band(float v, float c, float w) {
	return 1.0 - smoothstep(w * 0.5, w * 0.5 + 0.03, abs(v - c));
}

void fragment() {
	vec2 p = wpos.xz;
	float rs = UV.x;                         // along the road
	float rd = desert_only ? 1000.0 : UV.y;  // across it
	float z = abs(rd);
	float big = texture(noise_big, p * 0.004).r;
	float mid = texture(noise_big, p * 0.03 + 0.37).r;
	float fine = texture(noise_fine, p * 0.35).r;
	float grain = texture(noise_fine, p * 2.1).r;

	// Desert: two sands, wind ripples, darker scrub patches.
	vec3 sand = mix(sand_b, sand_a, smoothstep(0.3, 0.7, big));
	float ripple = sin(p.x * 1.6 + p.y * 0.55 + mid * 9.0) * 0.5 + 0.5;
	sand *= 0.93 + 0.07 * ripple;
	sand *= 0.88 + 0.2 * grain;
	sand = mix(sand, sand * vec3(0.86, 0.84, 0.76), smoothstep(0.6, 0.8, mid) * 0.5);
	float rough = 0.95;

	// Gravel shoulder with a ragged edge into the sand.
	float edge = shoulder + (fine - 0.5) * 1.2;
	float on_gravel = 1.0 - smoothstep(edge - 0.25, edge + 0.25, z);
	float pebble = texture(noise_fine, p * 5.3 + 1.7).r;
	vec3 grav = gravel * (0.7 + 0.6 * pebble) * (0.92 + 0.16 * fine);
	vec3 col = mix(sand, grav, on_gravel);

	// Asphalt: patches, tyre-worn lanes, cracks.
	float on_road = 1.0 - smoothstep(road_half - 0.05, road_half + 0.05 + (fine - 0.5) * 0.25, z);
	vec3 tar = asphalt * (0.85 + 0.3 * fine) * (0.9 + 0.15 * grain);
	tar = mix(tar, tar * 0.7, smoothstep(0.58, 0.6, mid) * 0.8);          // patch repairs
	float lane = fract((rd + 7.2) / 3.6);
	float worn = band(lane, 0.25, 0.12) + band(lane, 0.75, 0.12);
	tar = mix(tar, tar * 0.78, worn * 0.6);
	float crack = 1.0 - smoothstep(0.0, 0.012, abs(texture(noise_big, p * 0.09 + 3.1).r - 0.5));
	tar = mix(tar, vec3(0.05), crack * 0.8);
	// Sand drifting over the edges.
	float drift = smoothstep(road_half - 1.8, road_half, z) * smoothstep(0.45, 0.8, big + mid * 0.4);
	tar = mix(tar, sand * 0.9, drift * 0.7);

	// Markings: double yellow centre, dashed lane lines, solid edges. Faded in places.
	float fade = smoothstep(0.25, 0.6, fine + mid * 0.3) * (0.7 + 0.3 * grain);
	float yellow = band(rd, 0.18, 0.12) + band(rd, -0.18, 0.12);
	float dash = step(0.5, fract(rs / 12.0)) * (band(z, 3.6, 0.14));
	float edgel = band(z, road_half - 0.3, 0.18);
	tar = mix(tar, paint_yellow, clamp(yellow, 0.0, 1.0) * fade);
	tar = mix(tar, paint_white, clamp(dash + edgel, 0.0, 1.0) * fade);
	float paint_mask = clamp(yellow + dash + edgel, 0.0, 1.0) * fade;

	col = mix(col, tar, on_road);
	rough = mix(rough, mix(0.88, 0.55, paint_mask), on_road);
	ALBEDO = col;
	ROUGHNESS = rough;
	NORMAL_MAP = texture(noise_normal, p * mix(0.25, 0.6, on_road)).rgb;
	NORMAL_MAP_DEPTH = mix(0.9, 0.35, on_road);
}
