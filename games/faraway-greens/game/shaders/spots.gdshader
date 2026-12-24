shader_type spatial;
// Lines and dots drawn on the ground for the player (the aim, the slope of a green):
// always readable, never lit, never hidden by a blade of grass.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform float alpha = 1.0;

void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * alpha;
}
