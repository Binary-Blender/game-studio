shader_type spatial;
// The smoke standing over a volcano: soft lumps, lit orange from below and by the last sun.
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform vec3 smoke : source_color = vec3(0.2, 0.16, 0.19);
uniform vec3 sunlit : source_color = vec3(0.85, 0.5, 0.4);
uniform vec3 fire : source_color = vec3(1.0, 0.3, 0.05);
uniform vec3 to_sun = vec3(-0.8, 0.3, 0.4);
uniform float reach = 900.0;

varying float age;
varying float luck;

void vertex() {
	// Each lump climbs, swells and leans with the wind, then starts again.
	luck = fract(float(INSTANCE_ID) * 0.61803);
	age = fract(luck + TIME * 0.006 + float(INSTANCE_ID) * 0.037);
	float size = mix(70.0, 330.0, pow(age, 0.7));
	vec3 at = MODEL_MATRIX[3].xyz + vec3(age * age * 620.0, pow(age, 0.72) * reach, -age * 150.0);
	at.xz += (vec2(fract(luck * 7.0), fract(luck * 13.0)) - 0.5) * size * 0.5;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 p = at + (right * VERTEX.x + up * VERTEX.y) * size;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}

void fragment() {
	vec2 q = UV - 0.5;
	float r = length(q) * 2.0;
	float n = texture(noise_map, UV * 0.35 + luck * 3.0 + vec2(0.0, TIME * 0.004)).r;
	float m = texture(noise_map, UV * 0.9 + luck * 5.0).g;
	float body = smoothstep(1.0, 0.3, r + (n - 0.5) * 0.9 + (m - 0.5) * 0.35) * smoothstep(1.0, 0.7, r);
	vec3 sun_view = normalize((VIEW_MATRIX * vec4(to_sun, 0.0)).xyz);
	float side = clamp(dot(vec2(q.x, -q.y) * 2.0, sun_view.xy) * 0.7 + 0.35 + (n - 0.5) * 0.9, 0.0, 1.0);
	vec3 col = mix(smoke, sunlit, side * 0.75);
	col = mix(col, fire, smoothstep(0.16, 0.0, age) * (0.45 + 0.5 * m));
	ALBEDO = col;
	ALPHA = body * smoothstep(0.0, 0.03, age) * smoothstep(1.0, 0.55, age) * 0.85;
}
