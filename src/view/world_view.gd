## Tout ce qui se voit du défilé : décor, foule, zones annoncées, effets. Lit la simulation, ne la modifie jamais.
## Repère : pixels 1920x1080. sx = x * 40 - caméra, sy = 300 + y * 26.
class_name WorldView
extends Node2D

const PX := 40.0
const PY := 26.0
const TOP := 300.0
const MARGIN := 24.0
const Ev := BattleSim.Ev

const EMBER := Color(1.0, 0.46, 0.14)
const DIVINE := Color(1.0, 0.94, 0.70)
const GOLD := Color(1.0, 0.80, 0.36)
const SILVER := Color(0.78, 0.93, 1.0)
const INK := Color("#3a0d0d")
const DUST := Color(0.60, 0.46, 0.31, 0.42)
const BRONZE := Color("#e6c27a")
const DROP_COLORS := {"wine": Color("#d8506a"), "rage": Color("#ff8a2c"), "aegis": Color("#8fb4ff"), "zeus": Color("#fff0a0"), "bundle": Color("#e6c27a")}
const MAX_FX := 140
const MAX_FLAMES := 70
## Élan de la frappe chargée, après le relâchement : le même pour toutes les armes.
const HEAVY_WAIT := 0.1

var reduced_flash := false:
	set(v):
		reduced_flash = v
		_guard.reduced = v
var shake := true
## >= 0 : la caméra y va (camp) au lieu de suivre le roi.
var focus_x := -1.0
## Durée du dernier render(), en microsecondes.
var cost_usec := 0

var _data: GameData
var _campaign: Campaign
var _sim: BattleSim
var _atlas: SpriteAtlas
var _guard := FlashGuard.new()
var _rng := RandomNumberGenerator.new()
var _built := false

var _stage := Node2D.new()
var _terrain := ColorRect.new()
var _bodies := BodiesView.new()
var _low := SpriteBatch.new()
var _ground := MarksView.new()
var _crowd := CrowdView.new()
var _behind := MarksView.new()
var _front := SpriteBatch.new()
var _shots := SpriteBatch.new()
var _particles := ParticlesView.new()
var _over := MarksView.new()
var _bars := BarsView.new()
var _dust := ColorRect.new()
var _white := ColorRect.new()
var _grade := ColorRect.new()

var _clock := 0.0
var _cam := 0.0
var _cam_free := false
var _trauma := 0.0
var _hold := 0.0
var _flash := 0.0
var _danger := 0.0
var _glow := Color(0, 0, 0, 0)
var _line_x := 0.0
var _line_at := -10.0
var _ghost := {"kind": "", "at": Vector2.ZERO, "ok": false}
## Effets en cours : {shape, p (unités), lift, a, b (base en pixels), from (bool : part de p), color, at, life, seed, extra, ground}
var _fx: Array[Dictionary] = []
## Traits du roi en vol : {p, aim, at, life, reach, size, cell}
var _throws: Array[Dictionary] = []
## Gros coup en route : arrêt sur image s'il touche avant `_big_until`.
var _big_hold := 0.0
var _big_until := 0.0
var _charged := false
## Coups du roi à montrer quand le geste aboutit : [instant, arme, visée, genre, force].
var _strikes: Array = []
## Disques en ricochet : {points, at, life}
var _discs: Array[Dictionary] = []
var _burns: Array[Dictionary] = []


func setup(data: GameData, campaign: Campaign) -> void:
	_data = data
	_campaign = campaign
	_sim = campaign.sim
	if not _built:
		_build()
	_bodies.clear()
	_crowd.clear()
	_particles.clear()
	_guard.clear()
	_fx.clear()
	_strikes.clear()
	_throws.clear()
	_big_hold = 0.0
	_charged = false
	_discs.clear()
	_burns.clear()
	_trauma = 0.0
	_hold = 0.0
	_flash = 0.0
	_danger = 0.0
	_glow = Color(0, 0, 0, 0)
	_line_at = -10.0
	_ghost.kind = ""
	_crowd.use_weapon(_sim.weapon)
	_cam = _cam_target()


func _build() -> void:
	_built = true
	_atlas = SpriteAtlas.shared()
	var info := PackedVector4Array()
	for name: String in _atlas.index:
		var k: int = _atlas.index[name]
		var ally := name.begins_with("hoplite") or name.begins_with("king")
		var width := 0.0
		if ally:
			width = 30.0 if name.begins_with("king") else 24.0
		elif _data.bal.enemies.has(name):
			width = float(_data.bal.enemies[name].radius) * 52.0 + (12.0 if name == "hound" else 0.0)
		info.append(Vector4(_atlas.anchors[k].x, _atlas.anchors[k].y, width, 1.0 if ally else 0.0))
	add_child(_stage)
	var backs: Dictionary = _atlas.manifest.get("backgrounds", {})
	var terrain := _rect(_terrain, "terrain", MARGIN)
	terrain.set_shader_parameter("origin", Vector2(-MARGIN, -MARGIN))
	for name: String in ["cliff", "ground", "edge"]:
		terrain.set_shader_parameter(name, load("res://assets/" + str(backs.get(name, name + ".png"))))
	_stage.add_child(_terrain)
	_stage.add_child(_bodies)
	_bodies.setup(_atlas, info)
	_stage.add_child(_low)
	_low.setup(_atlas, info, 900)
	_stage.add_child(_ground)
	_stage.add_child(_crowd)
	_crowd.setup(_atlas, info, _bodies, _low, _front, _data.bal)
	_stage.add_child(_behind)
	_stage.add_child(_front)
	_front.setup(_atlas, info, 8)
	_stage.add_child(_shots)
	_shots.setup(_atlas, info, 900)
	_stage.add_child(_particles)
	_stage.add_child(_over)
	_stage.add_child(_bars)
	_rect(_dust, "dust", 0.0)
	add_child(_dust)
	_white.size = Vector2(1920, 1080)
	_white.color = Color(1, 1, 1, 0)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_white)
	_rect(_grade, "grade", 0.0)
	add_child(_grade)


func _rect(node: ColorRect, shader: String, margin: float) -> ShaderMaterial:
	node.position = Vector2(-margin, -margin)
	node.size = Vector2(1920, 1080) + Vector2(margin, margin) * 2.0
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://src/view/%s.gdshader" % shader)
	m.set_shader_parameter("area", node.size)
	node.material = m
	return m


# ------------------------------------------------------------------ Repères

func screen_to_world(p: Vector2) -> Vector2:
	return Vector2((p.x + roundf(_cam)) / PX, (p.y - TOP) / PY)


func world_to_screen(p: Vector2) -> Vector2:
	return Vector2(p.x * PX - roundf(_cam), TOP + p.y * PY)


## Pixels du défilé, sans la caméra.
func _flat(p: Vector2, lift := 0.0) -> Vector2:
	return Vector2(p.x * PX, TOP + p.y * PY - lift)


## Champion de la dernière vague, tant qu'il vit ; sinon -1.
func champion() -> int:
	return _crowd.champion if _crowd.champion >= 0 and _sim.alive[_crowd.champion] else -1


func set_champion(i: int) -> void:
	_crowd.champion = i


func set_ghost(kind: String, at: Vector2, ok: bool) -> void:
	_ghost.kind = kind
	_ghost.at = at
	_ghost.ok = ok


func _cam_target() -> float:
	var x := focus_x
	if x < 0.0:
		# Le roi au tiers gauche-centre : on voit venir l'ennemi.
		x = _sim.x[_sim.king] + 4.5
	return clampf(x * PX - 960.0, -40.0, float(_data.bal.field.length) * PX - 1920.0)


