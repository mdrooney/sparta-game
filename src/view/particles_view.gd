## Éclats, poussière, encre et braises : carrés de quelques pixels, simulés et dessinés en un seul lot (repère du défilé).
class_name ParticlesView
extends MultiMeshInstance2D

const CAPACITY := 640
const STRIDE := 12

var _x := PackedFloat32Array()
var _y := PackedFloat32Array()
var _vx := PackedFloat32Array()
var _vy := PackedFloat32Array()
var _life := PackedFloat32Array()
var _total := PackedFloat32Array()
var _size := PackedFloat32Array()
var _gravity := PackedFloat32Array()
var _colors := PackedColorArray()
var _next := 0
var _buffer := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	for a: PackedFloat32Array in [_x, _y, _vx, _vy, _life, _total, _size, _gravity]:
		a.resize(CAPACITY)
	_colors.resize(CAPACITY)
	_buffer.resize(CAPACITY * STRIDE)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_colors = true
	multimesh.mesh = SpriteBatch.unit_quad()
	multimesh.instance_count = CAPACITY
	multimesh.visible_instance_count = 0
	multimesh.custom_aabb = AABB(Vector3(-4000, -4000, -1), Vector3(12000, 8000, 2))


func clear() -> void:
	_life.fill(0.0)


## at : pixels du défilé (x sans caméra). angle NAN = toutes directions. gravity < 0 : monte.
func burst(at: Vector2, amount: int, color: Color, speed: float, angle := NAN, spread := 1.0, life := 0.35, gravity := 500.0, size := 6.0) -> void:
	for _i in amount:
		var o := _next
		_next = (_next + 1) % CAPACITY
		var a := _rng.randf() * TAU if is_nan(angle) else angle + _rng.randf_range(-spread, spread)
		var v := speed * _rng.randf_range(0.35, 1.0)
		_x[o] = at.x
		_y[o] = at.y
		_vx[o] = cos(a) * v
		_vy[o] = sin(a) * v * 0.7 - maxf(gravity, 0.0) * 0.16
		_life[o] = life * _rng.randf_range(0.6, 1.0)
		_total[o] = _life[o]
		_size[o] = size
		_gravity[o] = gravity
		_colors[o] = color


func advance(dt: float, cam_x: float) -> void:
	var n := 0
	for i in CAPACITY:
		var life := _life[i]
		if life <= 0.0:
			continue
		life -= dt
		_life[i] = life
		_vy[i] += _gravity[i] * dt
		_x[i] += _vx[i] * dt
		_y[i] += _vy[i] * dt
		var sx := _x[i] - cam_x
		if sx < -20.0 or sx > 1940.0:
			continue
		var k := maxf(life, 0.0) / _total[i]
		var size := maxf(2.0, roundf(_size[i] * minf(k * 1.5, 1.0) * 0.5) * 2.0)
		var b := n * STRIDE
		n += 1
		_buffer[b] = size
		_buffer[b + 3] = roundf((sx - size * 0.5) * 0.5) * 2.0
		_buffer[b + 5] = size
		_buffer[b + 7] = roundf((_y[i] - size * 0.5) * 0.5) * 2.0
		var c := _colors[i]
		_buffer[b + 8] = c.r
		_buffer[b + 9] = c.g
		_buffer[b + 10] = c.b
		_buffer[b + 11] = c.a * minf(k * 2.0, 1.0)
	if n > 0:
		multimesh.buffer = _buffer
	multimesh.visible_instance_count = n
