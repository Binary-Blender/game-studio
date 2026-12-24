shader_type spatial;
// A flag flying from its pole, with the hole's number as white bars.
render_mode cull_disabled, specular_disabled;

uniform vec3 colour : source_color;
uniform int number = 0;

void vertex() {
	float out_ = UV.x;
	VERTEX.z += sin(TIME * 5.0 - out_ * 6.5) * 0.28 * out_;
	VERTEX.y += sin(TIME * 3.1 - out_ * 4.0) * 0.1 * out_ - out_ * out_ * 0.2;
	NORMAL = normalize(vec3(cos(TIME * 5.0 - out_ * 6.5) * 0.5, 0.15, 1.0));
}

void fragment() {
	vec3 c = colour;
	float bars = float(number + 1);
	float x = (UV.x - 0.5) * 9.0 + bars * 0.5;
	if (x > 0.0 && x < bars && fract(x) > 0.25 && fract(x) < 0.75 && abs(UV.y - 0.5) < 0.27) {
		c = vec3(1.0);
	}
	ALBEDO = c;
	ROUGHNESS = 0.9;
	EMISSION = c * 0.08;
	BACKLIGHT = c * 0.25;
}