# ------------------------------------------------------------------ Événements

func on_events(events: Array) -> void:
	if _sim == null or events.is_empty():
		return
	var hits := 0
	var king_hits := 0
	for e: Array in events:
		if e[0] == Ev.HIT:
			hits += 1
			if e[4]:
				king_hits += 1
				_crowd.hit_by_king(e[1], _sim.tick)
	if king_hits > 0 and _big_hold > 0.0 and _clock <= _big_until:
		_hold = maxf(_hold, _big_hold)
		_big_hold = 0.0
	if hits > 0:
		_crowd.set_tint(_sim.tick, _guard.tint(hits - king_hits, false), _guard.tint(king_hits, true))
	# Au-delà de quelques-uns par pas, les petits éclats ne se distinguent plus : on les limite.
	var ink := 10
	var sparks := 8
	var dust := 8
	for e: Array in events:
		match e[0]:
			Ev.HIT:
				if ink > 0:
					ink -= 1
					var i: int = e[1]
					var at := _flat(Vector2(_sim.x[i], _sim.y[i]), 34.0)
					var from: int = e[3]
					var a := NAN if from < 0 else (0.0 if _sim.x[i] > _sim.x[from] else PI)
					_particles.burst(at, 5 if e[4] else 2, INK.lightened(0.08), 210.0 if e[4] else 130.0, a, 0.9, 0.34, 620.0, 6.0)
					if e[4]:
						_particles.burst(at, 3, DIVINE, 260.0, a, 0.7, 0.18, 0.0, 6.0)
			Ev.BLOCK:
				if sparks > 0:
					sparks -= 1
					var i: int = e[1]
					var up := 66.0 if _sim.posture == "tortoise" and i != _sim.king else 34.0
					_particles.burst(_flat(Vector2(_sim.x[i] + 0.4 * _sim.face[i], _sim.y[i]), up), 3, BRONZE, 190.0, -PI * 0.5, 1.3, 0.22, 420.0, 4.0)
			Ev.DEATH:
				_on_death(e)
			Ev.SHIELD_BREAK:
				_particles.burst(_flat(Vector2(_sim.x[e[1]], _sim.y[e[1]]), 34.0), 7, Color("#b07f38"), 220.0, NAN, 1.0, 0.5, 700.0, 8.0)
			Ev.SWING:
				_on_swing(e)
			Ev.POWER:
				_on_power(e)
			Ev.RANK_UP:
				_on_rank(e)
			Ev.IGNITE:
				if sparks > 0:
					sparks -= 1
					_particles.burst(_flat(_pos(e[1]), 30.0), 4, EMBER, 150.0, -PI * 0.5, 0.9, 0.5, -120.0, 6.0)
			Ev.DASH:
				_particles.burst(_flat(_pos(e[1])), 12, DUST, 160.0, NAN, 1.0, 0.45, -30.0, 10.0)
			Ev.PARRY:
				_on_parry(e)
			Ev.NEW_KING:
				var p := _pos(e[1])
				_disc_fx(MarksView.RING, p, 4.0, GOLD, 0.7)
				_box_fx(MarksView.BEAM, p, 90.0, 420.0, GOLD, 1.1, 210.0)
				_particles.burst(_flat(p, 40.0), 18, GOLD, 240.0, NAN, 1.0, 0.6, 200.0, 6.0)
			Ev.POSTURE:
				_crowd.posture_clock = _clock
				for _k in 14:
					_particles.burst(_flat(Vector2(_sim.line_x + _rng.randf_range(-1.0, 0.6), _rng.randf_range(1.0, 23.0))), 1, DUST, 60.0, NAN, 1.0, 0.6, -20.0, 10.0)
			Ev.LINE:
				_line_x = e[1]
				_line_at = _clock
			Ev.JAVELINS:
				_add_trauma(0.10)
			Ev.WARCRY:
				_on_warcry(e)
			Ev.SHOT_LAND:
				_on_land(e, dust > 0)
				dust -= 1
			Ev.BLAST:
				_on_blast(e)
			Ev.SPAWN_BOSS:
				_add_trauma(0.5)
				_disc_fx(MarksView.RING, _pos(e[1]), 7.0, Color("#8d8b7e"), 1.0)
			Ev.BOSS_CHARGE:
				_add_trauma(0.35)
				_particles.burst(_flat(_pos(e[1])), 16, DUST, 200.0, NAN, 1.0, 0.6, -40.0, 14.0)
			Ev.WALL_START:
				_bodies.gather(Vector2(e[1], e[2]), 34, 9.0, float(_data.bal.builds.wall.time))
			Ev.BUILT:
				if e[1] < _sim.builds.size():
					var b := _sim.builds[e[1]]
					_fall_dust(b, 26)
					_add_trauma(0.18)
			Ev.BUILD_LOST:
				_on_build_lost(e)
			Ev.OIL:
				_add_trauma(0.3)
				_wide_flash(0.10, Color(1.0, 0.6, 0.25))
				_particles.burst(_flat(Vector2(e[1], e[2]), 10.0), 30, EMBER, 300.0, NAN, 1.0, 0.8, -120.0, 8.0)
			Ev.DROP:
				var c: Color = DROP_COLORS.get(e[3], GOLD)
				_disc_fx(MarksView.RING, Vector2(e[1], e[2]), 2.2, c, 0.5)
				_box_fx(MarksView.BEAM, Vector2(e[1], e[2]), 60.0, 300.0, c, 0.7, 150.0)
			Ev.PICKUP:
				_on_pickup(e)
			Ev.LEAP:
				_particles.burst(_flat(_pos(e[1])), 5, DUST, 110.0, NAN, 1.0, 0.35, -20.0, 8.0)
			Ev.CHAIN:
				var far := _crowd.king_kind == "heavy"
				_discs.append({"points": e[1], "at": _clock, "life": 0.055 * (e[1] as PackedVector2Array).size() + 0.05, "size": 2.1 if far else 1.3})
				if far or _crowd.king_kind == "finish":
					for q: Vector2 in (e[1] as PackedVector2Array).slice(1):
						_disc_fx(MarksView.RING, q, 0.9, GOLD, 0.3, false, 30.0)


func _pos(i: int) -> Vector2:
	return Vector2(_sim.x[i], _sim.y[i])


func _on_death(e: Array) -> void:
	var i: int = e[1]
	var type: int = e[2]
	var at := Vector2(e[3], e[4])
	var was_king: bool = e[6]
	var boss: bool = type >= 0 and _sim.enemy_defs[type].get("ai", "") == "boss"
	var heavy: bool = type >= 0 and float(_sim.enemy_defs[type].radius) >= 0.8
	var force := 0.25 + (0.5 if _sim.warcry_time > 0.0 and type >= 0 else 0.0) + (0.35 if _crowd._king_hit[i] == _sim.tick else 0.0)
	_bodies.fall(at, _crowd.sheet_of(i, type, was_king), e[5], _sim.face[i], _crowd.variation(i), type < 0, 0.1 if heavy else force)
	_bodies.stain(9 + _rng.randi() % 3, at + Vector2(_rng.randf_range(-0.3, 0.3), 0.1), 0.62)
	_particles.burst(_flat(at, 30.0), 4 if not heavy else 14, INK, 170.0, 0.0 if e[5] >= 0.0 else PI, 1.1, 0.42, 620.0, 6.0)
	if was_king:
		_add_trauma(0.55)
		_hold = 0.16
		_disc_fx(MarksView.RING, at, 5.0, Color("#c23a2b"), 0.9)
	elif boss:
		_add_trauma(0.8)
		_hold = 0.20
		_disc_fx(MarksView.RING, at, 11.0, GOLD, 1.0)
		_particles.burst(_flat(at, 60.0), 40, DUST, 380.0, NAN, 1.0, 1.1, -30.0, 16.0)
		_particles.burst(_flat(at, 90.0), 24, GOLD, 360.0, NAN, 1.0, 1.0, 300.0, 8.0)
	elif heavy:
		_add_trauma(0.22)
		_particles.burst(_flat(at), 14, DUST, 190.0, NAN, 1.0, 0.6, -30.0, 12.0)


