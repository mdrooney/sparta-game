## Lot de formes procédurales (zones, ondes, arcs, flammes), dessinées en un appel. Voir marks.gdshader.
class_name MarksView
extends MultiMeshInstance2D

enum { ZONE, ZONE_RIM, LANE, HALO, GLOW, RING, SLASH, THRUST, LINE, FOOT, BEAM, STAR, FLAME, BOLT, SCORCH, STREAK, CONE, GAUGE, AURA, SWIRL, CRACKS, STAMP }

const CAPACITY := 512
const STRIDE := 16

var _buffer := PackedFloat32Array()
var _n := 0


func _init() -> void:
	_buffer.resize(CAPACITY * STRIDE)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = SpriteBatch.unit_quad()
	multimesh.instance_count = CAPACITY
	multimesh.visible_instance_count = 0
	multimesh.custom_aabb = AABB(Vector3(-4000, -4000, -1), Vector3(12000, 8000, 2))
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/view/marks.gdshader")
	material = m


func begin() -> void:
	_n = 0


func commit() -> void:
	if _n > 0:
		multimesh.buffer = _buffer
	multimesh.visible_instance_count = _n


## Rectangle centré en c, de largeur w et de hauteur h.
func box(shape: int, c: Vector2, w: float, h: float, color: Color, k := 0.0, seed_ := 0.0, extra := 0.0) -> void:
	quad(shape, c - Vector2(w, h) * 0.5, Vector2(w, 0), Vector2(0, h), color, k, seed_, extra)


## Cercle du sol de rayon r unités, centré à l'écran en c.
func disc(shape: int, c: Vector2, r: float, color: Color, k := 0.0, seed_ := 0.0, extra := 0.0) -> void:
	box(shape, c, r * 80.0, r * 52.0, color, k, seed_, extra)


func quad(shape: int, origin: Vector2, a: Vector2, b: Vector2, color: Color, k := 0.0, seed_ := 0.0, extra := 0.0) -> void:
	if _n >= CAPACITY:
		return
	var o := _n * STRIDE
	_n += 1
	_buffer[o] = a.x
	_buffer[o + 1] = b.x
	_buffer[o + 3] = origin.x
	_buffer[o + 4] = a.y
	_buffer[o + 5] = b.y
	_buffer[o + 7] = origin.y
	_buffer[o + 8] = color.r
	_buffer[o + 9] = color.g
	_buffer[o + 10] = color.b
	_buffer[o + 11] = color.a
	_buffer[o + 12] = shape
	_buffer[o + 13] = k
	_buffer[o + 14] = seed_
	_buffer[o + 15] = extra
