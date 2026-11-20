extends RefCounted
## Cut-paper pieces: a flat quad standing on its bottom edge, textured with one
## piece of art. Everything you see in the world is one of these.
##
## Alpha scissor (not blending) so the pieces sort correctly and cast real,
## shaped shadows; alpha-to-coverage plus 2x MSAA keeps their edges smooth.


## A standing cutout `height` metres tall; the width follows the art.
## soft: alpha-blended and shadowless (sky pieces like the sun's haze).
## fog: false for things so far away that fog would erase them.
static func make(texture: Texture2D, height: float, shaded := true, soft := false, fog := true) -> MeshInstance3D:
	var width := height * texture.get_width() / float(texture.get_height())
	var quad := QuadMesh.new()
	quad.size = Vector2(width, height)
	quad.center_offset = Vector3(0, height / 2.0, 0)

	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.roughness = 1.0
	material.disable_fog = not fog
	if not shaded:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if soft:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	else:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		material.alpha_scissor_threshold = 0.5
		material.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE

	var piece := MeshInstance3D.new()
	piece.mesh = quad
	piece.material_override = material
	if soft:
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return piece


## Faces the art the other way by mirroring its texture. (A negative scale would
## turn the card's back to the light and leave it dark.)
static func set_mirrored(piece: MeshInstance3D, mirrored: bool) -> void:
	var material: StandardMaterial3D = piece.material_override
	material.uv1_scale.x = -1.0 if mirrored else 1.0
	material.uv1_offset.x = 1.0 if mirrored else 0.0