func _on_parry(e: Array) -> void:
	var king: int = e[1]
	var dir := _sim.king_aim
	var p := _pos(king) + dir * 0.8
	var up := 40.0
	_add_trauma(0.42)
	_hold = 0.085
	_wide_flash(0.10, DIVINE)
	_box_fx(MarksView.STAR, p, 260.0, 260.0, DIVINE, 0.26, up)
	_disc_fx(MarksView.RING, p, 3.4, GOLD, 0.38, false, up * 0.6)
	_disc_fx(MarksView.RING, p, 1.9, DIVINE, 0.24, false, up)
	var a := Vector2(dir.x * PX, dir.y * PY).angle()
	_particles.burst(_flat(p, up), 26, GOLD, 560.0, a, 0.9, 0.42, 500.0, 8.0)
	_particles.burst(_flat(p, up), 10, DIVINE, 700.0, a, 0.5, 0.24, 0.0, 6.0)


func _on_warcry(e: Array) -> void:
	var p := Vector2(e[1], e[2])
	_add_trauma(0.6)
	_wide_flash(0.08, GOLD)
	for k in 3:
		_disc_fx(MarksView.RING, p, float(e[3]) * (1.0 - k * 0.12), GOLD if k == 0 else Color("#e2602f"), 0.55 + k * 0.10, true, 0.0, k * 0.10)
	_disc_fx(MarksView.GLOW, p, float(e[3]) * 0.7, Color(GOLD, 0.45), 0.5)
	for k in 36:
		var a := k / 36.0 * TAU
		var q := p + Vector2(cos(a), sin(a)) * float(e[3]) * 0.4
		_particles.burst(_flat(q), 1, DUST, 420.0, Vector2(cos(a), sin(a) * 0.65).angle(), 0.1, 0.6, -20.0, 14.0)


func _on_land(e: Array, dust: bool) -> void:
	var at := Vector2(e[1], e[2])
	var arrow: bool = e[3] == BattleSim.SHOT_ARROW
	# Le trait reste planté si personne n'est dessous.
	if _rng.randf() < (0.45 if arrow else 0.28):
		_bodies.stain(6 if arrow else 7, at + Vector2(_rng.randf_range(-0.2, 0.2), 0.0), 0.9, 32.0)
	if dust:
		_particles.burst(_flat(at, 4.0), 2 if arrow else 3, DUST, 80.0, -PI * 0.5, 1.2, 0.3, 200.0, 6.0)


func _on_blast(e: Array) -> void:
	var at := Vector2(e[1], e[2])
	var r: float = e[3]
	match e[4]:
		"zeus", "lightning":
			var strong: bool = e[4] == "lightning"
			_box_fx(MarksView.BOLT, at, 90.0, 60.0 + at.y * PY + 300.0, DIVINE, 0.30 if not strong else 0.38, (360.0 + at.y * PY) * 0.5)
			_disc_fx(MarksView.GLOW, at, r * 1.5, Color(DIVINE, 0.9), 0.30)
			_disc_fx(MarksView.RING, at, r * 1.4, DIVINE, 0.35)
			_burn(at, r * 0.8, 5.0)
			_particles.burst(_flat(at, 6.0), 9, DIVINE, 320.0, NAN, 1.0, 0.4, 500.0, 6.0)
			_wide_flash(0.13, Color(0.85, 0.9, 1.0))
			_add_trauma(0.30 if strong else 0.12)
		"javelin":
			_disc_fx(MarksView.GLOW, at, r * 1.2, Color(EMBER, 0.8), 0.22)
			_particles.burst(_flat(at, 6.0), 4, EMBER, 200.0, NAN, 1.0, 0.35, 200.0, 6.0)
		"leap":
			_disc_fx(MarksView.CRACKS, at, r * 1.1, Color(0.07, 0.04, 0.03, 0.95), 1.4, true)
			_disc_fx(MarksView.RING, at, r * 1.25, GOLD, 0.45)
			_disc_fx(MarksView.RING, at, r * 0.7, DIVINE, 0.30)
			for k in 24:
				var a := k / 24.0 * TAU
				_particles.burst(_flat(at + Vector2(cos(a), sin(a)) * r * 0.5), 1, DUST, 420.0, Vector2(cos(a), sin(a) * 0.65).angle(), 0.2, 0.6, -20.0, 14.0)
			_particles.burst(_flat(at), 14, Color("#4b3524"), 420.0, -PI * 0.5, 1.0, 0.7, 900.0, 8.0)
			_add_trauma(0.6)
			_hold = maxf(_hold, 0.07)
		"fire":
			if r >= 3.0: # un mur qui explose : souffle, débris enflammés
				_disc_fx(MarksView.STAMP, at, r * 1.1, Color(1.0, 0.86, 0.5), 0.26)
				_particles.burst(_flat(at, 40.0), 22, Color("#3a3e63"), 560.0, -PI * 0.5, 1.5, 1.0, 900.0, 12.0)
				_particles.burst(_flat(at, 30.0), 26, EMBER, 520.0, NAN, 1.0, 0.9, 200.0, 8.0)
				for k in 8:
					_box_fx(MarksView.FLAME, at + Vector2(_rng.randf_range(-0.6, 0.6), (k / 7.0 - 0.5) * 7.0), 90.0, 150.0, EMBER, _rng.randf_range(0.6, 1.3), 62.0)
				_add_trauma(0.45)
				_hold = maxf(_hold, 0.04)
			_disc_fx(MarksView.GLOW, at, r * 1.5, Color(1.0, 0.75, 0.3, 1.0), 0.35)
			_disc_fx(MarksView.RING, at, r * 1.3, EMBER, 0.4)
			for _k in 7:
				var q := at + Vector2(_rng.randf_range(-0.7, 0.7), _rng.randf_range(-0.6, 0.6)) * r
				_box_fx(MarksView.FLAME, q, 70.0, 120.0, EMBER, _rng.randf_range(0.5, 1.1), 50.0)
			_burn(at, r, 8.0)
			_particles.burst(_flat(at, 12.0), 16, EMBER, 340.0, NAN, 1.0, 0.7, 260.0, 8.0)
			_particles.burst(_flat(at, 12.0), 6, Color("#8fe06a"), 260.0, NAN, 1.0, 0.6, 260.0, 6.0)
			_add_trauma(0.25)
		_: # "slam", "sweep", "rock" : le sol encaisse
			var big := r >= 3.0
			_disc_fx(MarksView.RING, at, r * 1.25, Color("#e8c48a"), 0.45)
			if big:
				_disc_fx(MarksView.RING, at, r * 0.8, Color("#c9a070"), 0.35)
				_burn(at, r * 0.7, 7.0)
				_hold = maxf(_hold, 0.06)
			for _k in (22 if big else 9):
				var a := _rng.randf() * TAU
				var q := at + Vector2(cos(a), sin(a)) * r * _rng.randf_range(0.4, 0.95)
				_particles.burst(_flat(q), 1, DUST, 200.0, Vector2(cos(a), sin(a) * 0.65).angle(), 0.4, 0.7, -30.0, 14.0)
			_particles.burst(_flat(at), 14 if big else 5, Color("#4b3524"), 380.0, -PI * 0.5, 1.0, 0.7, 900.0, 8.0)
			_add_trauma(0.55 if big else 0.16)


