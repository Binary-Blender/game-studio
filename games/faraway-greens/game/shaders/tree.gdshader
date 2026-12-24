shader_type spatial;
// Trees made of leaf cards (game/plants.gd). Vertex colour: r shade, g 1 for bark, a sway.
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform sampler2D leaves : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint_a : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
uniform vec3 bark : source_color = vec3(0.3, 0.22, 0.16);
uniform bool banded = false;           // a birch's dark bars
uniform float sway = 0.6;

varying float luck;
varying vec3 spot;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	luck = fract(sin(dot(at.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float gust = sin(TIME * 1.3 + at.x * 0.06 + at.z * 0.045) * 0.6 + sin(TIME * 2.9 + at.x * 0.31 + luck * 6.0 + VERTEX.y) * 0.4;
	vec3 push = (vec4(1.0, 0.0, 0.55, 0.0) * MODEL_MATRIX).xyz;
	VERTEX += push * gust * COLOR.a * sway * 0.1;
	spot = VERTEX;
}

void fragment() {
	float dist = length(VERTEX);
	vec3 c;
	if (COLOR.g > 0.5) {
		float grain = sin(spot.y * 23.0 + sin(atan(spot.z, spot.x) * 5.0) * 2.0) * 0.5 + 0.5;
		c = bark * (0.7 + 0.45 * grain);
		if (banded) {
			c = mix(bark, bark * 0.16, smoothstep(0.8, 0.95, sin(spot.y * 7.0 + sin(atan(spot.z, spot.x) * 2.0) * 1.7)));
		}
	} else {
		vec4 leaf = texture(leaves, UV);
		// Leaves thin out in the smaller copies; keep a far tree as full as a near one.
		if (leaf.a < mix(0.5, 0.2, smoothstep(12.0, 110.0, dist))) {
			discard;
		}
		c = leaf.rgb * mix(tint_a, tint_b, luck) * (0.88 + 0.24 * fract(luck * 13.0));
	}
	ALBEDO = c * mix(0.4, 1.0, COLOR.r);
	ROUGHNESS = 1.0;
	AO = COLOR.r;
	AO_LIGHT_AFFECT = 0.3;
	NORMAL = normalize(FRONT_FACING ? NORMAL : -NORMAL);   // Godot flips the far side; flip it back
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float wrap = clamp((facing + 0.3) / 1.3, 0.0, 1.0);
	float through = pow(clamp(dot(-LIGHT, VIEW), 0.0, 1.0), 4.0) * 0.5;
	DIFFUSE_LIGHT += (wrap + through) * ATTENUATION * LIGHT_COLOR / PI;
}
