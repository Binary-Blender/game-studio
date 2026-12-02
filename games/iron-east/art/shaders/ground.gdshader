// The map's ground (scripts/board.gd draws it as flat diamonds): adds grass texture
// from noise and slow light moving on the water. Water is any colour that is clearly
// blue. The noise is pinned to map tiles, so it pans and zooms with the map. No
// texture files; cheap enough for the Iris Xe laptop.
shader_type canvas_item;

uniform vec2 origin = vec2(0.0);       // board.gd origin: the screen point of tile (0, 0)
uniform vec2 half = vec2(32.0, 16.0);  // board.gd half: half a tile's width and height

varying vec2 tile;

void vertex() {
	vec2 a = (VERTEX - origin) / half;
	tile = vec2(a.x + a.y, a.y - a.x) * 0.5;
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
	bool water = c.b > c.r + 0.2 && c.b > c.g + 0.05;
	if (water) {
		float swell = noise(tile * 0.9 + vec2(TIME * 0.1, TIME * 0.04));
		float glint = smoothstep(0.78, 0.96, noise(tile * 1.1 - vec2(TIME * 0.12, TIME * 0.07)));
		c.rgb = c.rgb * (0.95 + 0.08 * swell) + vec3(0.1) * glint;
	} else {
		float broad = noise(tile * 0.7) * 0.6 + noise(tile * 1.7) * 0.4;
		float fine = noise(tile * 7.0);
		c.rgb *= 0.93 + 0.11 * broad + 0.05 * (fine - 0.5);
	}
	COLOR = c;
}