func _on_pickup(e: Array) -> void:
	var p := Vector2(e[1], e[2])
	var c: Color = DROP_COLORS.get(e[3], GOLD)
	var r := 3.0
	if e[3] == "wine":
		r = float(_data.bal.drops.wine_radius)
	elif e[3] in ["rage", "aegis"]:
		r = 12.0
	_disc_fx(MarksView.RING, p, r, c, 0.7)
	_box_fx(MarksView.BEAM, p, 110.0, 460.0, c, 0.6, 230.0)
	_particles.burst(_flat(p, 30.0), 22, c, 300.0, NAN, 1.0, 0.7, -160.0, 8.0)
	_add_trauma(0.12)


func _on_build_lost(e: Array) -> void:
	var d: Dictionary = _data.bal.builds.get(e[3], {})
	if e[3] == "oil":
		_burn(Vector2(e[1], e[2]), 2.6, 14.0)
		return
	var b := {"x": e[1], "y": e[2], "w": d.get("w", 1.5), "h": d.get("h", 8.0)}
	_fall_dust(b, 34)
	_add_trauma(0.35)
	for _k in 26:
		var p := Vector2(b.x + _rng.randf_range(-0.6, 0.6), b.y + _rng.randf_range(-0.5, 0.5) * b.h)
		_particles.burst(_flat(p, 40.0), 1, Color("#6d4a2c") if e[3] == "stakes" else Color("#3a3e63"), 300.0, -PI * 0.5, 1.4, 0.8, 900.0, 10.0)


func _fall_dust(b: Dictionary, amount: int) -> void:
	for _k in amount:
		var p := Vector2(b.x + _rng.randf_range(-0.6, 0.6) * b.w, b.y + _rng.randf_range(-0.5, 0.5) * b.h)
		_particles.burst(_flat(p), 1, DUST, 130.0, NAN, 1.0, 0.8, -30.0, 14.0)


# ------------------------------------------------------------------ Effets

func _add_trauma(n: float) -> void:
	_trauma = minf(_trauma + n, 1.0)


func _wide_flash(alpha: float, color: Color) -> void:
	alpha *= _guard.wide(_clock)
	if alpha > _flash:
		_flash = alpha
		_white.color = Color(color, alpha)


func _burn(at: Vector2, r: float, life: float) -> void:
	if _burns.size() > 24:
		_burns.pop_front()
	_burns.append({"p": at, "r": r, "at": _clock, "life": life, "seed": _rng.randf()})


func _disc_fx(shape: int, p: Vector2, r: float, color: Color, life: float, ground := false, lift := 0.0, delay := 0.0) -> void:
	_push_fx(shape, p, Vector2(r * 2.0 * PX, 0), Vector2(0, r * 2.0 * PY), color, life, ground, lift, delay)


func _box_fx(shape: int, p: Vector2, w: float, h: float, color: Color, life: float, lift := 0.0) -> void:
	_push_fx(shape, p, Vector2(w, 0), Vector2(0, h), color, life, false, lift, 0.0)


func _push_fx(shape: int, p: Vector2, a: Vector2, b: Vector2, color: Color, life: float, ground: bool, lift: float, delay: float, extra := 0.0) -> void:
	if _fx.size() >= MAX_FX:
		_fx.pop_front()
	_fx.append({"shape": shape, "p": p, "a": a, "b": b, "color": color, "life": life, "ground": ground, "lift": lift, "at": _clock + delay,
			"seed": _rng.randf(), "extra": extra})


static func _proj(v: Vector2) -> Vector2:
	return Vector2(v.x * PX, v.y * PY)


## Montre un coup du roi, dans la forme exacte de sa portée. Chaque genre de coup a sa trace.
func _strike(weapon: String, aim: Vector2, kind: String, force: float) -> void:
	if _sim.king_down > 0.0:
		return
	var k: Dictionary = _data.bal.king
	var w: Dictionary = _data.content.weapons[weapon]
	var hot := _sim.warcry_time > 0.0 or _sim.rage_time > 0.0
	var color := Color(1.0, 0.72, 0.30) if hot else Color(1.0, 0.90, 0.62)
	var p := _pos(_sim.king)
	match kind:
		"heavy":
			_strike_heavy(weapon, w.heavy, p, aim, force)
			return
		"riposte":
			# Acier froid : la seule trace bleutée du roi.
			_slash(p, aim, float(k.riposte_reach) + 0.3, float(k.riposte_angle), SILVER, 0.36, 1.0)
			_slash(p, aim, float(k.riposte_reach) * 0.72, float(k.riposte_angle), DIVINE, 0.26, 1.0, 0.05)
			_box_fx(MarksView.STAR, p + aim * 2.3, 130.0, 130.0, SILVER, 0.24, 36.0)
			_particles.burst(_flat(p + aim, 30.0), 16, SILVER, 420.0, _proj(aim).angle(), 1.2, 0.35, 200.0, 6.0)
			_add_trauma(0.34)
			return
	var finish := kind == "finish"
	var second := kind == "hit2"
	var reach: float = float(w.reach) * (float(k.finisher_reach) if finish else 1.0) + 0.3
	var side := Vector2(-aim.y, aim.x)
	if finish:
		color = Color(1.0, 0.80, 0.34)
		_add_trauma(0.24)
	match w.shape:
		"line":
			var width: float = float(w.width) * 1.7
			if finish:
				_thrust(p, aim, reach, width * 1.7, color, 0.34)
				for s: float in [-1.0, 1.0]:
					_thrust(p + side * s * float(w.width) * 1.1, aim, reach * 0.8, width * 0.45, EMBER, 0.26)
				_disc_fx(MarksView.RING, p + aim * minf(reach, 5.0) * 0.85, 1.7, color, 0.30, false, 26.0)
				_particles.burst(_flat(p + aim * minf(reach, 5.0) * 0.8, 30.0), 12, color, 380.0, _proj(aim).angle(), 0.6, 0.3, 120.0, 6.0)
			elif second:
				for s: float in [-1.0, 1.0]:
					_thrust(p + side * s * 0.34, aim, reach * (1.0 if s > 0.0 else 0.86), width * 0.62, color.lerp(EMBER, 0.25), 0.22)
			else:
				_thrust(p, aim, reach, width, color, 0.20 if reach < 8.0 else 0.32)
			if weapon == "bow":
				_throws.append({"p": p, "aim": aim, "at": _clock, "life": 0.20, "reach": reach, "size": 1.6 if finish else 1.2, "cell": 4.0})
			_particles.burst(_flat(p + aim * minf(reach, 5.0) * 0.8, 30.0), 3, color, 220.0, _proj(aim).angle(), 0.4, 0.2, 0.0, 4.0)
		"arc":
			var slow: bool = w.damage >= 1.5
			var angle: float = minf(float(w.angle) * (1.3 if finish else 1.0), 360.0)
			_slash(p, aim, reach, angle, color, (0.34 if slow else 0.22) + (0.08 if finish else 0.0), -1.0 if second else 1.0)
			if finish:
				_slash(p, aim, reach * 0.7, angle, EMBER, 0.30, -1.0, 0.04)
				_disc_fx(MarksView.RING, p, reach, color, 0.34, true)
				_particles.burst(_flat(p + aim * 1.4, 26.0), 14, color, 400.0, _proj(aim).angle(), 1.1, 0.34, 160.0, 6.0)
			if slow:
				_add_trauma(0.16)
				_disc_fx(MarksView.RING, p + aim * 1.5, reach * 0.8, Color("#e8c48a"), 0.35, true)
				_particles.burst(_flat(p + aim * 1.8), 10, DUST, 240.0, _proj(aim).angle(), 0.9, 0.5, -20.0, 12.0)
		"chain":
			_disc_fx(MarksView.RING, p + aim * 0.8, 2.0 if finish else 1.0, color, 0.24, false, 34.0)


