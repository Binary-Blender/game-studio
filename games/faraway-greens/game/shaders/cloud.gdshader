shader_type spatial;
// Puffy clouds: lit softly from the sun's side, dark-bellied, melting at the edges.
render_mode unshaded, cull_back, shadows_disabled, depth_draw_opaque;

uniform vec3 bright : source_color = vec3(1.0);
uniform vec3 dim : source_color = vec3(0.6, 0.68, 0.8);
uniform vec3 sun = vec3(0.4, 0.6, 0.5);
uniform float thick = 0.94;

varying vec3 n_world;

void vertex() {
	n_world = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float lit = clamp(dot(normalize(n_world), normalize(sun)) * 0.5 + 0.5, 0.0, 1.0);
	float belly = clamp(n_world.y * 0.5 + 0.62, 0.0, 1.0);
	ALBEDO = mix(dim, bright, smoothstep(0.15, 0.85, lit * 0.6 + belly * 0.4));
	float edge = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALPHA = smoothstep(0.02, 0.5, edge) * thick * smoothstep(20.0, 90.0, length(VERTEX));
}
