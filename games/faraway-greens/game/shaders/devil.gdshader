shader_type spatial;
// A dust devil: a leaning funnel of blown sand, drawn as two spinning skins.
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform vec3 dust : source_color = vec3(0.93, 0.72, 0.52);
uniform float height = 62.0;
uniform float speed = 1.0;

varying float up;

void vertex() {
	up = clamp(VERTEX.y / height + 0.5, 0.0, 1.0);
	float wide = mix(0.2, 1.0, pow(up, 1.4)) + 0.35 * smoothstep(0.1, 0.0, up);
	VERTEX.xz *= wide * (0.92 + 0.08 * sin(up * 17.0 - TIME * 3.0));
	VERTEX.x += sin(up * 3.0 + TIME * 0.7) * 3.2 * up;
	VERTEX.z += cos(up * 2.6 + TIME * 0.55) * 2.6 * up;
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 + TIME * 0.55 * speed + up * 0.8, up * 1.3 - TIME * 0.16);
	float a = texture(noise_map, p).r;
	float b = texture(noise_map, p * vec2(3.0, 2.0) + 0.4).r;
	float body = smoothstep(0.24, 0.62, a * 0.65 + b * 0.45);
	float edge = abs(dot(normalize(NORMAL), normalize(VIEW)));     // thin where the skin turns away
	ALBEDO = dust * (0.55 + 0.75 * b);
	ALPHA = body * smoothstep(0.0, 0.5, edge) * smoothstep(1.0, 0.55, up) * smoothstep(0.0, 0.03, up) * 0.9;
}