## Frappe chargée : une signature par arme, plus ample quand la charge est pleine.
func _strike_heavy(weapon: String, h: Dictionary, p: Vector2, aim: Vector2, force: float) -> void:
	var reach: float = h.reach
	var side := Vector2(-aim.y, aim.x)
	var big := lerpf(0.6, 1.0, force)
	_add_trauma(0.25 + 0.3 * force)
	if force >= 1.0:
		_wide_flash(0.07, GOLD)
	match weapon:
		"spear":
			# La fente : la trace part d'où le roi s'est élancé.
			var from := p - aim * float(h.get("lunge", 0.0)) * force
			var span := reach + float(h.get("lunge", 0.0)) * force
			_thrust(from, aim, span, float(h.width) * 2.6 * big, GOLD, 0.42)
			for s: float in [-1.0, 1.0]:
				_push_fx(MarksView.STREAK, from + aim * span * 0.4 + side * s * float(h.width) * 1.1, _proj(aim * span * 0.8), _proj(side * 0.5), EMBER, 0.36, false, 26.0, 0.0)
			_disc_fx(MarksView.RING, p + aim * reach * 0.9, 2.2 * big, DIVINE, 0.34, false, 26.0)
			_disc_fx(MarksView.RING, from, 1.8, DUST, 0.4, true)
			_particles.burst(_flat(p + aim * 3.0, 30.0), 18, GOLD, 520.0, _proj(aim).angle(), 0.5, 0.36, 100.0, 6.0)
			_particles.burst(_flat(from), 12, DUST, 220.0, _proj(-aim).angle(), 0.8, 0.5, -20.0, 12.0)
		"sword":
			_slash(p, aim, reach + 0.3, 360.0, GOLD, 0.40, 1.0)
			_slash(p, aim, reach * 0.74, 360.0, DIVINE, 0.34, 1.0, 0.07)
			_disc_fx(MarksView.RING, p, reach * 1.1, GOLD, 0.40, true)
			for k in 14:
				var a := k / 14.0 * TAU
				_particles.burst(_flat(p + Vector2(cos(a), sin(a)) * reach * 0.7, 20.0), 1, GOLD, 300.0, Vector2(-sin(a), cos(a) * 0.65).angle(), 0.2, 0.34, 0.0, 6.0)
		"club":
			_disc_fx(MarksView.CRACKS, p, reach * 1.15 * big, Color(0.07, 0.04, 0.03, 0.95), 1.5, true)
			_disc_fx(MarksView.CRACKS, p, reach * 0.9 * big, Color(1.0, 0.55, 0.18, 0.8), 0.5, true)
			_disc_fx(MarksView.RING, p, reach * 1.25, Color("#e8c48a"), 0.5)
			_disc_fx(MarksView.RING, p, reach * 0.8, GOLD, 0.34, false, 0.0, 0.06)
			for k in 26:
				var a := k / 26.0 * TAU
				var q := p + Vector2(cos(a), sin(a)) * reach * _rng.randf_range(0.4, 0.95)
				_particles.burst(_flat(q), 1, DUST, 260.0, Vector2(cos(a), sin(a) * 0.65).angle(), 0.3, 0.7, -30.0, 14.0)
			_particles.burst(_flat(p), 18, Color("#4b3524"), 460.0, -PI * 0.5, 1.1, 0.7, 900.0, 8.0)
		"disc":
			_disc_fx(MarksView.RING, p + aim * 0.8, 2.6, GOLD, 0.32, false, 34.0)
			_box_fx(MarksView.STAR, p + aim * 0.9, 96.0, 96.0, DIVINE, 0.2, 36.0)
		"bow":
			var mid := (int(h.rays) - 1) * 0.5
			for n in int(h.rays):
				var ray := aim.rotated(deg_to_rad((n - mid) * float(h.spread)))
				_thrust(p, ray, reach, float(h.width) * 1.8, GOLD if n != int(mid) else DIVINE, 0.44)
				_throws.append({"p": p, "aim": ray, "at": _clock, "life": 0.24, "reach": reach, "size": 1.3, "cell": 4.0})
			_disc_fx(MarksView.RING, p + aim, 1.8, GOLD, 0.3, false, 34.0)


func _thrust(p: Vector2, aim: Vector2, reach: float, width: float, color: Color, life: float) -> void:
	_push_fx(MarksView.THRUST, p + aim * reach * 0.5, _proj(aim * reach), _proj(Vector2(-aim.y, aim.x) * width), color, life, false, 30.0, 0.0)


## turn : sens du balayage, 1 ou -1.
func _slash(p: Vector2, aim: Vector2, reach: float, angle: float, color: Color, life: float, turn: float, delay := 0.0) -> void:
	_push_fx(MarksView.SLASH, p, _proj(aim * reach * 2.0), _proj(Vector2(-aim.y, aim.x) * reach * 2.0 * turn), color, life, false, 24.0, delay, deg_to_rad(minf(angle, 359.0) * 0.5))


func _on_swing(e: Array) -> void:
	var kind: String = e[4]
	var w: Dictionary = _data.content.weapons[e[2]]
	var wait := float(w.windup) * (0.6 if kind == "riposte" else 1.0)
	if kind == "heavy":
		wait = HEAVY_WAIT
		_big_hold = 0.05 + 0.05 * float(e[5])
	elif kind in ["finish", "riposte"]:
		_big_hold = 0.05 if kind == "finish" else 0.08
	_big_until = _clock + wait + 0.12
	_crowd.king_kind = kind
	_crowd.king_wind = wait
	_strikes.append([_clock + wait, e[2], e[3], kind, e[5]])


func _on_power(e: Array) -> void:
	var p := Vector2(e[2], e[3])
	var aim: Vector2 = e[4]
	var reach: float = e[5]
	var d: Dictionary = _data.content.powers[e[1]]
	match e[1]:
		"shield_bash":
			var side := Vector2(-aim.y, aim.x)
			_push_fx(MarksView.CONE, p, _proj(aim * reach * 2.0), _proj(side * reach * 2.0), Color(1.0, 0.84, 0.48), 0.42, false, 14.0, 0.0, deg_to_rad(float(d.angle) * 0.5))
			_disc_fx(MarksView.STAMP, p + aim * 0.9, 1.3, DIVINE, 0.22, false, 36.0)
			for _k in 24:
				var a := aim.rotated(_rng.randf_range(-0.5, 0.5) * deg_to_rad(float(d.angle)))
				_particles.burst(_flat(p + a * _rng.randf_range(0.8, reach * 0.8), 8.0), 1, DUST, 460.0, _proj(a).angle(), 0.1, 0.5, -20.0, 14.0)
			_add_trauma(0.45)
			_hold = maxf(_hold, 0.07)
			_crowd.show_gesture("attack", 0.28)
		"spear_throw":
			_thrust(p, aim, reach, float(d.width) * 2.4, GOLD, 0.55)
			_push_fx(MarksView.STREAK, p + aim * reach * 0.5, _proj(-aim * reach), _proj(Vector2(-aim.y, aim.x) * 0.5), DIVINE, 0.7, false, 32.0, 0.0)
			_throws.append({"p": p, "aim": aim, "at": _clock, "life": reach * 0.006, "reach": reach, "size": 2.4, "cell": 5.0})
			_disc_fx(MarksView.RING, p + aim, 2.4, DIVINE, 0.32, false, 30.0)
			_wide_flash(0.07, DIVINE)
			_add_trauma(0.4)
			_hold = maxf(_hold, 0.05)
			_crowd.show_gesture("attack", 0.34)
		"leap":
			_disc_fx(MarksView.RING, p, 2.0, Color("#e8c48a"), 0.34, true)
			_particles.burst(_flat(p), 18, DUST, 260.0, NAN, 1.0, 0.5, -30.0, 14.0)
		"royal_guard":
			_disc_fx(MarksView.RING, p, reach, GOLD, 0.6, true)
			_disc_fx(MarksView.GLOW, p, reach * 0.8, Color(GOLD, 0.5), 0.5)
			_box_fx(MarksView.BEAM, p, 120.0, 460.0, GOLD, 0.8, 230.0)
			_particles.burst(_flat(p, 30.0), 24, GOLD, 320.0, NAN, 1.0, 0.8, -160.0, 6.0)
			_add_trauma(0.15)
		"whirlwind":
			_disc_fx(MarksView.RING, p, reach, GOLD, 0.3)
		"banner":
			_disc_fx(MarksView.RING, p, reach, GOLD, 0.7, true)
			_box_fx(MarksView.BEAM, p, 90.0, 520.0, GOLD, 0.9, 260.0)
			_particles.burst(_flat(p), 22, DUST, 260.0, NAN, 1.0, 0.6, -30.0, 14.0)
			_add_trauma(0.25)
			_hold = maxf(_hold, 0.04)


