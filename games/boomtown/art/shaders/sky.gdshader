// The sky behind the board: deeper blue at the top, hazy and light toward the horizon.
shader_type canvas_item;

uniform vec4 top_colour : source_color = vec4(0.47, 0.70, 0.86, 1.0);
uniform vec4 horizon_colour : source_color = vec4(0.80, 0.90, 0.96, 1.0);

void fragment() {
	COLOR = mix(top_colour, horizon_colour, smoothstep(0.0, 1.0, UV.y));
}
