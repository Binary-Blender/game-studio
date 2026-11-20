extends RefCounted
## Cut-paper pieces: a flat quad standing on its bottom edge, textured with one
## piece of art (or one frame of a horizontal sprite strip). Everything you see
## in the world is one of these.
##
## Alpha scissor (not blending) so the pieces sort correctly and cast real,
## shaped shadows; alpha-to-coverage plus 2x MSAA keeps their edges smooth.


## A standing cutout `height` metres tall; the width follows the art (one frame
## of it when `frames` > 1).
## soft: alpha-blended and shadowless (sky pieces like the sun's haze).
## fog: false for things so far away that fog would erase them.
static func make(texture: Texture2D, height: float, shaded := true, soft := false, fog := true, frames := 1) -> MeshInstance3D:
	frames = maxi(1, frames)
	var width := height * (texture.get_width() / float(frames)) / float(texture.get_height())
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
	piece.set_meta("frames", frames)
	if soft:
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_apply_uv(piece)
	return piece


## Faces the art the other way by mirroring its texture. (A negative scale would
## turn the card's back to the light and leave it dark.)
static func set_mirrored(piece: MeshInstance3D, mirrored: bool) -> void:
	piece.set_meta("mirrored", mirrored)
	_apply_uv(piece)


## Shows frame `frame` of a sprite strip.
static func set_frame(piece: MeshInstance3D, frame: int) -> void:
	piece.set_meta("frame", frame)
	_apply_uv(piece)


static func _apply_uv(piece: MeshInstance3D) -> void:
	var material: StandardMaterial3D = piece.material_override
	var n := float(piece.get_meta("frames", 1))
	var f := float(piece.get_meta("frame", 0))
	var mirrored: bool = piece.get_meta("mirrored", false)
	material.uv1_scale.x = (-1.0 if mirrored else 1.0) / n
	material.uv1_offset.x = (f + 1.0) / n if mirrored else f / n