func _on_rank(e: Array) -> void:
	var p := _pos(e[1])
	if int(e[2]) >= 3:
		_box_fx(MarksView.BEAM, p, 46.0, 240.0, GOLD, 0.7, 120.0)
		_particles.burst(_flat(p, 60.0), 10, GOLD, 160.0, NAN, 1.0, 0.6, -60.0, 4.0)
	else:
		_particles.burst(_flat(p, 66.0), 3, GOLD, 110.0, NAN, 1.0, 0.45, -40.0, 4.0)


# ------------------------------------------------------------------ Image

func render(blend: float, dt: float) -> void:
	if _sim == null:
		return
	var t0 := Time.get_ticks_usec()
	dt = minf(dt, 0.1)
	_clock += dt
	_move_camera(dt)
	var cam := roundf(_cam)
	_bodies.follow(cam)
	(_terrain.material as ShaderMaterial).set_shader_parameter("cam", cam)
	(_dust.material as ShaderMaterial).set_shader_parameter("cam", cam)
	# Gros coup : la foule se fige un instant, les éclats continuent.
	_hold = maxf(_hold - dt, 0.0)
	if _hold <= 0.0:
		_bodies.advance(dt)
		_track_king(dt)
		_track_rocks()
		_crowd.ghost_kind = _ghost.kind
		_crowd.ghost_at = _ghost_center()
		_crowd.ghost_ok = _ghost.ok
		_crowd.render(_sim, cam, blend, _clock)
		_bars.bars = _crowd.bars
		_bars.queue_redraw()
	else:
		_crowd.bars.clear()
	_ambient(dt)
	_draw_low(cam, blend)
	_draw_marks(cam, blend)
	_particles.advance(dt, cam)
	_lights(dt)
	cost_usec = Time.get_ticks_usec() - t0


func _move_camera(dt: float) -> void:
	var before := roundf(_cam)
	var target := _cam_target()
	_cam = lerpf(_cam, target, 1.0 - exp(-dt * (5.0 if focus_x < 0.0 else 3.5)))
	if _hold > 0.0:
		# Foule figée : elle doit rester calée sur le sol.
		_cam = before
	_trauma = maxf(_trauma - dt * 1.9, 0.0)
	var amount := _trauma * _trauma * 13.0 if shake else 0.0
	_stage.position = Vector2(roundf(sin(_clock * 71.0) * amount), roundf(cos(_clock * 87.0) * amount * 0.7))


func _ghost_center() -> Vector2:
	if _ghost.kind == "":
		return Vector2.ZERO
	var hh: float = float(_data.bal.builds[_ghost.kind].h) * 0.5
	var at: Vector2 = _ghost.at
	return Vector2(at.x, clampf(at.y, hh, float(_data.bal.field.depth) - hh))


func _track_king(dt: float) -> void:
	var trail := _crowd.trail
	for i in range(trail.size() - 1, -1, -1):
		trail[i].a -= dt * 3.2
		if trail[i].a <= 0.0:
			trail.remove_at(i)
	if _sim.king_dash > 0.0 and _sim.king_down <= 0.0 and trail.size() < 8:
		var f := _crowd.king_frame(_sim, 1.0, _clock)
		trail.append({"x": _sim.x[_sim.king], "y": _sim.y[_sim.king], "a": 0.6, "column": f.x, "row": f.y, "face": 1.0 if _sim.face[_sim.king] >= 0 else -1.0, "hop": _crowd.king_hop(_sim, 1.0)})
	while not _strikes.is_empty() and _strikes[0][0] <= _clock:
		var s: Array = _strikes.pop_front()
		_strike(s[1], s[2], s[3], s[4])
	# Charge pleine : un éclat, une seule fois.
	var full := _sim.king_charge >= float(_data.bal.king.charge_time) - 0.001
	if full and not _charged:
		var p := _pos(_sim.king)
		_box_fx(MarksView.STAR, p, 96.0, 96.0, DIVINE, 0.26, 50.0)
		_disc_fx(MarksView.RING, p, 1.9, GOLD, 0.3, true)
		_particles.burst(_flat(p, 46.0), 12, GOLD, 260.0, NAN, 1.0, 0.4, -40.0, 6.0)
	_charged = full
	if _sim.king_spin > 0.0 and _rng.randf() < dt * 40.0:
		var a := _rng.randf() * TAU
		_particles.burst(_flat(_pos(_sim.king) + Vector2(cos(a), sin(a)) * 2.6), 1, DUST, 260.0, Vector2(-sin(a), cos(a) * 0.65).angle(), 0.2, 0.5, -20.0, 12.0)


func _track_rocks() -> void:
	_crowd.rocks.clear()
	for g in _sim.telegraphs:
		if g.kind == "rock" and g.src >= 0 and g.t < g.total * 0.6:
			_crowd.rocks.append({"from": _pos(g.src), "to": Vector2(g.x, g.y), "k": 1.0 - g.t / (g.total * 0.6)})


## Poussière sous les pas et braises dans l'air.
func _ambient(dt: float) -> void:
	if _rng.randf() < dt * 7.0:
		_particles.burst(Vector2(_cam + _rng.randf_range(0.0, 1920.0), _rng.randf_range(420.0, 940.0)), 1, Color(1.0, 0.62, 0.25, 0.8), 40.0, -0.4, 0.6, 3.0, -14.0, 4.0)
	var tries := int(dt * 260.0) + 1
	for _k in tries:
		if _sim.foes_hi <= BattleSim.FOE:
			break
		var i := _rng.randi_range(BattleSim.FOE, _sim.foes_hi - 1)
		if _sim.alive[i] and _sim.moving[i] and _rng.randf() < 0.35:
			_particles.burst(_flat(_pos(i)), 1, Color(DUST, 0.30), 26.0, NAN, 1.0, 0.55, -24.0, 8.0)
	for c in _sim.charges:
		if _sim.alive[c.i]:
			_particles.burst(_flat(_pos(c.i) + Vector2(0, _rng.randf_range(-0.6, 0.6))), 1, DUST, 120.0, NAN, 1.0, 0.7, -30.0, 14.0)
	for b in _sim.builds:
		if b.building > 0.0 and _rng.randf() < dt * 24.0:
			_particles.burst(_flat(Vector2(b.x, b.y + _rng.randf_range(-0.5, 0.5) * b.h)), 1, DUST, 110.0, NAN, 1.0, 0.6, -20.0, 12.0)
		elif b.burning > 0.0 and _rng.randf() < dt * 30.0:
			_particles.burst(_flat(Vector2(b.x + _rng.randf_range(-0.4, 0.4) * b.w, b.y + _rng.randf_range(-0.5, 0.5) * b.h), 40.0), 1, EMBER, 70.0, -PI * 0.5, 0.7, 1.1, -140.0, 6.0)


