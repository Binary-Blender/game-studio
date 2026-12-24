shader_type spatial;
// Falling water: streaks sliding down a curtain, frayed at the sides.
render_mode cull_disabled, shadows_disabled;

uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform float wide = 1.0;             // in streams' widths, so a broad fall isn't stretched

void fragment() {
	float a = texture(noise_map, vec2(UV.x * 0.9 * wide, UV.y * 0.22 - TIME * 0.32)).r;
	float b = texture(noise_map, vec2(UV.x * 2.3 * wide + 0.4, UV.y * 0.4 - TIME * 0.55)).r;
	float body = a * 0.6 + b * 0.5;
	float sides = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x);
	ALBEDO = mix(vec3(0.55, 0.78, 0.86), vec3(1.0), smoothstep(0.35, 0.7, body));
	ALPHA = clamp(smoothstep(0.2, 0.55, body) * 0.75 + 0.2, 0.0, 1.0) * sides;
	ROUGHNESS = 0.4;
	EMISSION = vec3(0.12, 0.16, 0.18);
}
