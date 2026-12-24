shader_type sky;
// Three skies in one: a clear one with high wisps, and the Moon's, with stars and a
// full Earth. No TIME here: a sky that changes makes the engine redo its reflections.

uniform vec3 top : source_color;
uniform vec3 middle : source_color;
uniform vec3 horizon : source_color;
uniform vec3 ground : source_color;
uniform vec3 sun_tint : source_color = vec3(1.0, 0.9, 0.7);
uniform float wisps = 0.5;
uniform bool space = false;
uniform vec3 earth_dir = vec3(-0.9, 0.25, -0.2);
uniform float earth_size = 0.17;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float stars(vec3 d, float scale, float share) {
	vec3 p = d * scale;
	vec3 cell = floor(p);
	float h = hash(cell);
	vec3 at = vec3(hash(cell + 1.3), hash(cell + 2.7), hash(cell + 4.1)) * 0.6 + 0.2;
	return step(1.0 - share, h) * smoothstep(0.16, 0.0, length(fract(p) - at)) * (0.35 + 0.65 * hash(cell + 9.2));
}

float globe_noise(vec3 q, float scale) {
	// The same noise from three sides, blended: no seams, no poles.
	vec3 w = pow(abs(q), vec3(3.0));
	w /= w.x + w.y + w.z;
	return textureLod(noise_map, q.yz * scale, 0.0).r * w.x + textureLod(noise_map, q.xz * scale + 0.3, 0.0).r * w.y + textureLod(noise_map, q.xy * scale + 0.6, 0.0).r * w.z;
}

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col;
	vec3 sun = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 1.0, 0.0);
	float toward = max(0.0, dot(d, sun));
	if (space) {
		col = vec3(0.004, 0.005, 0.011);
		vec3 band_n = normalize(vec3(0.35, 0.75, 0.55));
		float band = exp(-pow(dot(d, band_n) * 3.2, 2.0));
		float dust = globe_noise(d, 0.7);
		col += vec3(0.03, 0.028, 0.05) * band * smoothstep(0.4, 0.95, dust) + vec3(0.006, 0.006, 0.012) * band;
		col += vec3(1.0, 0.97, 0.92) * (stars(d, 120.0, 0.07 + band * 0.12) * 0.8 + stars(d, 70.0, 0.06) * 1.2 + stars(d, 34.0, 0.03) * 2.2);
		vec3 e = normalize(earth_dir);
		float along = dot(d, e);
		float r = length(d - e * along) / earth_size;
		if (along > 0.0 && r < 1.35) {
			vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), e));
			vec3 over = cross(e, side);
			vec2 q = vec2(dot(d, side), dot(d, over)) / earth_size;
			if (r < 1.0) {
				vec3 n = vec3(q, sqrt(1.0 - r * r));
				vec3 s = normalize(vec3(dot(sun, side), dot(sun, over), 0.75));
				float day = clamp(dot(n, s) * 1.1 + 0.12, 0.0, 1.0);
				vec3 p = vec3(n.x * 0.92 + n.y * 0.39, n.y * 0.92 - n.x * 0.39, n.z);
				float land = smoothstep(0.5, 0.56, globe_noise(p, 0.33) + (globe_noise(p, 1.3) - 0.5) * 0.25);
				vec3 sea = mix(vec3(0.01, 0.06, 0.22), vec3(0.03, 0.2, 0.42), n.z);
				vec3 soil = mix(vec3(0.05, 0.16, 0.05), vec3(0.4, 0.3, 0.16), globe_noise(p, 0.9));
				vec3 face = mix(sea, soil, land);
				face = mix(face, vec3(0.9), smoothstep(0.8, 0.92, abs(p.y) + (globe_noise(p, 1.5) - 0.5) * 0.2));
				float cloud = smoothstep(0.5, 0.72, globe_noise(vec3(p.x, p.y * 1.9, p.z), 0.6) * 0.65 + globe_noise(p, 1.9) * 0.4);
				face = mix(face, vec3(0.95, 0.97, 1.0), cloud * 0.85);
				float rim = pow(1.0 - n.z, 3.0);
				col = face * day * 1.5 + vec3(0.2, 0.5, 1.0) * rim * day * 1.3;
				col = mix(col, vec3(0.0), smoothstep(0.985, 1.0, r) * 0.3);
			}
			col += vec3(0.15, 0.4, 0.95) * exp(-max(r - 1.0, 0.0) * 16.0) * 0.45 * step(1.0, r);
		}
		col += vec3(1.0, 0.97, 0.9) * (smoothstep(0.99955, 0.9997, toward) * 30.0 + pow(toward, 900.0) * 1.2 + pow(toward, 60.0) * 0.05);
	} else {
		float t = clamp(h, 0.0, 1.0);
		col = mix(horizon, middle, smoothstep(0.0, 0.22, t));
		col = mix(col, top, smoothstep(0.12, 0.75, t));
		col = mix(col, ground, smoothstep(0.0, -0.12, h));
		col += sun_tint * (pow(toward, 7.0) * 0.13 + pow(toward, 90.0) * 0.28) * smoothstep(-0.1, 0.1, h);
		col += sun_tint * smoothstep(0.9993, 0.9997, toward) * 9.0;
		if (h > 0.015) {
			vec2 p = d.xz / (h + 0.16);
			float a = textureLod(noise_map, p * vec2(0.055, 0.15), 0.0).r;
			float b = textureLod(noise_map, p * vec2(0.17, 0.4) + 0.3, 0.0).r;
			float wisp = smoothstep(0.52, 0.9, a * 0.72 + b * 0.42) * smoothstep(0.015, 0.3, h);
			col = mix(col, vec3(1.0, 0.99, 0.97), wisp * wisps);
		}
	}
	COLOR = col;
}
