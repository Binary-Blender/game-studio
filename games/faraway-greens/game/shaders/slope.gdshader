shader_type spatial;
// Dots that slide downhill across a green (UV2 = the way and how steeply), fading in
// and out so the drift reads as a direction.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

varying float life;

void vertex() {
	life = fract(TIME * 0.55 + COLOR.a);
	VERTEX.xz += UV2 * (life - 0.5) * 1.3;
	VERTEX.y += 0.02;
}

void fragment() {
	float r = length(UV);
	ALBEDO = COLOR.rgb;
	ALPHA = smoothstep(1.0, 0.7, r) * sin(life * 3.14159) * 0.75;
}
