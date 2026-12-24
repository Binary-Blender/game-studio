shader_type spatial;
// A sea of cloud seen from above: a slow, lumpy blanket that thins where a crag comes through.
// Lit here rather than by the engine, so the low sun can shine into it.
render_mode blend_mix, unshaded, depth_draw_opaque, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D height_map : filter_linear, repeat_disable;
uniform sampler2D far_height_map : filter_linear, repeat_disable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform float half_size = 320.0;
uniform float samples = 641.0;
uniform float far_half = 1920.0;
uniform float far_samples = 385.0;
uniform vec3 to_sun = vec3(-0.8, 0.3, 0.4);
uniform vec3 lit : source_color = vec3(1.0, 0.8, 0.64);
uniform vec3 dim : source_color = vec3(0.5, 0.45, 0.6);
uniform vec3 haze : source_color = vec3(0.9, 0.7, 0.6);

varying vec3 world;
varying float hump;

float billow(vec2 p) {
	float a = textureLod(noise_map, p * 0.0021 + vec2(TIME * 0.0011, 0.0), 0.0).r;
	float b = textureLod(noise_map, p * 0.0067 + vec2(TIME * 0.0019, TIME * 0.0008) + 0.3, 0.0).r;
	float c = textureLod(noise_map, p * 0.019 - vec2(TIME * 0.0024, 0.0) + 0.7, 0.0).g;
	return a * 0.62 + (1.0 - abs(b * 2.0 - 1.0)) * 0.28 + c * 0.1;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	hump = billow(world.xz);
	float far = smoothstep(3200.0, 900.0, length(world.xz));
	VERTEX.y += (hump - 0.5) * 34.0 * far;
	world.y += (hump - 0.5) * 34.0 * far;
}

float bed(vec2 p) {
	vec2 near = ((p + half_size) / (half_size * 2.0) * (samples - 1.0) + 0.5) / samples;
	vec2 far = ((p + far_half) / (far_half * 2.0) * (far_samples - 1.0) + 0.5) / far_samples;
	float m = step(max(abs(p.x), abs(p.y)), half_size - 1.0);
	return mix(textureLod(far_height_map, far, 0.0).r, textureLod(height_map, near, 0.0).r, m);
}

void fragment() {
	float dist = length(VERTEX);
	float step_ = 9.0 + dist * 0.03;
	float h = billow(world.xz);
	vec3 n = normalize(vec3((h - billow(world.xz + vec2(step_, 0.0))) * 34.0, step_ * 1.25, (h - billow(world.xz + vec2(0.0, step_))) * 34.0));
	float wisp = texture(noise_map, world.xz * 0.043 + vec2(TIME * 0.004, 0.0)).r;
	n = normalize(n + vec3(wisp - 0.5, 0.0, texture(noise_map, world.zx * 0.043).g - 0.5) * 0.2 * smoothstep(500.0, 60.0, dist));
	vec3 sun = normalize(to_sun);
	float d = clamp(dot(n, sun) * 0.62 + 0.42, 0.0, 1.0);
	vec3 look = normalize((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz);
	float toward = pow(clamp(dot(look, sun), 0.0, 1.0), 5.0);
	vec3 col = mix(dim, lit, smoothstep(0.1, 0.85, d) * mix(0.82, 1.0, smoothstep(0.3, 0.6, h)));
	col += lit * toward * 0.5;
	col = mix(col, haze, smoothstep(500.0, 3000.0, dist) * 0.9);
	float deep = max(abs(world.x), abs(world.z)) > far_half - 20.0 ? 60.0 : world.y - bed(world.xz);
	ALBEDO = col;
	ALPHA = smoothstep(0.0, 13.0, deep + (wisp - 0.5) * 7.0) * smoothstep(3.0, 26.0, dist);
}
