shader_type spatial;
// The backdrop, realistic: everything about it was painted ahead of time by
// art_src/make_scenery.py, so all that's left is one photographed layer for close detail.
render_mode diffuse_burley, specular_disabled;

#include "ground.gdshaderinc"

uniform sampler2D height_map : filter_linear, repeat_disable;
uniform sampler2D colour_map : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D lie_map : filter_linear_mipmap, repeat_disable;     // slope x, z; hollows; sun
uniform sampler2DArray ground_colour : source_color, filter_linear_mipmap, repeat_enable;
uniform float half_size = 1920.0;
uniform float samples = 385.0;
uniform float shade_floor = 0.12;
uniform float hot = 0.0;               // 1: the painting's pure orange is lava, and gives its own light

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float skirt = VERTEX.y;
	world.y = textureLod(height_map, to_map(world.xz, half_size, samples), 0.0).r + skirt;
	VERTEX.y = world.y;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 uv = to_map(world.xz, half_size, 1537.0);
	vec4 lie = texture(lie_map, uv);
	vec2 nxz = lie.xy * 2.0 - 1.0;
	vec3 n = vec3(nxz.x, sqrt(max(0.02, 1.0 - dot(nxz, nxz))), nxz.y);
	vec3 col = texture(colour_map, uv).rgb;
	float steep = smoothstep(0.86, 0.7, n.y);
	vec2 across = abs(n.x) > abs(n.z) ? world.zy : world.xy;
	vec2 p = mix(world.xz, across, step(0.5, steep)) * 0.045;
	vec3 grain = texture(ground_colour, vec3(p, steep > 0.5 ? STONE : MEADOW)).rgb / MIDDLE;
	col *= mix(vec3(1.0), grain, mix(0.55, 0.8, steep) * smoothstep(900.0, 250.0, length(VERTEX)));
	ALBEDO = col;
	if (hot > 0.0) {
		vec3 paint = texture(colour_map, uv).rgb;
		float fire = smoothstep(0.1, 0.4, paint.r - 2.2 * max(paint.g * 0.6, paint.b * 3.0));
		EMISSION = mix(vec3(0.5, 0.02, 0.0), vec3(1.5, 0.3, 0.01), smoothstep(0.2, 0.95, paint.r)) * fire * hot;
		ALBEDO = mix(col, vec3(0.03, 0.015, 0.012), fire);
	}
	ROUGHNESS = 1.0;
	AO = lie.z;
	AO_LIGHT_AFFECT = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	BACKLIGHT = vec3(lie.w);
}

void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += d * mix(shade_floor, 1.0, BACKLIGHT.r) * LIGHT_COLOR / PI;
}
