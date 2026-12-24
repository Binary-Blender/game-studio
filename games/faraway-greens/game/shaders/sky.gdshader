shader_type sky;
// A clear sky with high wisps. No TIME here: a sky that changes makes the engine redo its reflections.

uniform vec3 top : source_color;
uniform vec3 middle : source_color;
uniform vec3 horizon : source_color;
uniform vec3 ground : source_color;
uniform vec3 sun_tint : source_color = vec3(1.0, 0.9, 0.7);
uniform float wisps = 0.5;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col;
	vec3 sun = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 1.0, 0.0);
	float toward = max(0.0, dot(d, sun));
	float t = clamp(h, 0.0, 1.0);
	col = mix(horizon, middle, smoothstep(0.0, 0.22, t));
	col = mix(col, top, smoothstep(0.12, 0.75, t));
	col = mix(col, ground, smoothstep(0.0, -0.12, h));
	col += sun_tint * (pow(toward, 7.0) * 0.13 + pow(toward, 90.0) * 0.28) * smoothstep(-0.1, 0.1, h);
	col += sun_tint * smoothstep(0.9993, 0.9997, toward) * 9.0;
	if (h > 0.015) {
		vec2 p = d.xz / (h + 0.16);
		float a = textureLod(noise_map, p * vec2(0.055, 0.15), 0.0).r;
		float b = textureLod(noise_map, p * vec2(0.17, 0.4) + 0.3, 0.0).r;
		float wisp = smoothstep(0.52, 0.9, a * 0.72 + b * 0.42) * smoothstep(0.015, 0.3, h);
		col = mix(col, vec3(1.0, 0.99, 0.97), wisp * wisps);
	}
	COLOR = col;
}
