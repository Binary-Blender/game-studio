shader_type spatial;
// Skin, cloth, leather and hair for the golfer, in one cheap shader: light wraps softly round
// skin and comes back red at its edge, cloth catches a little sheen. `fade` thins it to a mesh
// of dots, so the golfer never hides where the player is pointing.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec3 tint : source_color = vec3(1.0);
uniform sampler2D facing_map : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float creases = 0.0;
uniform float crease_scale = 2.0;
uniform float rough = 0.8;
uniform float shine = 0.4;
uniform float metal = 0.0;
uniform float skin = 0.0;
uniform float sheen = 0.0;
uniform float cut = 0.0;             // leave out what's thinner than this
uniform float fade = 1.0;

void fragment() {
	vec4 c = texture(albedo_map, UV);
	float dots = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	if (c.a < cut || dots > fade) {
		discard;
	}
	ALBEDO = c.rgb * tint;
	NORMAL_MAP = texture(facing_map, UV * crease_scale).rgb;
	NORMAL_MAP_DEPTH = creases;
	ROUGHNESS = rough;
	SPECULAR = shine;
	METALLIC = metal;
	RIM = sheen;
	RIM_TINT = 0.6;
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float plain = clamp(facing, 0.0, 1.0);
	float soft = clamp((facing + 0.35) / 1.35, 0.0, 1.0);
	vec3 wrapped = mix(vec3(plain), vec3(soft, mix(plain, soft, 0.35), mix(plain, soft, 0.2)), skin);
	DIFFUSE_LIGHT += wrapped * ATTENUATION * LIGHT_COLOR / PI * (1.0 - metal);
	vec3 h = normalize(VIEW + LIGHT);
	float power = mix(180.0, 6.0, sqrt(ROUGHNESS));
	float glint = pow(clamp(dot(NORMAL, h), 0.0, 1.0), power) * (power + 8.0) / 25.0 * plain;
	SPECULAR_LIGHT += glint * ATTENUATION * LIGHT_COLOR * mix(vec3(0.08 * SPECULAR_AMOUNT), ALBEDO, metal) / PI;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	DIFFUSE_LIGHT += edge * sheen * soft * ATTENUATION * LIGHT_COLOR / PI;
}
