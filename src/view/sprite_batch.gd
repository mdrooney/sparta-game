## Lot d'images de l'atlas dessinées en un appel. Format d'instance : voir crowd.gdshader.
class_name SpriteBatch
extends MultiMeshInstance2D

const STRIDE := 16
const MODE := 64.0
## Modes du shader.
enum { MAN, KING, OVERLAY, BUILD, SITE }

var atlas: SpriteAtlas
var buffer := PackedFloat32Array()
var n := 0
var capacity := 0
var mat := ShaderMaterial.new()


func setup(atlas_: SpriteAtlas, info: PackedVector4Array, capacity_: int) -> void:
	atlas = atlas_
	capacity = capacity_
	buffer.resize(capacity * STRIDE)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = unit_quad()
	multimesh.instance_count = capacity
	multimesh.visible_instance_count = 0
	multimesh.custom_aabb = AABB(Vector3(-4000, -4000, -1), Vector3(12000, 8000, 2))
	texture = atlas.texture
	set_material_for(mat, info)
	material = mat


func set_material_for(m: ShaderMaterial, info: PackedVector4Array) -> void:
	var padded := atlas.frames.duplicate()
	padded.resize(SpriteAtlas.MAX_SHEETS)
	var padded_info := info.duplicate()
	padded_info.resize(SpriteAtlas.MAX_SHEETS)
	m.shader = preload("res://src/view/crowd.gdshader")
	m.set_shader_parameter("atlas", atlas.texture)
	m.set_shader_parameter("frames", padded)
	m.set_shader_parameter("info", padded_info)
	m.set_shader_parameter("atlas_size", atlas.size)


static func unit_quad() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return mesh


func commit() -> void:
	if n > 0:
		multimesh.buffer = buffer
	multimesh.visible_instance_count = n


## x, y : point d'ancrage à l'écran. sx < 0 : miroir. column et row suivent le format du shader (parties fractionnaires).
func put(sheet: int, mode: int, column: float, row: float, x: float, y: float, sx: float, sy: float, tint: Color, alpha := 1.0) -> void:
	if n >= capacity:
		return
	var f := atlas.frames[sheet]
	var anchor := atlas.anchors[sheet]
	sx *= atlas.scale
	sy *= atlas.scale
	var o := n * STRIDE
	n += 1
	buffer[o] = f.z * sx
	buffer[o + 1] = 0.0
	buffer[o + 3] = roundf(x - anchor.x * sx)
	buffer[o + 4] = 0.0
	buffer[o + 5] = f.w * sy
	buffer[o + 7] = roundf(y - anchor.y * sy)
	buffer[o + 8] = tint.r
	buffer[o + 9] = tint.g
	buffer[o + 10] = tint.b
	buffer[o + 11] = tint.a
	buffer[o + 12] = sheet + MODE * mode
	buffer[o + 13] = column
	buffer[o + 14] = row
	buffer[o + 15] = alpha


## Même chose avec rotation (radians) autour du pivot donné en pixels source.
func put_rotated(sheet: int, mode: int, column: float, row: float, x: float, y: float, sx: float, sy: float, angle: float, pivot: Vector2,
		tint: Color, alpha := 1.0) -> void:
	if n >= capacity:
		return
	var t := rotated(atlas.frames[sheet], atlas.scale, x, y, sx, sy, angle, pivot)
	var o := n * STRIDE
	n += 1
	buffer[o] = t.x.x
	buffer[o + 1] = t.y.x
	buffer[o + 3] = t.origin.x
	buffer[o + 4] = t.x.y
	buffer[o + 5] = t.y.y
	buffer[o + 7] = t.origin.y
	buffer[o + 8] = tint.r
	buffer[o + 9] = tint.g
	buffer[o + 10] = tint.b
	buffer[o + 11] = tint.a
	buffer[o + 12] = sheet + MODE * mode
	buffer[o + 13] = column
	buffer[o + 14] = row
	buffer[o + 15] = alpha


## Miroir et taille (sx), rotation, puis écrasement vertical (sy / |sx|, perspective du sol).
static func rotated(f: Vector4, scale_: float, x: float, y: float, sx: float, sy: float, angle: float, pivot: Vector2) -> Transform2D:
	var size := absf(sx)
	var squash := sy / size
	var c := cos(angle) * scale_ * size
	var s := sin(angle) * scale_ * size
	var t := Transform2D(Vector2(c, s * squash) * signf(sx), Vector2(-s, c * squash), Vector2.ZERO)
	t.origin = Vector2(x, y) - t.basis_xform(pivot)
	t.x *= f.z
	t.y *= f.w
	return t