## Sous la foule : huile et ombres des traits ; au-dessus : les traits eux-mêmes.
func _draw_low(cam: float, blend: float) -> void:
	_low.n = 0
	_shots.n = 0
	var clear := Color(0, 0, 0, 0)
	for b in _sim.builds:
		if b.kind == "oil":
			_low.put(_atlas.index.oil, SpriteBatch.OVERLAY, 0.5, 0.0, b.x * PX - cam, TOP + b.y * PY, 1.0, 1.0, clear)
	if _ghost.kind == "oil":
		var at := _ghost_center()
		_low.put(_atlas.index.oil, SpriteBatch.OVERLAY, 0.5, 0.0, at.x * PX - cam, TOP + at.y * PY, 1.0, 1.0,
				Color(0.6, 0.9, 0.5, 0.3) if _ghost.ok else Color(1.0, 0.25, 0.15, 0.6), 0.8)
	var pivot := _atlas.anchors[_atlas.fx]
	for i in _sim.shot_n:
		var dur := _sim.shot_dur[i]
		var k := clampf((_sim.shot_t[i] + (blend - 1.0) * BattleSim.DT) / dur, 0.0, 1.0)
		var x0 := _sim.shot_x0[i]
		var x1 := _sim.shot_x1[i]
		var x := lerpf(x0, x1, k) * PX - cam
		if x < -60.0 or x > 1980.0:
			continue
		var y := TOP + lerpf(_sim.shot_y0[i], _sim.shot_y1[i], k) * PY
		var kind := _sim.shot_kind[i]
		var span := absf(x1 - x0) * PX
		var peak := 60.0 + span * (0.34 if kind == BattleSim.SHOT_ARROW else (0.22 if kind == BattleSim.SHOT_JAVELIN else 0.42))
		var h := 34.0 * (1.0 - k) + 4.0 * peak * k * (1.0 - k)
		var dx := (x1 - x0) * PX
		var dy := (_sim.shot_y1[i] - _sim.shot_y0[i]) * PY + 34.0 - 4.0 * peak * (1.0 - 2.0 * k)
		_low.put(_atlas.fx, SpriteBatch.OVERLAY, 0.0, 0.0, x, y, 0.42 if kind != BattleSim.SHOT_POT else 0.6, 0.4, clear, 0.42)
		if kind == BattleSim.SHOT_POT:
			_shots.put_rotated(_atlas.fx, SpriteBatch.OVERLAY, 15.0, 0.0, x, y - h, 1.2, 1.2, _clock * 9.0, pivot, clear)
			if _rng.randf() < 0.5:
				_particles.burst(Vector2(x + cam, y - h), 1, Color("#8fe06a"), 40.0, NAN, 1.0, 0.4, -60.0, 6.0)
		else:
			# Une volée part de 300 mains à la fois : javelots courts et pâles au départ, pour ne pas couvrir la troupe.
			var javelin := kind == BattleSim.SHOT_JAVELIN
			var size := 0.6 if javelin else 1.0
			_shots.put_rotated(_atlas.fx, SpriteBatch.OVERLAY, 5.0 if javelin else 4.0, 0.0, x, y - h, size, size, atan2(dy, dx), pivot, clear,
					lerpf(0.35, 1.0, minf(k / 0.35, 1.0)) if javelin else 1.0)
	_low.commit()
	for i in range(_discs.size() - 1, -1, -1):
		var d := _discs[i]
		var k: float = (_clock - d.at) / d.life
		var pts: PackedVector2Array = d.points
		if k >= 1.0:
			_discs.remove_at(i)
			continue
		for g in 4: # le disque et sa traînée
			var u := clampf(k - g * 0.045, 0.0, 1.0) * (pts.size() - 1)
			var j := mini(int(u), pts.size() - 2)
			var p := pts[j].lerp(pts[j + 1], u - j)
			_shots.put(_atlas.fx, SpriteBatch.OVERLAY, 12.0, 0.0, p.x * PX - cam, TOP + p.y * PY - 34.0, d.size - g * 0.2, d.size - g * 0.2, Color(1.0, 0.9, 0.6, 0.2 * g), 1.0 - g * 0.24)
	for i in range(_throws.size() - 1, -1, -1):
		var t := _throws[i]
		var k: float = (_clock - t.at) / t.life
		if k >= 1.0:
			_throws.remove_at(i)
			continue
		var p: Vector2 = t.p + t.aim * t.reach * k
		_shots.put_rotated(_atlas.fx, SpriteBatch.OVERLAY, t.cell, 0.0, p.x * PX - cam, TOP + p.y * PY - 30.0, t.size, t.size, _proj(t.aim).angle(), pivot, Color(1.0, 0.95, 0.75, 0.5))
	_shots.commit()


