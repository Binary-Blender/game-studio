// Soft cloud shadows drifting over the ground (docs/design.md, art direction). Drawn on a
// ColorRect the size of the playfield, between the ground and the units. `offset` moves
// with the scroll (a little faster, so the clouds feel higher than the ground) and with
// the wind. Value noise, no textures. The hash avoids sin(): on some GPUs sin() of large
// numbers loses precision and the noise turned into hard-edged rectangles.
shader_type canvas_item;

uniform vec2 offset = vec2(0.0);
uniform float strength = 0.22;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	// Wrap the offset so the numbers stay small however far the stage has scrolled.
	vec2 p = (UV * vec2(540.0, 720.0) + mod(offset, vec2(260.0 * 64.0))) / 260.0;
	float n = noise(p) * 0.6 + noise(p * 2.1 + 3.7) * 0.3 + noise(p * 4.3 + 9.1) * 0.1;
	float shade = smoothstep(0.55, 0.78, n);
	COLOR = vec4(0.02, 0.03, 0.05, shade * strength);
}
