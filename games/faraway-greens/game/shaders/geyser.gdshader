shader_type spatial;
// A geyser's column: water flung up in ragged streaks, falling apart into steam at the top.
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform vec3 colour : source_color = vec3(0.95, 0.93, 0.95);
uniform float tall = 30.0;
uniform float power = 0.0;          // 0 asleep, 1 full height
uniform float wide = 1.0;

varying float up;

void vertex() {
	up = clamp(VERTEX.y / tall + 0.5, 0.0, 1.0);
	float grown = max(power, 0.02);
	VERTEX.y = (VERTEX.y + tall * 0.5) * grown - tall * 0.5;
	VERTEX.xz *= mix(0.34, 1.25, pow(up, 1.6)) * wide * (0.9 + 0.1 * sin(up * 23.0 - TIME * 9.0));
	VERTEX.x += up * up * 2.5 * wide;
}

void fragment() {
	float a = texture(noise_map, vec2(UV.x * 2.0, up * 0.7 + TIME * 0.95)).r;
	float b = texture(noise_map, vec2(UV.x * 5.0 + 0.3, up * 1.6 + TIME * 1.7)).r;
	float body = smoothstep(0.22, 0.6, a * 0.6 + b * 0.5 - up * 0.12);
	float edge = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = colour * (0.72 + 0.45 * b);
	ALPHA = body * smoothstep(0.0, 0.45, edge) * smoothstep(1.0, 0.5, up) * smoothstep(0.02, 0.2, power) * 0.92;
}
