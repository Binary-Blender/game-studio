// The board's ground (scripts/board.gd draws it as flat diamonds): adds grass and
// asphalt texture from noise, and slow light moving on the water. Water is any colour
// that is clearly blue. No texture files; cheap enough for the Iris Xe laptop.
shader_type canvas_item;

uniform float tile_px = 64.0;   // half a tile's width on screen, set by board.gd

varying vec2 local;

void vertex() {
	local = VERTEX;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec4 c = COLOR;
	vec2 p = local / tile_px;
	bool water = c.b > c.r + 0.2 && c.b > c.g + 0.05;
	if (water) {
		float swell = noise(p * 1.3 + vec2(TIME * 0.12, TIME * 0.05));
		float glint = smoothstep(0.7, 0.92, noise(p * 3.0 - vec2(TIME * 0.2, TIME * 0.11)));
		c.rgb = c.rgb * (0.94 + 0.1 * swell) + vec3(0.16) * glint;
	} else {
		float broad = noise(p * 0.9) * 0.6 + noise(p * 2.1) * 0.4;
		float fine = noise(p * 9.0);
		c.rgb *= 0.93 + 0.11 * broad + 0.05 * (fine - 0.5);
	}
	COLOR = c;
}
