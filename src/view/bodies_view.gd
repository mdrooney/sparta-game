## Ce qui reste au sol : taches, traits plantés, corps. Deux tampons circulaires fixes, écrits seulement à la chute.
## Les corps en vol sont tenus ici mais dessinés par CrowdView, triés avec la foule.
class_name BodiesView
extends Node2D

const MAX_BODIES := 420
const MAX_STAINS := 420
const MAX_FLYING := 96
const BIG := 90.0
const EARTH := Color("#2c1c14")
## Bêtes à quatre pattes : elles s'affaissent au lieu de basculer.
const LOW_TILT: Array[String] = ["hound", "elephant"]

var atlas: SpriteAtlas
var fly_x := PackedFloat32Array()
var fly_y := PackedFloat32Array()
var fly_t := PackedFloat32Array()     ## -1 : case libre
var _fly_vx := PackedFloat32Array()
var _fly_vy := PackedFloat32Array()
var _fly_dur := PackedFloat32Array()
var _fly_hop := PackedFloat32Array()
var _fly_sheet := PackedInt32Array()
var _fly_dir := PackedFloat32Array()
var _fly_face := PackedFloat32Array()
var _fly_var := PackedFloat32Array()
var _fly_ally := PackedByteArray()
var _fly_keep := PackedByteArray()    ## 0 : disparaît à l'arrivée (corps porté au mur)
var _fly_end := PackedFloat32Array()  ## fin du geste de chute, au plus tôt à la fin du vol
var _fly_next := 0

var _body_x := PackedFloat32Array()
var _body_y := PackedFloat32Array()
var _body_sheet := PackedInt32Array() ## -1 : case vide
var _body_next := 0
var _stain_next := 0
var _bodies := SpriteBatch.new()
var _stains := SpriteBatch.new()
var _low := {}
var _rng := RandomNumberGenerator.new()


func setup(atlas_: SpriteAtlas, info: PackedVector4Array) -> void:
	atlas = atlas_
	for name in LOW_TILT:
		_low[atlas.index.get(name, -1)] = true
	for a: PackedFloat32Array in [fly_x, fly_y, fly_t, _fly_vx, _fly_vy, _fly_dur, _fly_end, _fly_hop, _fly_dir, _fly_face, _fly_var]:
		a.resize(MAX_FLYING)
	_fly_sheet.resize(MAX_FLYING)
	_fly_ally.resize(MAX_FLYING)
	_fly_keep.resize(MAX_FLYING)
	for a: PackedFloat32Array in [_body_x, _body_y]:
		a.resize(MAX_BODIES)
	_body_sheet.resize(MAX_BODIES)
	add_child(_stains)
	_stains.setup(atlas, info, MAX_STAINS)
	_stains.mat.set_shader_parameter("slots", MAX_STAINS)
	add_child(_bodies)
	_bodies.setup(atlas, info, MAX_BODIES)
	_bodies.mat.set_shader_parameter("slots", MAX_BODIES)
	clear()


func clear() -> void:
	fly_t.fill(-1.0)
	_body_sheet.fill(-1)
	_body_next = 0
	_stain_next = 0
	for b: SpriteBatch in [_bodies, _stains]:
		b.multimesh.buffer = b.buffer # tout à zéro : invisible
		b.multimesh.visible_instance_count = b.capacity
		b.mat.set_shader_parameter("newest", 0.0)


## dir : sens du choc (-1, 1). force : 0 à 1.
func fall(at: Vector2, sheet: int, dir: float, face: float, variation: float, ally: bool, force: float) -> void:
	var i := _launch(at, sheet, dir, face, variation, ally)
	_fly_vx[i] = dir * _rng.randf_range(0.8, 2.6) * (0.6 + force * 1.8)
	_fly_vy[i] = _rng.randf_range(-0.8, 0.8) * (0.5 + force)
	_fly_dur[i] = _rng.randf_range(0.30, 0.46) + force * 0.14
	_fly_hop[i] = _rng.randf_range(8.0, 20.0) + force * 46.0
	_fly_keep[i] = 1
	var a := atlas.animations[sheet]
	_fly_end[i] = maxf(_fly_dur[i], a.death.frames / a.death.fps) if a.has("death") else _fly_dur[i]


func _launch(at: Vector2, sheet: int, dir: float, face: float, variation: float, ally: bool) -> int:
	var i := _fly_next
	_fly_next = (_fly_next + 1) % MAX_FLYING
	if fly_t[i] >= 0.0 and _fly_keep[i]:
		_land(i)
	fly_x[i] = at.x
	fly_y[i] = at.y
	fly_t[i] = 0.0
	_fly_sheet[i] = sheet
	_fly_dir[i] = dir if dir != 0.0 else 1.0
	_fly_face[i] = face
	_fly_var[i] = variation
	_fly_ally[i] = 1 if ally else 0
	return i


func advance(dt: float) -> void:
	for i in MAX_FLYING:
		if fly_t[i] < 0.0:
			continue
		fly_t[i] += dt
		if fly_t[i] < _fly_dur[i] + dt:
			fly_x[i] += _fly_vx[i] * dt
			fly_y[i] = clampf(fly_y[i] + _fly_vy[i] * dt, 0.3, 23.8)
		if fly_t[i] >= _fly_end[i]:
			if _fly_keep[i]:
				_land(i)
			fly_t[i] = -1.0


