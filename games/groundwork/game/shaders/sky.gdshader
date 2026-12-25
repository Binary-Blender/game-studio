shader_type sky;
// A photographed sky (art_src/make_textures.py), turned so its sun is behind the game's own, and
// sunk into the haze at the horizon. No TIME here: a sky that changes makes the engine redo its
// reflections.

uniform sampler2D photo : filter_linear_mipmap, repeat_enable;
uniform vec3 haze : source_color;
uniform vec3 ground : source_color;
uniform vec3 sun_tint : source_color = vec3(1.0, 0.9, 0.7);
uniform float hazy = 0.07;            // how high up the haze reaches

void sky() {
	vec3 d = EYEDIR;
	vec3 sun = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.7, 0.7, 0.0);
	float turn = (atan(d.z, d.x) - atan(sun.z, sun.x)) / TAU;
	float up = asin(clamp(d.y, 0.0, 1.0)) / (PI * 0.5);
	vec3 col = pow(textureLod(photo, vec2(turn, 1.0 - clamp(up, 0.002, 0.998)), 0.0).rgb, vec3(2.2)) * 4.0;
	col = mix(col, haze, 0.85 * exp(-max(d.y, 0.0) / hazy * 2.2));
	col = mix(col, ground, smoothstep(0.0, -0.12, d.y));
	float toward = max(0.0, dot(d, sun));
	col += sun_tint * (pow(toward, 9.0) * 0.12 + pow(toward, 160.0) * 0.5 + smoothstep(0.9992, 0.9997, toward) * 12.0) * smoothstep(-0.05, 0.05, d.y);
	COLOR = col;
}
