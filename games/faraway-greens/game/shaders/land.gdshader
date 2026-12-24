shader_type spatial;
// The ground, near and far. The mesh is a flat grid; height, normals, shade and turf
// outlines all come from maps baked by art_src/make_courses.py, so a whole landscape
// costs a few grids and one material. No discard in here: it would make the chip shade
// ground that's hidden behind other ground, and that once cost 3 ms a frame.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D height_map : filter_linear, repeat_disable;
uniform sampler2D light_map : filter_linear_mipmap, repeat_disable;   // normal x, z; occlusion; sun
uniform sampler2D edge_map : filter_linear, repeat_disable;           // outlines: fairway, green, sand; wear
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform float half_size = 320.0;
uniform float samples = 641.0;
uniform float sdf_range = 12.0;
uniform bool far_land = false;
uniform int theme = 0;                // 0 alpine, 1 tropic, 2 lunar
uniform float water_level = -1000.0;

uniform vec3 grass_low : source_color;
uniform vec3 grass_high : source_color;
uniform vec3 fairway_a : source_color;
uniform vec3 fairway_b : source_color;
uniform vec3 green_a : source_color;
uniform vec3 green_b : source_color;
uniform vec3 rock_a : source_color;
uniform vec3 rock_b : source_color;
uniform vec3 sand_a : source_color;
uniform vec3 top_a : source_color;    // snow, or the brightest dust
uniform float snow_line = 90.0;
uniform vec3 trim : source_color;     // the line round a green
uniform float trim_glow = 0.0;
uniform float shade_floor = 0.3;

varying vec3 world;

