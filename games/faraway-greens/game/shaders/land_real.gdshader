shader_type spatial;
// The land, realistic: photographed grass, rock, sand and snow laid over the same baked
// heights, light and outlines as land.gdshader. Each layer is read close up and again at a
// larger scale far off, so it neither blurs underfoot nor repeats in the distance.
render_mode diffuse_burley, specular_schlick_ggx;

#include "ground.gdshaderinc"

uniform sampler2DArray ground_colour : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray ground_shape : filter_linear_mipmap, repeat_enable;   // normal x, y; height
uniform sampler2D height_map : filter_linear, repeat_disable;
uniform sampler2D tone_map : filter_linear_mipmap, repeat_disable;    // lush; bare earth; rock; shade under trees
uniform sampler2D light_map : filter_linear_mipmap, repeat_disable;   // slope x, z; hollows; sun
uniform sampler2D edge_map : filter_linear, repeat_disable;           // outlines: fairway, green, sand; wear
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform float half_size = 320.0;
uniform float samples = 641.0;
uniform float sdf_range = 12.0;
uniform float water_level = -1000.0;

uniform vec3 earth : source_color;
uniform vec3 grass_low : source_color;
uniform vec3 grass_high : source_color;
uniform vec3 fairway_a : source_color;
uniform vec3 fairway_b : source_color;
uniform vec3 green_a : source_color;
uniform vec3 green_b : source_color;
uniform vec3 rock_a : source_color;
uniform vec3 rock_b : source_color;
uniform vec3 sand_a : source_color;
uniform vec3 trim : source_color;
uniform float earth_layer = 5.0;      // LITTER, or SAND in a desert
uniform sampler2D beds : source_color, filter_linear, repeat_enable;
uniform float banded = 0.0;           // 1: cliffs show their layers
uniform float shade_floor = 0.3;
uniform float ripple = 0.0;            // 1: the wind has combed the bare sand

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float skirt = VERTEX.y;
	world.y = textureLod(height_map, to_map(world.xz, half_size, samples), 0.0).r + skirt;
	VERTEX.y = world.y;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

float metres(float code) {
	return (code - 0.49804) * 2.0 * sdf_range;
}

float inside(float code) {
	float d = metres(code);
	float w = max(fwidth(d), 0.05);
	return smoothstep(-w, w, d);
}

// One layer at two scales: near.x is the close-up repeat (per metre), near.y the far one.
void layer(float i, vec2 p, vec2 dx, vec2 dy, vec2 scale, float far, out vec3 c, out vec3 s) {
	c = vec3(0.0);
	s = vec3(0.5);                       // far off, the lumps are too small to matter
	if (far < 0.99) {
		c += textureGrad(ground_colour, vec3(p * scale.x, i), dx * scale.x, dy * scale.x).rgb * (1.0 - far);
		s = textureGrad(ground_shape, vec3(p * scale.x, i), dx * scale.x, dy * scale.x).rgb;
	}
	if (far > 0.01) {
		vec2 q = vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8) * scale.y;
		vec2 qx = vec2(dx.x * 0.8 - dx.y * 0.6, dx.x * 0.6 + dx.y * 0.8) * scale.y;
		vec2 qy = vec2(dy.x * 0.8 - dy.y * 0.6, dy.x * 0.6 + dy.y * 0.8) * scale.y;
		c += textureGrad(ground_colour, vec3(q, i), qx, qy).rgb * far;
	}
	s = mix(s, vec3(0.5), far);
	c /= MIDDLE;
}