func _draw_marks(cam: float, blend: float) -> void:
	_ground.begin()
	_behind.begin()
	_over.begin()
	var off := Vector2(-cam, 0)
	for i in range(_burns.size() - 1, -1, -1):
		var b := _burns[i]
		var k: float = (_clock - b.at) / b.life
		if k >= 1.0:
			_burns.remove_at(i)
			continue
		_ground.disc(MarksView.SCORCH, _flat(b.p) + off, b.r * 1.2, Color(0.07, 0.04, 0.04, 0.6 * (1.0 - k * k)), 0.0, b.seed)
	for b in _sim.builds:
		if b.kind == "oil" and b.burning > 0.0:
			_ground.disc(MarksView.GLOW, _flat(Vector2(b.x, b.y)) + off, float(b.h) * 0.8, Color(1.0, 0.5, 0.15, 0.8))
			for k in 18:
				var p := Vector2(b.x + (fposmod(k * 0.618, 1.0) - 0.5) * b.w * 0.95, b.y + ((k + 0.5) / 18.0 - 0.5) * b.h)
				_over.box(MarksView.FLAME, _flat(p, 38.0) + off, 76.0, 112.0, Color(1, 1, 1, 0.92), maxf(0.0, 0.5 - float(b.burning)), k * 0.13)
	# Halo du roi, avec un repère de visée.
	var s := _sim
	if s.allies > 0 and s.king_down <= 0.0:
		var i := s.king
		var p := Vector2(lerpf(s.px[i], s.x[i], blend), lerpf(s.py[i], s.y[i], blend))
		_ground.disc(MarksView.GLOW, _flat(p) + off, 2.6, Color(1.0, 0.78, 0.36, 0.55))
		_ground.disc(MarksView.HALO, _flat(p) + off, 1.35, Color(1.0, 0.84, 0.42, 1.0))
		_draw_king_state(p, off)
		_behind.box(MarksView.GLOW, _flat(p, 34.0) + off, 190.0, 210.0, Color(0.04, 0.02, 0.02, 0.85))
		_behind.disc(MarksView.HALO, _flat(p) + off, 1.35, Color(1.0, 0.84, 0.42, 0.45))
		var tip := p + s.king_aim * 1.75
		_ground.quad(MarksView.THRUST, _flat(tip) + off - (_proj(s.king_aim) * 0.7 + _proj(Vector2(-s.king_aim.y, s.king_aim.x)) * 0.8) * 0.5,
				_proj(s.king_aim) * 0.7, _proj(Vector2(-s.king_aim.y, s.king_aim.x)) * 0.8, Color(1.0, 0.86, 0.45), 0.34)
	if not s.banner.is_empty():
		# L'étendard : sa zone, bien lisible même au plus fort de la mêlée.
		var c := Color(1.0, 0.80, 0.36, minf(1.0, float(s.banner.t)))
		var at := _flat(Vector2(s.banner.x, s.banner.y)) + off
		_ground.disc(MarksView.AURA, at, s.banner.r, c, 0.0, 0.0, 1.0)
		_over.disc(MarksView.AURA, at, s.banner.r, Color(c, 0.35 * c.a), 0.0, 0.0, 1.0)
	for i in BattleSim.FOE:
		if s.guard[i] > 0.0 and s.alive[i]:
			_ground.disc(MarksView.AURA, _flat(Vector2(s.x[i], s.y[i])) + off, 0.62, Color(1.0, 0.86, 0.45, minf(1.0, s.guard[i] * 2.0)))
	var flames := 0
	for e in range(BattleSim.FOE, s.foes_hi):
		if s.burn[e] > 0.0 and s.alive[e]:
			flames += 1
			if flames > MAX_FLAMES:
				break
			var big := s.radius_of(e) * 90.0
			_over.box(MarksView.FLAME, _flat(Vector2(s.x[e], s.y[e] + 0.05), 24.0 + big * 0.3) + off, 26.0 + big * 0.5, 40.0 + big, Color(1, 1, 1, 0.85), maxf(0.0, 0.4 - s.burn[e]), e * 0.137)
	for d in s.drops:
		var c: Color = DROP_COLORS.get(d.kind, GOLD)
		var at := _flat(Vector2(d.x, d.y)) + off
		_ground.disc(MarksView.GLOW, at, 1.5 + 0.15 * sin(_clock * 4.0), Color(c, 0.85))
		_ground.box(MarksView.BEAM, at - Vector2(0, 90), 44.0, 180.0, Color(c, 0.7))
	for g in s.telegraphs:
		_draw_zone(g, blend, off)
	var line := (_clock - _line_at) / 1.6
	if line < 1.0:
		_over.box(MarksView.LINE, Vector2(_line_x * PX - cam + 12.0, TOP + 312.0), 76.0, 624.0, Color(1.0, 0.84, 0.42, 0.95), line)
	if _ghost.kind != "":
		var d: Dictionary = _data.bal.builds[_ghost.kind]
		_ground.box(MarksView.FOOT, _flat(_ghost_center()) + off, float(d.w) * PX, float(d.h) * PY, Color(0.85, 1.0, 0.6) if _ghost.ok else Color(1.0, 0.3, 0.18), 0.0, 0.0,
				0.0 if _ghost.ok else 1.0)
	for i in range(_fx.size() - 1, -1, -1):
		var f := _fx[i]
		var k: float = (_clock - f.at) / f.life
		if k >= 1.0:
			_fx.remove_at(i)
			continue
		if k < 0.0:
			continue
		var color: Color = f.color
		var u := k
		match f.shape:
			MarksView.RING:
				u = 1.0 - (1.0 - k) * (1.0 - k)
			MarksView.GLOW:
				color.a *= 1.0 - k
			MarksView.FLAME:
				u = maxf(0.0, k - 0.4) * 1.2
		var node := _ground if f.ground else _over
		node.quad(f.shape, _flat(f.p, f.lift) + off - (f.a + f.b) * 0.5, f.a, f.b, color, u, f.seed, f.extra)
	_ground.commit()
	_behind.commit()
	_over.commit()


## Au pied du roi : jauge de charge, riposte prête, tourbillon.
func _draw_king_state(p: Vector2, off: Vector2) -> void:
	var s := _sim
	var at := _flat(p) + off
	if s.king_charge > 0.0:
		var k := clampf(s.king_charge / float(_data.bal.king.charge_time), 0.0, 1.0)
		for m: MarksView in [_ground, _over]:
			m.disc(MarksView.GAUGE, at, 1.75, Color(Color(1.0, 0.60, 0.20).lerp(DIVINE, k * k), 1.0 if m == _ground else 0.55), k, 0.0, 1.0 if k >= 1.0 else 0.0)
	elif s.king_riposte > 0.0:
		_ground.disc(MarksView.AURA, at, 1.8, Color(SILVER, minf(1.0, s.king_riposte * 3.0)), 0.0, 0.0, 3.0)
		_over.box(MarksView.GLOW, at - Vector2(0, 40), 120.0, 130.0, Color(SILVER, 0.35))
	if s.king_spin > 0.0:
		var r: float = float(_data.content.powers.whirlwind.radius)
		_over.disc(MarksView.SWIRL, at - Vector2(0, 26), r, Color(1.0, 0.82, 0.42, 0.9))
		_ground.disc(MarksView.SWIRL, at, r * 1.06, Color(0.5, 0.36, 0.22, 0.7))


func _draw_zone(g: Dictionary, blend: float, off: Vector2) -> void:
	var k := clampf(1.0 - (float(g.t) - blend * BattleSim.DT) / float(g.total), 0.0, 1.0)
	var color := DIVINE if g.kind == "lightning" else EMBER
	if g.shape == "lane":
		var dir: Vector2 = g.dir
		var from := Vector2(g.x, g.y)
		var side := Vector2(-dir.y, dir.x).normalized()
		var a := _proj(dir * float(g.len))
		var b := _proj(side * float(g.r) * 2.0)
		_ground.quad(MarksView.LANE, _flat(from) + off - b * 0.5, a, b, color, k)
		_over.quad(MarksView.LANE, _flat(from) + off - b * 0.5, a, b, color, k, 0.0, 1.0)
		return
	var at := _flat(Vector2(g.x, g.y)) + off
	_ground.disc(MarksView.ZONE, at, g.r, color, k)
	_over.disc(MarksView.ZONE_RIM, at, g.r, color.lightened(0.15), k)
	if g.kind == "lightning":
		_over.box(MarksView.BEAM, at - Vector2(0, 260), 46.0, 520.0, Color(DIVINE, 0.25 + 0.4 * k))


func _lights(dt: float) -> void:
	_flash = maxf(_flash - dt * 0.7, 0.0)
	_white.color.a = _flash
	_white.visible = _flash > 0.0
	# Liseré lumineux commun : cri (or), rage (rouge vif), égide (bleu pâle). Les couleurs des hommes ne bougent presque pas.
	var want := Color(0, 0, 0, 0)
	var pulse := 0.85 if reduced_flash else 0.8 + 0.2 * sin(_clock * 5.0)
	if _sim.aegis_time > 0.0:
		want = Color(0.50, 0.72, 1.0, pulse)
	elif _sim.rage_time > 0.0:
		want = Color(1.0, 0.16, 0.10, pulse * 0.6)
	elif _sim.warcry_time > 0.0:
		want = Color(1.0, 0.70, 0.28, pulse)
	_glow = _glow.lerp(want, minf(dt * 8.0, 1.0))
	_crowd.men.mat.set_shader_parameter("ally_glow", _glow)
	var low := 0.0
	if _sim.king_down > 0.0:
		low = 1.0
	elif _sim.hp[_sim.king] < _sim.max_hp[_sim.king] * 0.35:
		low = 0.7
	_danger = lerpf(_danger, low if _sim.allies > 0 else 0.0, minf(dt * 4.0, 1.0))
	(_grade.material as ShaderMaterial).set_shader_parameter("danger", _danger)
