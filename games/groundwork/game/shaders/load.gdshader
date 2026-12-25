shader_type spatial;
// A heap being carried: earth, broken concrete, crushed gravel, or some of each.
render_mode diffuse_burley;
uniform sampler2DArray ground_colour : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray ground_shape : filter_linear_mipmap, repeat_enable;
instance uniform float rubble = 0.0;
instance uniform float gravel = 0.0;
varying vec3 at;
void vertex() {
	at = VERTEX;
}
void fragment() {
	vec3 a = texture(ground_colour, vec3(at.xz * 0.5, 1.0)).rgb / 0.13 * vec3(0.15, 0.1, 0.064);
	vec3 b = texture(ground_colour, vec3(at.xz * 0.6, 6.0)).rgb / 0.25 * vec3(0.36, 0.33, 0.29);
	float h = texture(ground_shape, vec3(at.xz * 0.6, 6.0)).b;
	float m = smoothstep(0.35, 0.65, rubble + (h - 0.5) * 0.5 * (1.0 - abs(rubble * 2.0 - 1.0)));
	vec3 g = texture(ground_colour, vec3(at.xz * 0.45, 4.0)).rgb / 0.24 * vec3(0.4, 0.385, 0.36);
	float hg = texture(ground_shape, vec3(at.xz * 0.45, 4.0)).b;
	ALBEDO = mix(mix(a, b, m) * (0.6 + 0.8 * h), g * (0.65 + 0.7 * hg), smoothstep(0.3, 0.7, gravel));
	ROUGHNESS = 0.97;
	SPECULAR = 0.2;
}
