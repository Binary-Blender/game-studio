shader_type spatial;
// Everything that was built: walls, concrete, steel, glass, and the machines. Each part is one
// mesh; every vertex carries its colour and the number of its material (Look.MATERIALS), so a
// machine or a wall with ten materials is still one draw.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2DArray built_colour : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray built_shape : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform vec4 params[48];              // surface layer (-1 none), repeats a metre, roughness, metal
uniform vec4 extra[48];               // glow, grime, glass, takes the instance's tint
uniform vec3 mud : source_color = vec3(0.3, 0.24, 0.17);
uniform float muddy = 0.0;            // how high the mud reaches, metres
instance uniform float lit = 0.0;     // chosen, or under the mouse

varying flat int id;
varying flat vec3 tint;
varying vec3 at;

void vertex() {
	id = int(UV2.x + 0.5);
	tint = mix(vec3(1.0), INSTANCE_CUSTOM.rgb, extra[id].w);
	at = VERTEX;
}

void fragment() {
	vec4 p = params[id];
	vec4 e = extra[id];
	vec3 col = COLOR.rgb * tint;
	float rough = p.z;
	vec2 side = abs(NORMAL.y) > 0.6 ? at.xz : vec2(at.x + at.z, at.y);
	vec4 n = texture(noise_map, at.xy * 0.13 + at.z * 0.17);
	if (p.x >= 0.0) {
		vec3 c = texture(built_colour, vec3(UV * p.y, p.x)).rgb * 2.0;
		vec3 s = texture(built_shape, vec3(UV * p.y, p.x)).rgb;
		col *= mix(vec3(1.0), c, 0.85) * mix(0.75, 1.1, s.z);
		// The map's own slope, laid on the face without needing tangents.
		vec3 dpx = dFdx(VERTEX);
		vec3 dpy = dFdy(VERTEX);
		vec2 dux = dFdx(UV);
		vec2 duy = dFdy(UV);
		vec3 a = cross(dpy, NORMAL);
		vec3 b = cross(NORMAL, dpx);
		vec3 t = a * dux.x + b * duy.x;
		vec3 v = a * dux.y + b * duy.y;
		float inv = inversesqrt(max(max(dot(t, t), dot(v, v)), 1e-12));
		NORMAL = normalize(NORMAL - (t * (s.x - 0.5) + v * (s.y - 0.5)) * inv * -1.4);
	}
	float dirty = smoothstep(0.42, 0.75, n.r * 0.7 + n.g * 0.3);
	col *= 1.0 - e.y * dirty * 0.45;
	rough = mix(rough, 0.95, e.y * dirty * 0.6);
	if (muddy > 0.0) {
		float up = smoothstep(muddy, muddy * 0.15, at.y + (n.g - 0.5) * 0.9);
		float m = clamp(up * (0.35 + 0.8 * n.b) * (1.0 - e.z), 0.0, 0.85);
		col = mix(col, mud, m);
		rough = mix(rough, 0.95, m);
	}
	ALBEDO = col;
	METALLIC = p.w;
	ROUGHNESS = rough;
	SPECULAR = mix(0.4, 0.8, e.z);
	EMISSION = col * e.x + vec3(1.0, 0.72, 0.3) * lit * (0.05 + 0.5 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5));
}
