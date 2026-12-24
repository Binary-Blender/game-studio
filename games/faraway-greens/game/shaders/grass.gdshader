shader_type spatial;
// Standing grass round the camera. One patch of clumps wraps along with the view; each
// clump finds its own place on the land, and lies down on turf, sand, rock, snow and water.
render_mode cull_disabled, world_vertex_coords, diffuse_burley, specular_disabled;

#include "ground.gdshaderinc"

uniform sampler2D height_map : filter_linear, repeat_disable;
uniform sampler2D tone_map : filter_linear, repeat_disable;
uniform sampler2D light_map : filter_linear, repeat_disable;
uniform sampler2D edge_map : filter_linear, repeat_disable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform float half_size = 320.0;
uniform float samples = 641.0;
uniform float sdf_range = 12.0;
uniform float water_level = -1000.0;
uniform float shade_floor = 0.3;
uniform float field = 60.0;            // how wide the patch is
uniform float tall = 0.42;
uniform vec3 grass_low : source_color;
uniform vec3 grass_high : source_color;

varying vec3 tone;
varying vec3 up_view;
varying float sunlit;

float metres(float code) {
	return (code - 0.49804) * 2.0 * sdf_range;
}

void vertex() {
	vec2 home = MODEL_MATRIX[3].xz;
	vec3 part = VERTEX - vec3(home.x, 0.0, home.y);
	vec2 ahead = -INV_VIEW_MATRIX[2].xz;
	ahead /= max(length(ahead), 0.2);
	vec2 centre = CAMERA_POSITION_WORLD.xz + ahead * field * 0.4;
	vec2 at = home + field * floor((centre - home) / field + 0.5);
	vec2 uv = to_map(at, half_size, samples);
	float y = textureLod(height_map, uv, 0.0).r;
	vec2 fine = to_map(at, half_size, 1281.0);
	vec4 baked = textureLod(light_map, fine, 0.0);
	vec4 ground = textureLod(tone_map, fine, 0.0);
	vec4 e = textureLod(edge_map, uv, 0.0);
	vec2 nxz = baked.xy * 2.0 - 1.0;
	float ny = sqrt(max(0.02, 1.0 - dot(nxz, nxz)));
	vec4 mid = textureLod(noise_map, at * 0.031 + 0.37, 1.0);
	float luck = fract(sin(dot(home, vec2(12.9898, 78.233))) * 43758.5453);

	float clear = -max(max(metres(e.r), metres(e.g)), metres(e.b));
	float size = smoothstep(0.02, 0.35, clear) * mix(0.4, 1.0, smoothstep(0.2, 2.4, clear));
	size *= smoothstep(0.45, 0.15, ground.b) * mix(1.0, 0.25, smoothstep(0.3, 0.8, ground.g));
	size *= smoothstep(0.1, 0.6, y - water_level);
	size *= 0.4 + 0.35 * mid.r + 0.5 * luck + 0.45 * ground.r;
	size *= 1.0 - smoothstep(field * 0.34, field * 0.49, distance(at, centre));
	size *= step(max(abs(at.x), abs(at.y)), half_size - 1.0);

	float v = UV.y;
	float gust = sin(TIME * 1.4 + at.x * 0.13 + at.y * 0.09) * 0.6 + sin(TIME * 3.1 + at.x * 0.7 + luck * 6.0) * 0.4;
	float dist = distance(vec3(at.x, y, at.y), CAMERA_POSITION_WORLD);
	vec3 stand = part * vec3(1.0, tall, 1.0) * size;
	stand.xz += vec2(1.0, 0.55) * gust * v * v * 0.09 * size;
	// Never thinner than a pixel or so, or it glitters.
	stand += NORMAL * UV.x * (0.017 + dist * 0.0009) * (1.0 - v * 0.85) * step(0.05, size);
	VERTEX = vec3(at.x, y - 0.03, at.y) + stand;

	vec3 c = wild_tone(grass_low, grass_high, ground.r, mid.r) * ground.a;
	c *= 0.86 + 0.3 * luck;
	c = mix(c, c * vec3(1.35, 1.12, 0.6), step(0.9, fract(luck * 17.0)) * 0.6);    // a dry one here and there
	tone = c * mix(0.6, 1.5, v);
	sunlit = baked.w;
	up_view = (VIEW_MATRIX * vec4(normalize(vec3(nxz.x, ny, nxz.y) + NORMAL.zyx * vec3(0.25, 0.0, -0.25)), 0.0)).xyz;
}

void fragment() {
	ALBEDO = tone;
	ROUGHNESS = 1.0;
	NORMAL = normalize(up_view);
	BACKLIGHT = vec3(sunlit);
}

void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float through = pow(clamp(dot(-LIGHT, VIEW), 0.0, 1.0), 3.0) * 0.6;
	DIFFUSE_LIGHT += (d + through) * ATTENUATION * mix(shade_floor, 1.0, BACKLIGHT.r) * LIGHT_COLOR / PI;
}
