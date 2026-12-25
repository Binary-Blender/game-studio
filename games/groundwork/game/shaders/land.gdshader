shader_type spatial;
// The site's land: heights, loose dirt and rubble are textures the game rewrites as machines
// dig and tip, so a scoop shows at once. Photographed soil, grass, road and gravel on top.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2DArray ground_colour : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray ground_shape : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D height_map : filter_linear, repeat_disable;
uniform sampler2D loose_map : filter_linear, repeat_disable;     // dirt, rubble, gravel
uniform sampler2D kind_map : filter_linear, repeat_disable;      // soil, asphalt, concrete, gravel
uniform vec2 size = vec2(160.0, 112.0);
uniform vec2 cells = vec2(320.0, 224.0);
uniform bool beyond = false;                                     // the land round the site: no maps
uniform float river = -1.5;
uniform vec2 wet_z = vec2(36.0, 30.0);                             // where on the site the water wets the ground
uniform vec3 grass_a : source_color = vec3(0.2, 0.215, 0.1);
uniform vec3 grass_b : source_color = vec3(0.37, 0.335, 0.18);
// A ring of light on the ground, for orders: x, z, radius, strength.
uniform vec4 ring = vec4(0.0);
uniform vec4 ring2 = vec4(0.0);                                  // and one under the chosen machine
uniform vec4 arrow = vec4(0.0);                                  // a push: from x, z to x, z
uniform float arrow_seen = 0.0;
uniform vec3 ring_colour : source_color = vec3(1.0, 0.75, 0.3);

varying vec3 world;
varying vec4 weights;

const float GRASS = 0.0;
const float SOIL = 1.0;
const float ROAD = 2.0;
const float SLAB = 3.0;
const float GRAVEL = 4.0;
const float FRESH = 5.0;
const float FINES = 6.0;
const float MIDDLE[7] = {0.075, 0.13, 0.085, 0.33, 0.24, 0.085, 0.25};

float high(vec2 p) {
	return textureLod(height_map, p / size, 0.0).r;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (!beyond) {
		world.y = high(world.xz) + VERTEX.y;       // the mesh is flat but for its skirts
		VERTEX.y = world.y;
	} else {
		weights = COLOR;
	}
}

vec3 layer(float i, float scale, float far, out vec3 s) {
	vec2 q = world.xz * scale;
	s = texture(ground_shape, vec3(q, i)).rgb;
	vec3 c = texture(ground_colour, vec3(q, i)).rgb;
	if (far > 0.01) {
		vec2 r = vec2(world.x * 0.8 - world.z * 0.6, world.x * 0.6 + world.z * 0.8) * scale * 0.23;
		c = mix(c, texture(ground_colour, vec3(r, i)).rgb, far);
		s = mix(s, vec3(0.5), far * 0.8);
	}
	return c / MIDDLE[int(i)];
}

void lay(inout vec3 col, inout vec3 shape, inout float top, float w, vec3 c, vec3 s) {
	// The higher bits of each layer show first, so edges are ragged and not a fade.
	float edge = smoothstep(0.35, 0.65, w + (s.z - top) * 0.5 * step(0.001, w));
	col = mix(col, c, edge);
	shape = mix(shape, s, edge);
	top = mix(top, s.z, edge);
}

