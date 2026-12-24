shader_type spatial;
// Glacier ice: blue where it's deep, white where the weather has crazed it.
render_mode diffuse_burley, specular_schlick_ggx;

#include "ground.gdshaderinc"

uniform sampler2DArray ground_colour : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;

varying vec3 world;
varying vec3 facing;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 w = pow(abs(normalize(facing)), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 grit = texture(ground_colour, vec3(world.zy * 0.09, STONE)).rgb * w.x + texture(ground_colour, vec3(world.xz * 0.09, STONE)).rgb * w.y + texture(ground_colour, vec3(world.xy * 0.09, STONE)).rgb * w.z;
	float g = dot(grit, vec3(0.333)) / MIDDLE;
	float bands = texture(noise_map, vec2((world.x + world.z) * 0.004, world.y * 0.035)).r;
	float cloud = texture(noise_map, world.zy * 0.021 + world.x * 0.01).g;
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.0);
	vec3 deep = mix(vec3(0.03, 0.2, 0.36), vec3(0.16, 0.48, 0.62), bands);
	float snow = smoothstep(0.35, 0.85, facing.y + (cloud - 0.5) * 0.7);
	vec3 col = mix(deep, vec3(0.62, 0.78, 0.86), clamp(smoothstep(0.75, 1.35, g) * 0.65 + rim * 0.35, 0.0, 1.0));
	ALBEDO = mix(col, vec3(0.86, 0.9, 0.95), snow);
	EMISSION = deep * 0.14 * (1.0 - snow);
	ROUGHNESS = mix(0.24, 0.85, max(snow, smoothstep(0.9, 1.3, g) * 0.6));
	SPECULAR = 0.5;
}