vec2 map_uv(vec2 p) {
	return ((p + half_size) / (half_size * 2.0) * (samples - 1.0) + 0.5) / samples;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float skirt = VERTEX.y;               // below zero on a tile's hanging edge
	world.y = textureLod(height_map, map_uv(world.xz), 0.0).r + skirt;
	VERTEX.y = world.y;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

// A smooth 0..1 step at an outline, as sharp as the pixel allows.
float inside(float code) {
	float d = (code - 0.49804) * 2.0 * sdf_range;
	float w = max(fwidth(d), 0.05);
	return smoothstep(-w, w, d);
}

void fragment() {
	vec4 light = texture(light_map, map_uv(world.xz));
	vec2 nxz = light.xy * 2.0 - 1.0;
	vec3 n = vec3(nxz.x, sqrt(max(0.02, 1.0 - dot(nxz, nxz))), nxz.y);
	float dist = length(VERTEX);

	// Three sizes of the same noise: grain, patches, sweeps.
	vec4 fine = texture(noise_map, world.xz * 0.21);
	vec4 mid = texture(noise_map, world.xz * 0.031 + 0.37);
	vec4 wide = texture(noise_map, world.xz * 0.0043 + 0.11);
	float side = world.y * 0.13;
	float strata = texture(noise_map, vec2(dot(world.xz, vec2(0.7, 0.7)) * 0.02, side)).r;

	float up = n.y + (mid.r - 0.5) * 0.22;
	vec3 col;
	float rough = 0.92;
	float detail = 1.0;

	if (theme == 2) {
		col = mix(rock_a, rock_b, clamp(wide.r * 0.9 + mid.r * 0.5 - 0.2, 0.0, 1.0));
		col = mix(col, top_a, smoothstep(0.62, 0.8, wide.g) * 0.55);
		// A dusting of pits at walking distance.
		float pits = smoothstep(0.63, 0.72, texture(noise_map, world.xz * 0.075 + 0.6).g);
		col *= 1.0 - 0.22 * pits * smoothstep(160.0, 20.0, dist);
		detail = 1.4;
	} else {
		col = mix(grass_low, grass_high, clamp(mid.r * 0.8 + wide.r * 0.9 - 0.35, 0.0, 1.0));
		col *= 0.86 + 0.28 * fine.r;
		if (theme == 0) {
			// Meadows brown and thin out with height; trees read as dark speckle far off.
			col = mix(col, rock_b * 0.75, smoothstep(snow_line * 0.45, snow_line, world.y + mid.r * 30.0) * 0.6);
			float woods = smoothstep(0.42, 0.62, wide.g + mid.g * 0.25) * smoothstep(snow_line * 1.1, snow_line * 0.55, world.y);
			if (far_land) {
				col = mix(col, vec3(0.035, 0.085, 0.045), woods * 0.85 * smoothstep(0.55, 0.8, n.y));
			}
		}
		vec3 stone = mix(rock_a, rock_b, clamp(strata * 1.3 - 0.15, 0.0, 1.0)) * (0.8 + 0.4 * fine.g);
		float bare = 1.0 - smoothstep(0.66, 0.8, up);
		col = mix(col, stone, bare);
		if (theme == 0) {
			float snow = smoothstep(snow_line - 14.0, snow_line + 22.0, world.y + (mid.r - 0.5) * 60.0) * smoothstep(0.5, 0.72, up);
			col = mix(col, top_a, snow);
			rough = mix(rough, 0.6, snow);
		} else {
			float beach = 1.0 - smoothstep(1.3, 2.3, world.y - water_level + (mid.r - 0.5) * 1.4);
			vec3 shore = sand_a * (0.9 + 0.2 * fine.r);
			shore *= mix(0.62, 1.0, smoothstep(-0.1, 0.7, world.y - water_level + (mid.g - 0.5) * 0.5));
			col = mix(col, shore, beach);
			detail = mix(1.0, 0.4, beach);
		}
	}

	vec3 glow = vec3(0.0);
	if (!far_land) {
		vec4 e = texture(edge_map, map_uv(world.xz));
		float fair = inside(e.r);
		float green = inside(e.g);
		float sand = inside(e.b);
		// Mown stripes, softened before they get finer than a pixel.
		float s = world.x * 0.62 + world.z * 0.78;
		float w = fwidth(s) * 0.25;
		float stripe = smoothstep(-0.12 - w, 0.12 + w, sin(s * 0.52)) ;
		stripe = mix(stripe, 0.5, clamp(w * 0.6, 0.0, 1.0));
		vec3 turf = mix(fairway_a, fairway_b, stripe) * (0.93 + 0.14 * fine.r) * (0.94 + 0.12 * e.a);
		vec2 cell = vec2(world.x + world.z, world.x - world.z) * 0.21;
		vec2 cw = fwidth(cell) + 0.03;
		vec2 sq = smoothstep(-cw, cw, sin(cell * 3.14159));
		float check = mix(sq.x, 1.0 - sq.x, sq.y);
		vec3 putting = mix(green_a, green_b, check) * (0.97 + 0.06 * fine.r);
		// A darker collar where the turf meets the wild.
		float collar = smoothstep(0.0, 1.0, (e.r - 0.49804) * 2.0 * sdf_range + 1.0) * (1.0 - fair);
		col = mix(col, col * 0.72, collar);
		col = mix(col, turf, fair);
		detail = mix(detail, 0.25, max(fair, green));
		rough = mix(rough, 0.8, max(fair, green));
		vec3 grit = sand_a * (0.92 + 0.16 * fine.r) * (0.96 + 0.08 * sin(world.x * 5.0 + world.z * 3.0 + mid.r * 9.0) * smoothstep(60.0, 10.0, dist));
		col = mix(col, grit, sand);
		col = mix(col, putting, green);
		// Lines as thin as these must dim, not sparkle, once they're finer than a pixel.
		float gd = (e.g - 0.49804) * 2.0 * sdf_range + 0.25;
		float gw = fwidth(gd);
		float line = (1.0 - smoothstep(0.10, 0.26 + gw, abs(gd))) * min(1.0, 0.35 / max(gw, 0.001));
		col = mix(col, trim, line * 0.85);
		glow = trim * line * trim_glow;
		if (theme == 2) {
			float fd = (e.r - 0.49804) * 2.0 * sdf_range + 0.2;
			float fw = fwidth(fd);
			float rim = (1.0 - smoothstep(0.08, 0.22 + fw, abs(fd))) * min(1.0, 0.3 / max(fw, 0.001));
			glow += vec3(0.1, 0.65, 0.8) * rim * trim_glow * 0.6 * (1.0 - green);
		}
	}

	// Grain in the surface, only where it can be seen.
	vec2 bump = (vec2(fine.b, fine.a) - 0.5) * detail * smoothstep(90.0, 8.0, dist) * 0.55;
	bump += (vec2(mid.b, mid.a) - 0.5) * detail * smoothstep(500.0, 60.0, dist) * 0.45;
	n = normalize(n + vec3(bump.x, 0.0, bump.y));

	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.22;
	EMISSION = glow;
	AO = light.z;
	AO_LIGHT_AFFECT = 0.25;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	// Shade cast by the land itself, worked out in the bake.
	BACKLIGHT = vec3(light.w);
}

void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	// The land's own shade is never total, or a fairway behind a hill goes black.
	float shade = LIGHT_IS_DIRECTIONAL ? mix(shade_floor, 1.0, BACKLIGHT.r) : 1.0;
	DIFFUSE_LIGHT += d * ATTENUATION * shade * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	SPECULAR_LIGHT += pow(clamp(dot(NORMAL, h), 0.0, 1.0), 24.0) * (1.0 - ROUGHNESS) * 0.5 * ATTENUATION * shade * LIGHT_COLOR / PI;
}
