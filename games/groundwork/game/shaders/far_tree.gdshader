shader_type spatial;
// A scanned tree as a picture that turns to face you: eight sides, from low and from above,
// lit by the way each leaf faced. It also throws the shadow of the full mesh close up.
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform sampler2D colour_sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D facing_sheet : filter_linear_mipmap, repeat_disable;
uniform float row = 0.0;               // this tree's first row in the sheet, of six
uniform float height = 8.6;            // the tree's own, in metres at size 1
uniform vec2 frame = vec2(9.5);        // how tall the pictures are, low and from above
uniform float reach = 2.8;
uniform vec3 tint_a : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
uniform float near = 0.0;              // nearer than this, the mesh stands in
uniform bool shadow_only = false;
uniform float shaded = 1.0;           // 0: takes no shadows, so its own can start at its foot

varying float luck;
varying vec3 right_view;
varying vec3 up_view;
varying vec3 back_view;
varying vec2 spot;
varying flat vec3 side;                // two sides to mix, and how much
varying flat float line;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec2 facing = normalize(vec2(MODEL_MATRIX[0].x, -MODEL_MATRIX[0].z));
	float size = length(MODEL_MATRIX[1].xyz);
	luck = fract(sin(dot(at.xz, vec2(12.9898, 78.233))) * 43758.5453);
	bool straight = PROJECTION_MATRIX[3][3] > 0.5;       // the sun's own view, for shadows
	vec3 heart = at + vec3(0.0, height * 0.5 * size, 0.0);
	vec3 to_eye = straight ? normalize(INV_VIEW_MATRIX[2].xyz) : normalize(CAMERA_POSITION_WORLD - heart);
	float high = step(0.42, to_eye.y);
	float tall = (high > 0.5 ? frame.y : frame.x) * size;
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to_eye));
	vec3 up = cross(to_eye, right);
	// Which side: the way to the eye, in the tree's own turn (Blender's y is Godot's -z).
	vec2 w = normalize(vec2(to_eye.x, -to_eye.z) + 1e-5);
	float a = atan(w.y, w.x) - atan(facing.y, facing.x);
	float s = fract(a / 6.2831853 + 1.0) * 8.0;
	side = vec3(floor(s), mod(floor(s) + 1.0, 8.0), smoothstep(0.3, 0.7, fract(s)));
	line = row + high;
	vec2 corner = UV - 0.5;
	spot = UV;
	vec3 p = heart + right * corner.x * tall * 0.8 - up * corner.y * tall;
	if (straight) {
		p -= to_eye * reach * size;                       // behind the tree, so it doesn't shade itself
	} else if (!shadow_only) {
		p *= step(near, distance(at, CAMERA_POSITION_WORLD));
	}
	float gust = sin(TIME * 1.3 + at.x * 0.06 + at.z * 0.045) * 0.6 + sin(TIME * 2.9 + at.x * 0.31 + luck * 6.0) * 0.4;
	p += vec3(1.0, 0.0, 0.55) * gust * (1.0 - UV.y) * 0.05 * size;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
	right_view = (VIEW_MATRIX * vec4(right, 0.0)).xyz;
	up_view = (VIEW_MATRIX * vec4(up, 0.0)).xyz;
	back_view = (VIEW_MATRIX * vec4(to_eye, 0.0)).xyz;
}

void fragment() {
	vec2 cell = vec2(0.125, 1.0 / 6.0);
	vec2 in_cell = clamp(spot, 0.004, 0.996);
	vec2 uv_a = (vec2(side.x, line) + in_cell) * cell;
	vec2 uv_b = (vec2(side.y, line) + in_cell) * cell;
	vec2 dx = dFdx(spot) * cell;
	vec2 dy = dFdy(spot) * cell;
	vec4 c = mix(textureGrad(colour_sheet, uv_a, dx, dy), textureGrad(colour_sheet, uv_b, dx, dy), side.z);
	float dist = length(VERTEX);
	if (c.a < mix(0.42, 0.22, smoothstep(40.0, 260.0, dist))) {
		discard;
	}
	vec3 f = mix(textureGrad(facing_sheet, uv_a, dx, dy), textureGrad(facing_sheet, uv_b, dx, dy), side.z).xyz * 2.0 - 1.0;
	// The needles' own facing, eased towards the round shape of the whole tree.
	vec2 q = (spot - 0.5) * 2.0;
	vec3 whole = vec3(q.x * 1.5, -q.y * 0.4 + 0.35, 0.75);
	f = normalize(f * 0.55 + normalize(whole) * 0.75);
	// Needles are darker in between than a small picture can show.
	c.rgb *= mix(0.45, 1.05, smoothstep(0.015, 0.13, c.g));
	ALBEDO = c.rgb * mix(tint_a, tint_b, luck) * (0.88 + 0.24 * fract(luck * 13.0));
	ROUGHNESS = 1.0;
	NORMAL = normalize(right_view * f.x + up_view * f.y + back_view * f.z);
}

void light() {
	float wrap = clamp((dot(NORMAL, LIGHT) + 0.2) / 1.2, 0.0, 1.0);
	float through = pow(clamp(dot(-LIGHT, VIEW), 0.0, 1.0), 4.0) * 0.3;
	DIFFUSE_LIGHT += (wrap * 0.8 + through) * mix(1.0, ATTENUATION, shaded) * LIGHT_COLOR / PI;
}
