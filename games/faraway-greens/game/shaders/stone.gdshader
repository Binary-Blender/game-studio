shader_type spatial;
// Loose rocks wearing the same photographed stone as the cliffs, with moss on top.
render_mode diffuse_burley, specular_schlick_ggx;

#include "ground.gdshaderinc"

uniform sampler2DArray ground_colour : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 rock_a : source_color;
uniform vec3 rock_b : source_color;
uniform vec3 moss : source_color;

varying vec3 world;
varying vec3 facing;
varying float luck;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	luck = fract(sin(dot(at.xz, vec2(12.9898, 78.233))) * 43758.5453);
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 w = pow(abs(normalize(facing)), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 c = texture(ground_colour, vec3(world.zy * 0.35, STONE)).rgb * w.x;
	c += texture(ground_colour, vec3(world.xz * 0.35, STONE)).rgb * w.y;
	c += texture(ground_colour, vec3(world.xy * 0.35, STONE)).rgb * w.z;
	c /= MIDDLE;
	float grown = smoothstep(0.55, 0.95, facing.y + (c.g - 1.0) * 0.35) * 0.75 * step(0.3, luck);
	ALBEDO = mix(mix(rock_a, rock_b, luck) * c, moss * (0.6 + 0.4 * c), grown);
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
}
