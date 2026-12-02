// Texture for the battlefield's ground (scripts/board.gd). The board draws ground,
// ruins and buildings in one pass, so only polygons it tags are touched: a block's top
// drawn with alpha GROUND_TAG gets dirt (or concrete, or snow) texture from noise, and
// one drawn with WATER_TAG gets slow moving light. Sprites and everything else pass
// through unchanged. The noise is pinned to the map's tiles (origin, half), so it
// pans and zooms with the board. No texture files; cheap on the Iris Xe laptop.
shader_type canvas_item;

uniform vec2 origin = vec2(0.0);   // board.gd origin: the screen point of tile (0, 0)
uniform float half = 32.0;         // board.gd half: half a tile's width

const float GROUND_TAG = 0.996;
const float WATER_TAG = 0.993;

varying vec2 tile;
varying float kind;   // 0 untouched, 1 ground, 2 water

void vertex() {
	vec2 a = (VERTEX - origin) / vec2(half, half * 0.5);
	tile = vec2(a.x + a.y, a.y - a.x) * 0.5;
	kind = 0.0;
	if (abs(COLOR.a - GROUND_TAG) < 0.0012) {
		kind = 1.0;
		COLOR.a = 1.0;
	} else if (abs(COLOR.a - WATER_TAG) < 0.0012) {
		kind = 2.0;
		COLOR.a = 1.0;
	}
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
	if (kind > 1.5) {
		float swell = noise(tile * 0.9 + vec2(TIME * 0.1, TIME * 0.04));
		float glint = smoothstep(0.78, 0.96, noise(tile * 1.6 - vec2(TIME * 0.12, TIME * 0.07)));
		c.rgb = c.rgb * (0.93 + 0.12 * swell) + vec3(0.09) * glint;
	} else if (kind > 0.5) {
		float broad = noise(tile * 0.6) * 0.6 + noise(tile * 1.5) * 0.4;
		float grit = noise(tile * 8.0);
		c.rgb *= 0.92 + 0.13 * broad + 0.07 * (grit - 0.5);
	}
	COLOR = c;
}