void fragment() {
	float dist = length(VERTEX);
	float far = smoothstep(25.0, 90.0, dist);
	vec3 n = NORMAL;
	vec3 loose = vec3(0.0);
	vec4 k = weights;
	vec3 up = vec3(0.0, 1.0, 0.0);
	if (!beyond) {
		float e = 0.5;
		up = normalize(vec3(high(world.xz - vec2(e, 0.0)) - high(world.xz + vec2(e, 0.0)), 2.0 * e, high(world.xz - vec2(0.0, e)) - high(world.xz + vec2(0.0, e))));
		loose = texture(loose_map, world.xz / size).rgb;
		k = texture(kind_map, world.xz / size);
	} else {
		up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	}
	vec4 mid = texture(noise_map, world.xz * 0.021);
	vec4 fine = texture(noise_map, world.xz * 0.17);
	vec3 s;
	vec3 shape;
	vec3 col = layer(GRASS, 0.3, far, shape) * mix(grass_a, grass_b, clamp(mid.r * 1.3 - 0.15, 0.0, 1.0)) * (0.8 + 0.4 * fine.g);
	float rough = 0.95;
	float top = shape.z;
	float worn = (mid.g - 0.5) * 0.7 + (fine.r - 0.5) * 0.3;
	if (k.r > 0.01) {
		vec3 c = layer(SOIL, 0.24, far, s) * vec3(0.175, 0.135, 0.095) * (0.75 + 0.5 * mid.b);
		lay(col, shape, top, k.r + worn * 0.5, c, s);
	}
	if (k.a > 0.01) {
		vec3 c = layer(GRAVEL, 0.33, far, s) * vec3(0.255, 0.235, 0.205) * (0.8 + 0.4 * mid.r);
		lay(col, shape, top, k.a + worn * 0.6, c, s);
	}
	float hard = 0.0;
	if (k.g > 0.01) {
		hard = smoothstep(0.42, 0.58, k.g + (fine.g - 0.5) * 0.25);
		vec3 c = layer(ROAD, 0.36, far, s) * vec3(0.095, 0.097, 0.1) * (0.8 + 0.45 * mid.r);
		float crack = smoothstep(0.035, 0.0, abs(texture(noise_map, world.xz * 0.045 + 0.3).g - 0.5)) * step(0.52, mid.b);
		c *= 1.0 - 0.6 * crack;
		c = mix(c, vec3(0.2, 0.165, 0.125), smoothstep(0.55, 0.78, mid.g * 0.6 + fine.b * 0.4) * 0.5);
		col = mix(col, c, hard);
		shape = mix(shape, mix(vec3(0.5), s, 0.6), hard);
		rough = mix(rough, 0.8, hard);
	}
	if (k.b > 0.01) {
		float b = smoothstep(0.42, 0.58, k.b);
		vec3 c = layer(SLAB, 0.25, far, s) * vec3(0.33, 0.32, 0.3);
		col = mix(col, c, b);
		shape = mix(shape, s, b);
	}
	// What has been dug and dropped lies over all of it.
	if (loose.r > 0.004) {
		vec3 c = layer(SOIL, 0.42, far, s) * vec3(0.15, 0.1, 0.064) * (0.7 + 0.6 * fine.g);
		s.xy = mix(s.xy, layer(FRESH, 0.3, 0.0, s).xy, 0.0);
		lay(col, shape, top, smoothstep(0.0, 0.12, loose.r) + (fine.r - 0.5) * 0.35, c, s);
		rough = 0.97;
	}
	if (loose.g > 0.004) {
		vec3 c = layer(FINES, 0.5, far, s) * mix(vec3(0.4, 0.37, 0.33), vec3(0.3, 0.27, 0.24), mid.b);
		lay(col, shape, top, smoothstep(0.0, 0.1, loose.g) + (fine.r - 0.5) * 0.4, c, s);
	}
	if (loose.b > 0.004) {
		vec3 c = layer(GRAVEL, 0.5, far, s) * mix(vec3(0.44, 0.425, 0.4), vec3(0.36, 0.345, 0.32), mid.b);
		lay(col, shape, top, smoothstep(0.0, 0.04, loose.b) + (fine.r - 0.5) * 0.4, c, s);
	}
	// Wet by the water.
	float wet = smoothstep(0.55, 0.05, world.y - river + (fine.g - 0.5) * 0.3) * smoothstep(wet_z.x, wet_z.y, world.z);
	col *= mix(1.0, 0.45, wet);
	rough = mix(rough, 0.35, wet);
	float gutter = smoothstep(0.62, 0.9, up.y);
	col *= mix(0.72, 1.0, gutter);

	vec3 bump = vec3(shape.x - 0.5, 0.0, shape.y - 0.5) * 1.5 + vec3(mid.b - 0.5, 0.0, mid.g - 0.5) * 0.12;
	n = normalize(up + bump);
	if (ring.w + ring2.w + arrow_seen > 0.0) {
		float d = length(world.xz - ring.xy);
		float line = (smoothstep(0.3, 0.1, abs(d - ring.z)) + 0.16 * step(d, ring.z)) * ring.w;
		line = max(line, smoothstep(0.22, 0.08, abs(length(world.xz - ring2.xy) - ring2.z)) * ring2.w);
		vec2 way = arrow.zw - arrow.xy;
		float all = max(length(way), 0.01);
		way /= all;
		vec2 q = world.xz - arrow.xy;
		float along = dot(q, way);
		float across = abs(dot(q, vec2(-way.y, way.x)));
		float in_lane = step(0.0, along) * step(along, all) * step(across, 1.9);
		float chevron = smoothstep(0.25, 0.35, fract((along + across * 0.8) * 0.4 - TIME * 0.6)) * 0.45;
		line = max(line, in_lane * max(smoothstep(1.6, 1.8, across), chevron) * arrow_seen);
		col = mix(col, ring_colour, clamp(line, 0.0, 1.0));
		EMISSION = ring_colour * line * 0.5;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.2, 0.5, wet);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