void fragment() {
	vec2 fine = to_map(world.xz, half_size, 1281.0);
	vec4 light = texture(light_map, fine);
	vec4 tone = texture(tone_map, fine);
	vec2 nxz = light.xy * 2.0 - 1.0;
	vec3 n = vec3(nxz.x, sqrt(max(0.02, 1.0 - dot(nxz, nxz))), nxz.y);
	float dist = length(VERTEX);
	vec3 dx = dFdx(world);
	vec3 dy = dFdy(world);
	vec4 mid = texture(noise_map, world.xz * 0.031 + 0.37);
	float far = smoothstep(20.0, 52.0, dist);

	vec4 e = texture(edge_map, to_map(world.xz, half_size, samples));
	float fair = inside(e.r);
	float green = inside(e.g);
	float sand = inside(e.b);
	float played = max(max(fair, green), sand);

	vec3 col = vec3(0.0);
	vec3 bump = vec3(0.0);           // added to the normal, in the world's axes
	float rough = 0.95;
	vec3 c;
	vec3 s;

	// Wild ground: grass, litter and earth where it's bare, stone where it's steep.
	if (played < 0.995) {
		float lumps = 0.5;
		if (tone.b < 0.98) {
			layer(MEADOW, world.xz, dx.xz, dy.xz, vec2(0.27, 0.05), far, c, s);
			col = wild_tone(grass_low, grass_high, tone.r, mid.r) * mix(vec3(1.0), c, 0.9) * mix(0.7, 1.12, s.z);
			bump = vec3(s.x - 0.5, 0.0, s.y - 0.5) * 1.1;
			lumps = s.z;
		}
		if (tone.g > 0.02) {
			layer(earth_layer, world.xz, dx.xz, dy.xz, vec2(0.2, 0.06), far, c, s);
			// Grass keeps to the high spots: the edge is ragged, not a fade.
			float bare = smoothstep(0.3, 0.7, tone.g + (0.5 - lumps) * 0.7 * (1.0 - far));
			col = mix(col, earth * c * mix(0.7, 1.1, s.z), bare);
			bump = mix(bump, vec3(s.x - 0.5, 0.0, s.y - 0.5) * 1.3, bare);
			if (ripple > 0.0) {
				float comb = (world.x * 0.82 + world.z * 0.57 + (mid.r - 0.5) * 2.0 + (mid.g - 0.5) * 0.8) * 9.0;
				float seen = smoothstep(46.0, 9.0, dist) * bare * ripple * smoothstep(0.7, 0.9, n.y);
				bump += vec3(0.82, 0.0, 0.57) * cos(comb) * 0.2 * seen;
				col *= 1.0 + 0.05 * sin(comb) * seen;
			}
		}
		if (tone.b > 0.02) {
			vec2 side = pow(abs(n.xz) + 0.001, vec2(4.0));
			side /= side.x + side.y;
			side = clamp((side - 0.2) / 0.6, 0.0, 1.0);
			float away = clamp(far * 0.6 + 0.4, 0.0, 1.0);
			vec3 rc = vec3(0.0);
			vec3 rs = vec3(0.0);
			if (side.x > 0.0) {
				layer(STONE, world.zy, dx.zy, dy.zy, vec2(0.1, 0.03), away, c, s);
				rc += c * side.x;
				rs += vec3(0.0, s.y - 0.5, s.x - 0.5) * side.x;
			}
			if (side.y > 0.0) {
				layer(STONE, world.xy, dx.xy, dy.xy, vec2(0.1, 0.03), away, c, s);
				rc += c * side.y;
				rs += vec3(s.x - 0.5, s.y - 0.5, 0.0) * side.y;
			}
			vec3 stone = mix(rock_a, rock_b, clamp(mid.g * 1.2 - 0.1, 0.0, 1.0)) * rc;
			stone = mix(stone, stone * vec3(0.9, 1.0, 0.72), smoothstep(0.45, 0.7, mid.b) * 0.6);
			if (banded > 0.5) {
				stone = bed_colour(beds, world.y, mid.r) * rc * (0.8 + 0.4 * mid.g);
			}
			float edge = smoothstep(0.25, 0.75, tone.b + (dot(rc, vec3(0.333)) - 1.0) * 0.35);
			col = mix(col, stone, edge);
			bump = mix(bump, rs * 2.2, edge);
			rough = mix(rough, 0.82, edge);
		}
		col *= mix(0.45, 1.0, smoothstep(-0.2, 0.9, world.y - water_level + (mid.g - 0.5) * 0.6));
		col *= mix(tone.a, 1.0, played);
	}

	{
		// The trodden, shaded edge where long grass meets short.
		float collar = smoothstep(-0.9, 0.1, max(metres(e.r), metres(e.g))) * (1.0 - max(fair, green));
		col *= 1.0 - 0.4 * collar;
		if (fair * (1.0 - green) > 0.005) {
			layer(LAWN, world.xz, dx.xz, dy.xz, vec2(0.3, 0.06), far, c, s);
			vec3 blades = mix(vec3(1.0), c, 0.9);
			// Mown one way and back: soft-edged, and never quite straight.
			float line = world.x * 0.62 + world.z * 0.78 + (mid.r - 0.5) * 0.7;
			float w = fwidth(line) * 0.25;
			float stripe = smoothstep(-0.3 - w, 0.3 + w, sin(line * 0.52));
			stripe = mix(stripe, 0.5, clamp(w * 0.6, 0.0, 1.0));
			vec3 turf = mix(fairway_a, fairway_b, stripe) * (0.86 + 0.28 * tone.r) * (0.9 + 0.2 * e.a) * (0.9 + 0.2 * mid.g);
			col = mix(col, turf * blades * mix(0.86, 1.06, s.z), fair);
			bump = mix(bump, vec3(s.x - 0.5, 0.0, s.y - 0.5) * 0.7, fair);
			rough = mix(rough, 0.86, fair);
		}
		// Greens are cut finer: the same grass, smaller and flatter.
		if (green > 0.005) {
			layer(LAWN, world.xz + 7.3, dx.xz, dy.xz, vec2(0.62, 0.12), far, c, s);
			vec2 cell = vec2(world.x + world.z, world.x - world.z) * 0.21;
			vec2 cw = fwidth(cell) + 0.08;
			vec2 sq = smoothstep(-cw, cw, sin(cell * 3.14159));
			vec3 putting = mix(green_a, green_b, mix(sq.x, 1.0 - sq.x, sq.y)) * (0.93 + 0.14 * mid.g);
			col = mix(col, putting * mix(vec3(1.0), c, 0.6), green);
			bump = mix(bump, vec3(s.x - 0.5, 0.0, s.y - 0.5) * 0.35, green);
			rough = mix(rough, 0.86, green);
		}
		float bank = sand * (1.0 - green);
		if (bank > 0.005) {
			layer(SAND, world.xz, dx.xz, dy.xz, vec2(0.2, 0.05), far, c, s);
			float rake = sin((world.x * 0.8 + world.z * 0.6 + mid.r * 1.6) * 9.0);
			float seen = smoothstep(45.0, 12.0, dist);
			vec3 grit = sand_a * mix(vec3(1.0), c, 0.9) * (0.92 + 0.16 * mid.r) * (1.0 + 0.045 * rake * seen);
			grit *= mix(0.72, 1.0, smoothstep(0.0, 0.7, metres(e.b)));       // the lip's own shade
			col = mix(col, grit, bank);
			bump = mix(bump, vec3(s.x - 0.5 + rake * 0.05 * seen, 0.0, s.y - 0.5) * 1.1, bank);
			rough = mix(rough, 0.95, bank);
		}
		float gd = metres(e.g) + 0.25;
		float gw = fwidth(gd);
		float ring = (1.0 - smoothstep(0.08, 0.2 + gw, abs(gd))) * min(1.0, 0.3 / max(gw, 0.001));
		col = mix(col, trim, ring * 0.7);
	}

	bump += vec3(mid.b - 0.5, 0.0, mid.a - 0.5) * smoothstep(500.0, 60.0, dist) * 0.3 * (1.0 - played * 0.8);
	n = normalize(n + bump * smoothstep(700.0, 100.0, dist));

	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.2;
	AO = light.z;
	AO_LIGHT_AFFECT = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	BACKLIGHT = vec3(light.w);
}

void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float shade = LIGHT_IS_DIRECTIONAL ? mix(shade_floor, 1.0, BACKLIGHT.r) : 1.0;
	DIFFUSE_LIGHT += d * ATTENUATION * shade * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	SPECULAR_LIGHT += pow(clamp(dot(NORMAL, h), 0.0, 1.0), 24.0) * (1.0 - ROUGHNESS) * 0.5 * ATTENUATION * shade * LIGHT_COLOR / PI;
}
