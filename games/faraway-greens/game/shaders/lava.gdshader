shader_type spatial;
// Lava creeping downhill: plates of black crust with fire in the cracks. UV.y is metres along.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform float power = 1.0;

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * UV2.x, UV.y);
	float mid = 1.0 - abs(UV.x - 0.5) * 2.0;
	float run = TIME * mix(0.35, 1.3, mid);
	vec2 warp = texture(noise_map, p * 0.02 + vec2(0.0, -run * 0.006)).ba - 0.5;
	float a = texture(noise_map, (p + warp * 9.0) * vec2(0.045, 0.026) - vec2(0.0, run * 0.026)).r;
	float b = texture(noise_map, (p + warp * 5.0) * vec2(0.13, 0.08) - vec2(0.0, run * 0.08) + 0.4).r;
	float crack = 1.0 - abs(a * 2.0 - 1.0);
	float fine = 1.0 - abs(b * 2.0 - 1.0);
	float hot = smoothstep(0.7, 1.04, crack * 0.74 + fine * 0.32 + (mid - 0.5) * 0.2);
	hot = max(hot, smoothstep(0.62, 0.9, fine) * smoothstep(0.35, 0.9, mid) * 0.4);
	float beat = 0.9 + 0.1 * sin(TIME * 0.9 + p.y * 0.05);
	vec3 crust = vec3(0.045, 0.026, 0.024) * (0.6 + 0.8 * b) + vec3(0.22, 0.02, 0.0) * smoothstep(0.1, 0.8, crack);
	vec3 fire = mix(vec3(1.0, 0.07, 0.0), vec3(1.7, 0.42, 0.02), smoothstep(0.5, 1.0, hot));
	vec3 col = mix(crust, fire * beat * power, hot);
	ALBEDO = col * mix(0.35, 1.0, smoothstep(0.02, 0.2, mid));
}
