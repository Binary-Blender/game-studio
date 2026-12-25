shader_type spatial;
// Brown river water: how deep it is comes from the site's height map, so it creeps up the bank
// and round every heap. `spread` is the flood coming through a break (x, z, how far).
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx, shadows_disabled;

uniform sampler2D height_map : filter_linear, repeat_disable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform vec2 size = vec2(160.0, 112.0);
uniform float line = 30.0;            // the crest of the levee: no water past it
uniform bool still = false;            // pools: they don't flow, and there are none off the site
uniform vec3 spread = vec3(0.0);
uniform vec3 thin : source_color = vec3(0.33, 0.27, 0.18);
uniform vec3 deep : source_color = vec3(0.12, 0.12, 0.095);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = world.xz / size;
	bool on = at.x > 0.0 && at.x < 1.0 && at.y > 0.0 && at.y < 1.0;
	float depth = on ? world.y - textureLod(height_map, at, 0.0).r : still ? -1.0 : (world.z < 19.0 ? 3.0 : (world.z < 27.0 ? world.y + 0.4 : -1.0));
	vec4 mid = texture(noise_map, world.xz * 0.02);
	if (spread.z > 0.0) {
		float d = length(world.xz - spread.xy) - spread.z + (mid.r - 0.5) * 12.0;
		if (d > 0.0 || world.z < line - 1.0) {
			discard;
		}
	} else if (world.z > line) {
		discard;
	}
	if (depth < 0.0) {
		discard;
	}
	float dist = length(VERTEX);
	float flow = TIME * (still ? 0.004 : 0.05);
	vec2 a = texture(noise_map, world.xz * vec2(0.03, 0.06) - vec2(flow, 0.0)).rg - 0.5;
	vec2 b = texture(noise_map, world.xz * vec2(0.1, 0.16) - vec2(flow * 2.2, flow * 0.4)).gb - 0.5;
	vec2 slope = (a * 0.55 + b * 0.35 * smoothstep(200.0, 30.0, dist)) * (still ? 0.22 : 1.0);
	vec3 n = normalize(vec3(slope.x * 0.5, 1.0, slope.y * 0.5));
	float t = smoothstep(0.0, still ? 0.25 : 1.6, depth);
	vec3 col = mix(thin * (still ? 0.38 : 1.0), deep * (still ? 0.55 : 1.0), t) * (0.85 + 0.35 * mid.g);
	float scum = texture(noise_map, world.xz * vec2(0.05, 0.12) - vec2(flow * 1.2, 0.0)).b;
	float foam = smoothstep(0.62, 0.75, scum + a.x * 0.3) * 0.35 + smoothstep(0.16, 0.02, depth) * 0.4 * smoothstep(0.35, 0.6, scum);
	foam *= still ? 0.25 : 1.0;
	col = mix(col, vec3(0.55, 0.52, 0.45), foam);
	ALBEDO = col;
	ROUGHNESS = mix(still ? 0.04 : 0.12, 0.7, foam);
	SPECULAR = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALPHA = clamp(smoothstep(0.0, still ? 0.09 : 0.35, depth) * 0.95 + foam * 0.4, 0.0, 1.0);
}
