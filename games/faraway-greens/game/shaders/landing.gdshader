shader_type spatial;
// The landing marker: a bright ring with a dot, breathing slowly.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec3 colour : source_color = vec3(1.0);

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float w = fwidth(r) * 1.2;
	float size = 0.8 + sin(TIME * 3.0) * 0.06;
	float ring = smoothstep(0.13 + w, 0.13, abs(r - size)) ;
	float mid = smoothstep(0.2 + w, 0.2, r);
	ALBEDO = colour;
	ALPHA = max(max(ring, mid) * 0.95, step(r, size) * 0.16);
}