## Dessine le corps en vol i dans le lot de la foule.
func draw_flying(i: int, batch: SpriteBatch, cam_x: float) -> void:
	var k := clampf(fly_t[i] / _fly_dur[i], 0.0, 1.0)
	var sheet := _fly_sheet[i]
	var hop := sin(k * PI) * _fly_hop[i]
	var white := maxf(0.0, 0.5 - k * 2.5)
	var a := atlas.animations[sheet]
	if a.has("death"):
		# Le geste dessiné se joue une fois ; un corps traîné garde la dernière image.
		var column: int = mini(int(fly_t[i] * a.death.fps), a.death.frames - 1) if _fly_keep[i] else a.death.frames - 1
		batch.put(sheet, SpriteBatch.OVERLAY, column + _fly_var[i], a.death.row, fly_x[i] * 40.0 - cam_x, 300.0 + fly_y[i] * 26.0 - hop,
				_fly_face[i], 1.0, Color(1.0, 0.9, 0.75, white))
		return
	var low := _low.has(sheet)
	var h := atlas.frames[sheet].w * 0.36
	var pivot := Vector2(atlas.anchors[sheet].x, atlas.anchors[sheet].y - h)
	var up := lerpf(h, 5.0 if not low else h * 0.6, k) * atlas.scale
	batch.put_rotated(sheet, SpriteBatch.OVERLAY, _fly_var[i], 0.0, fly_x[i] * 40.0 - cam_x, 300.0 + fly_y[i] * 26.0 - up - hop,
			_fly_face[i], lerpf(1.0, 0.62 if low else 0.85, k), _fly_dir[i] * (0.22 if low else PI * 0.5) * (1.0 - (1.0 - k) * (1.0 - k)), pivot,
			Color(1.0, 0.9, 0.75, white))


func _land(i: int) -> void:
	var n := _body_next
	_body_next = (_body_next + 1) % MAX_BODIES
	_body_x[n] = fly_x[i]
	_body_y[n] = fly_y[i]
	var sheet := _fly_sheet[i]
	_body_sheet[n] = sheet
	var a := atlas.animations[sheet]
	if a.has("death"):
		_put_body(n, sheet, a.death.frames - 1 + _fly_var[i], a.death.row, _fly_ally[i],
				SpriteBatch.rotated(atlas.frames[sheet], atlas.scale, roundf(fly_x[i] * 40.0), roundf(300.0 + fly_y[i] * 26.0), _fly_face[i], 1.0, 0.0, atlas.anchors[sheet]))
		return
	var low := _low.has(sheet)
	var h := atlas.frames[sheet].w * 0.36
	var pivot := Vector2(atlas.anchors[sheet].x, atlas.anchors[sheet].y - h)
	var angle := _fly_dir[i] * (0.22 if low else PI * 0.5 + _rng.randf_range(-0.35, 0.35))
	var t := SpriteBatch.rotated(atlas.frames[sheet], atlas.scale, fly_x[i] * 40.0, 300.0 + fly_y[i] * 26.0 - (h * 0.6 if low else 5.0) * atlas.scale,
			_fly_face[i], 0.62 if low else 0.85, angle, pivot)
	_put_body(n, sheet, _fly_var[i], 0.0, _fly_ally[i], t)


func _put_body(n: int, sheet: int, column: float, row: float, ally: int, t: Transform2D) -> void:
	_bodies.multimesh.set_instance_transform_2d(n, t)
	_bodies.multimesh.set_instance_color(n, Color(EARTH, 0.20 if ally else 0.32))
	_bodies.multimesh.set_instance_custom_data(n, Color(sheet + SpriteBatch.MODE * SpriteBatch.OVERLAY, column, row, 1.0))
	_bodies.mat.set_shader_parameter("newest", float(n))


## Case d'assets/fx.png posée au sol (tache, trait planté).
func stain(column: int, at: Vector2, alpha := 1.0, lift := 0.0) -> void:
	var n := _stain_next
	_stain_next = (_stain_next + 1) % MAX_STAINS
	var side := -1.0 if _rng.randf() < 0.5 else 1.0
	var o := Vector2(at.x * 40.0, 300.0 + at.y * 26.0)
	_stains.multimesh.set_instance_transform_2d(n, SpriteBatch.rotated(atlas.frames[atlas.fx], atlas.scale, roundf(o.x), roundf(o.y), side, 1.0,
			0.0, atlas.anchors[atlas.fx] + Vector2(0, lift * 0.5)))
	_stains.multimesh.set_instance_color(n, Color(0, 0, 0, 0))
	_stains.multimesh.set_instance_custom_data(n, Color(atlas.fx + SpriteBatch.MODE * SpriteBatch.OVERLAY, column, 0.0, alpha))
	_stains.mat.set_shader_parameter("newest", float(n))


## Les corps proches sont traînés vers le mur en construction.
func gather(at: Vector2, amount: int, radius: float, seconds: float) -> void:
	for n in MAX_BODIES:
		if amount <= 0:
			return
		if _body_sheet[n] < 0 or absf(_body_x[n] - at.x) > radius or absf(_body_y[n] - at.y) > radius:
			continue
		if atlas.frames[_body_sheet[n]].w > BIG:
			continue # un éléphant ne se traîne pas
		amount -= 1
		_bodies.multimesh.set_instance_custom_data(n, Color(0, 0, 0, 0))
		var from := Vector2(_body_x[n], _body_y[n])
		var i := _launch(from, _body_sheet[n], signf(at.x - from.x), 1.0, 0.5, false)
		_body_sheet[n] = -1
		var to := at + Vector2(_rng.randf_range(-0.4, 0.4), _rng.randf_range(-3.6, 3.6))
		var dur := seconds * _rng.randf_range(0.25, 0.95)
		_fly_dur[i] = dur
		_fly_end[i] = dur
		_fly_vx[i] = (to.x - from.x) / dur
		_fly_vy[i] = (to.y - from.y) / dur
		_fly_hop[i] = _rng.randf_range(20.0, 60.0)
		_fly_keep[i] = 0


func follow(cam_x: float) -> void:
	_bodies.position.x = -cam_x
	_stains.position.x = -cam_x
