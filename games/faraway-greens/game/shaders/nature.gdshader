shader_type spatial;
// Trees, bushes, grass, flowers and rocks: colours come in the vertices (sway in the
// alpha), each one leans a little on the wind, and leaves let some sun through.
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform float sway = 1.0;
uniform float leaf = 1.0;             // 1 leaves, 0 stone
uniform float tint_spread = 0.25;
uniform vec3 tint : source_color = vec3(1.0);
uniform bool petals = false;
uniform float glow = 0.0;
uniform float size = 1.0;
uniform float fade_from = 100000.0;   // small things shrink away with distance
uniform float upright = 0.0;          // light grass like the ground it stands on

varying float luck;
varying vec3 up_view;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	luck = fract(sin(dot(at.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float gust = sin(TIME * 1.3 + at.x * 0.06 + at.z * 0.045) * 0.6 + sin(TIME * 2.9 + at.x * 0.31 + luck * 6.0) * 0.4;
	vec3 push = (vec4(1.0, 0.0, 0.55, 0.0) * MODEL_MATRIX).xyz;
	VERTEX += push * gust * COLOR.a * sway * 0.1;
	float d = distance(at, CAMERA_POSITION_WORLD);
	VERTEX *= size * (1.0 - smoothstep(fade_from * 0.65, fade_from, d));
	up_view = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(1.75));    // painted by eye, so not quite linear
	if (petals && min(c.r, min(c.g, c.b)) > 0.85) {
		c = luck < 0.3 ? vec3(0.95, 0.9, 0.95) : luck < 0.55 ? vec3(0.85, 0.35, 0.75) : luck < 0.8 ? vec3(1.0, 0.75, 0.12) : vec3(0.32, 0.4, 0.95);
	} else {
		c *= tint * (1.0 + (luck - 0.5) * tint_spread * 2.0);
		c = mix(c, c.grb * vec3(1.2, 0.9, 0.8), (fract(luck * 7.0) - 0.5) * tint_spread * 0.5 * leaf);
	}
	ALBEDO = c;
	ROUGHNESS = 0.95;
	EMISSION = c * glow;
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normalize(mix(n, up_view, upright));
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float wrap = clamp((facing + 0.35 * leaf) / (1.0 + 0.35 * leaf), 0.0, 1.0);
	float through = pow(clamp(dot(-LIGHT, VIEW), 0.0, 1.0), 3.0) * leaf * 0.55;
	DIFFUSE_LIGHT += (wrap + through) * ATTENUATION * LIGHT_COLOR / PI;
}
