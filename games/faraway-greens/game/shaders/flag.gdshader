shader_type spatial;
// A flag flying from its pole, with the hole's number in white.
render_mode cull_disabled, specular_disabled;

uniform vec3 colour : source_color;
uniform sampler2D numbers : filter_linear_mipmap, repeat_disable;     // 1 to 9, side by side
uniform int number = 1;

void vertex() {
	float out_ = UV.x;
	VERTEX.z += sin(TIME * 5.0 - out_ * 6.5) * 0.28 * out_;
	VERTEX.y += sin(TIME * 3.1 - out_ * 4.0) * 0.1 * out_ - out_ * out_ * 0.2;
	NORMAL = normalize(vec3(cos(TIME * 5.0 - out_ * 6.5) * 0.5, 0.15, 1.0));
}

void fragment() {
	vec2 at = (UV - 0.5) * vec2(FRONT_FACING ? 1.0 : -1.0, 1.0) / vec2(0.32, 0.72) + 0.5;      // it reads the right way round from behind too
	vec3 c = colour;
	if (at.x > 0.02 && at.x < 0.98 && at.y > 0.02 && at.y < 0.98) {
		c = mix(c, vec3(1.0), texture(numbers, vec2((at.x + float(number - 1)) / 9.0, at.y)).r);
	}
	ALBEDO = c;
	ROUGHNESS = 0.9;
	EMISSION = c * 0.08;
	BACKLIGHT = c * 0.25;
}
