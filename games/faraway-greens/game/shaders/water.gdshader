shader_type spatial;
// Sea, lake and river: depth comes straight from the land's height map, so clear
// shallows, the turquoise shelf and the foam line all follow the shore exactly.
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx, shadows_disabled;

uniform sampler2D height_map : filter_linear, repeat_disable;
uniform sampler2D far_height_map : filter_linear, repeat_disable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform float half_size = 320.0;
uniform float samples = 641.0;
uniform float far_half = 1920.0;
uniform float far_samples = 321.0;
uniform vec3 shallow : source_color;
uniform vec3 middle : source_color;
uniform vec3 deep : source_color;
uniform float clear_depth = 9.0;
uniform float wave = 1.0;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float bed(vec2 p) {
	vec2 near = ((p + half_size) / (half_size * 2.0) * (samples - 1.0) + 0.5) / samples;
	vec2 far = ((p + far_half) / (far_half * 2.0) * (far_samples - 1.0) + 0.5) / far_samples;
	float m = step(max(abs(p.x), abs(p.y)), half_size - 1.0);
	return mix(textureLod(far_height_map, far, 0.0).r, textureLod(height_map, near, 0.0).r, m);
}

void fragment() {
	float depth = world.y - bed(world.xz);
	if (depth < -0.4) {
		discard;
	}
	float dist = length(VERTEX);
	vec2 a = texture(noise_map, world.xz * 0.045 + vec2(TIME * 0.012, TIME * 0.007)).ba - 0.5;
	vec2 b = texture(noise_map, world.xz * 0.11 - vec2(TIME * 0.017, -TIME * 0.011)).ba - 0.5;
	vec2 c = texture(noise_map, world.xz * 0.011 + vec2(TIME * 0.004)).ba - 0.5;
	vec2 slope = (a * 0.55 + b * 0.4 * smoothstep(260.0, 30.0, dist) + c * 0.5) * wave;
	vec3 n = normalize(vec3(slope.x, 1.0, slope.y) * vec3(0.55, 1.0, 0.55));

	float t = clamp(depth / clear_depth, 0.0, 1.0);
	vec3 col = mix(shallow, middle, smoothstep(0.0, 0.45, t));
	col = mix(col, deep, smoothstep(0.35, 1.0, t));
	// Light dancing on the shallow bed.
	float dance = pow(1.0 - abs(texture(noise_map, world.xz * 0.09 + slope * 0.5 + TIME * 0.02).r * 2.0 - 1.0), 9.0);
	col += shallow * dance * 0.3 * (1.0 - t) * smoothstep(0.2, 1.2, depth) * smoothstep(140.0, 20.0, dist);

	// Foam: a line at the shore that breathes, and a second one following it out.
	float lap = sin(TIME * 0.7 + texture(noise_map, world.xz * 0.02).r * 9.0) * 0.16;
	float ragged = texture(noise_map, world.xz * 0.16 + TIME * 0.01).r;
	float foam = smoothstep(0.62, 0.1, depth + lap + (ragged - 0.5) * 0.7);
	float ring = 1.0 - smoothstep(0.0, 0.22, abs(depth + lap * 2.0 - 1.15 + (ragged - 0.5) * 0.9));
	foam = clamp(foam + ring * 0.4 * step(0.45, ragged), 0.0, 1.0);
	col = mix(col, vec3(0.96, 0.99, 1.0), foam * 0.9);

	float fresnel = pow(1.0 - clamp(dot(normalize(VIEW), normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz)), 0.0, 1.0), 4.0);
	ALBEDO = col;
	METALLIC = 0.0;
	SPECULAR = 0.5;
	ROUGHNESS = mix(0.09, 0.6, foam);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALPHA = clamp(max(smoothstep(0.0, clear_depth * 0.55, depth) * 0.9 + 0.22 + fresnel * 0.6, foam), 0.0, 1.0) * smoothstep(-0.3, 0.05, depth);
}
