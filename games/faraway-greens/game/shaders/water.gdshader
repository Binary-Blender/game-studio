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
uniform float mirror = 0.5;         // how much sky it shows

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
	float foam = 0.0;
	if (depth < 3.5 && dist < 600.0) {         // most of the sea is neither
		// Light dancing on the shallow bed.
		float dance = pow(1.0 - abs(texture(noise_map, world.xz * 0.09 + slope * 0.5 + TIME * 0.02).r * 2.0 - 1.0), 9.0);
		col += shallow * dance * 0.16 * (1.0 - t) * smoothstep(0.2, 1.2, depth) * smoothstep(3.5, 2.0, depth) * smoothstep(140.0, 20.0, dist);

		// Foam: thin lace where each wave runs out on the sand, and torn scraps of the last one.
		float lap = sin(TIME * 0.7 + texture(noise_map, world.xz * 0.02).r * 9.0) * 0.16;
		float lace = texture(noise_map, world.xz * 0.16 + TIME * 0.01).r;
		float fine = texture(noise_map, world.xz * 0.61 - TIME * 0.013).g;
		float torn = lace * 0.6 + fine * 0.4;
		float d = depth + lap;
		float edge = smoothstep(0.34, 0.02, d) * smoothstep(0.25, 0.55, torn + 0.18);
		float scraps = (1.0 - smoothstep(0.0, 0.3, abs(d + lap - 0.95))) * smoothstep(0.52, 0.66, torn);
		foam = clamp(edge * 0.85 + scraps * 0.5, 0.0, 1.0) * smoothstep(600.0, 60.0, dist);
		col = mix(col, vec3(0.82, 0.86, 0.87), foam);
	}

	float fresnel = pow(1.0 - clamp(dot(normalize(VIEW), normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz)), 0.0, 1.0), 4.0);
	ALBEDO = col;
	METALLIC = 0.0;
	SPECULAR = mirror;
	ROUGHNESS = mix(0.09, 0.6, foam);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALPHA = clamp(max(smoothstep(0.0, clear_depth * 0.55, depth) * 0.9 + 0.22 + fresnel * 0.6, foam), 0.0, 1.0) * smoothstep(-0.3, 0.05, depth);
}
