## La foule : 300 hoplites, les ennemis, constructions, bonus et corps en vol, triés par profondeur dans un seul lot.
## Les ombres réutilisent le même lot avec le même shader en mode « shadows ».
class_name CrowdView
extends Node2D

const CAPACITY := 1800
const FOE := BattleSim.FOE
const DT := BattleSim.DT
## Numéros des éléments qui ne sont pas des combattants, dans la clé de tri.
const FLYING := 1000
const BUILDS := 1100
const DROPS := 1200
const ROCKS := 1300
const GHOST := 1400
const HELMET := 1401
const BANNER := 1402
const TRAIL := 1410
## Hauteur du bond, en pixels d'écran.
const LEAP := 190.0
const NONE := Color(0, 0, 0, 0)
## Tenues des hoplites : part cumulée de la troupe. Chaque homme garde la sienne toute la partie.
const LOOKS := {"hoplite": 0.40, "hoplite_b": 0.65, "hoplite_d": 0.90, "hoplite_c": 1.0}
const FX_SHIELD_UP := 1.0
const FX_SHIELD_FRONT := 2.0
const BADGES: Array[String] = ["rank_1", "rank_2", "rank_3"]
const FX_STAR := 8.0
const FX_CHEVRON := 13.0

var atlas: SpriteAtlas
var bodies: BodiesView
var men := SpriteBatch.new()
## Flaques d'huile et ombres des projectiles, sous la foule.
var low: SpriteBatch
## Le roi, dessiné par-dessus la foule : il ne se perd jamais dans la masse.
var front: SpriteBatch
## Barres de vie à dessiner : [x, y, part, largeur].
var bars: Array[Vector4] = []
var ghost_kind := ""
var ghost_at := Vector2.ZERO
var ghost_ok := false
## Rochers en vol : {from, to, k}.
var rocks: Array[Dictionary] = []
## Dernières positions du roi en ruée : {x, y, a}.
var trail: Array[Dictionary] = []
var posture_clock := -10.0
var old_posture := "phalanx"
var drawn := 0
## Dernier coup du roi et durée de son élan.
var king_kind := ""
var king_wind := 0.1
## Champion de la dernière vague : sa couronne se voit de loin.
var champion := -1

var _keys := PackedInt64Array()
var _tint_king := PackedFloat32Array()
var _tint_men := PackedFloat32Array()
var _king_hit := PackedInt32Array()
var _variation := PackedFloat32Array()
# Par type (0 = hoplite, 1.. = ennemis) : planche et animations à plat.
var _sheet := PackedInt32Array()
var _walk_row := PackedInt32Array()
var _walk_n := PackedInt32Array()
var _walk_fps := PackedFloat32Array()
var _atk_row := PackedInt32Array()
var _atk_n := PackedInt32Array()
var _atk_fps := PackedFloat32Array()
var _atk_hit := PackedInt32Array()
var _idle_row := PackedInt32Array()
var _wind := PackedFloat32Array()
var _heavy := PackedByteArray()
var _king_sheet := 0
var _gesture := ""
var _gesture_t := 0.0
var _clock := 0.0
var _badge := PackedInt32Array()
var _laurel := 0
## Par homme : son entrée dans les tableaux par type.
var _look := PackedInt32Array()
var _ally_wind := 0.2


func setup(atlas_: SpriteAtlas, info: PackedVector4Array, bodies_: BodiesView, low_: SpriteBatch, front_: SpriteBatch, bal: Dictionary) -> void:
	atlas = atlas_
	bodies = bodies_
	low = low_
	front = front_
	_tint_king.resize(16)
	_tint_men.resize(16)
	_king_hit.resize(BattleSim.CAP)
	_king_hit.fill(-1000)
	_variation.resize(BattleSim.CAP)
	for i in BattleSim.CAP:
		_variation[i] = float((i * 7919) % 61) / 64.0
	_ally_wind = bal.ally.windup
	_king_sheet = atlas.index.king
	for name in BADGES:
		_badge.append(atlas.index[name])
	_laurel = atlas.index.laurel_small
	_register("hoplite", _ally_wind, false)
	for id: String in bal.enemies:
		_register(id, bal.enemies[id].windup, bal.enemies[id].radius >= 0.8)
	var kinds := {}
	for name: String in LOOKS:
		kinds[name] = 0
		if name != "hoplite" and atlas.index.has(name):
			kinds[name] = _sheet.size()
			_register(name, _ally_wind, false)
	_look.resize(FOE)
	for i in FOE:
		_look[i] = kinds[look_of(i)]
	men.setup(atlas, info, CAPACITY)
	var shade := MultiMeshInstance2D.new()
	shade.multimesh = men.multimesh
	shade.texture = atlas.texture
	var m := ShaderMaterial.new()
	men.set_material_for(m, info)
	m.set_shader_parameter("shadows", true)
	shade.material = m
	add_child(shade)
	add_child(men)


## Tenue de l'homme i.
static func look_of(i: int) -> String:
	var r := fposmod((i + 1) * 0.6180339887, 1.0)
	for name: String in LOOKS:
		if r < LOOKS[name]:
			return name
	return "hoplite"


func _register(name: String, wind: float, heavy: bool) -> void:
	var k: int = atlas.index.get(name, atlas.index.levy)
	var a := atlas.animations[k]
	_sheet.append(k)
	_idle_row.append(a.idle.row)
	_walk_row.append(a.walk.row)
	_walk_n.append(a.walk.frames)
	_walk_fps.append(a.walk.fps)
	_atk_row.append(a.attack.row)
	_atk_n.append(a.attack.frames)
	_atk_fps.append(a.attack.fps)
	_atk_hit.append(clampi(a.attack.hit_frame, 0, a.attack.frames - 1))
	_wind.append(wind)
	_heavy.append(1 if heavy else 0)


func clear() -> void:
	rocks.clear()
	trail.clear()
	_king_hit.fill(-1000)
	posture_clock = -10.0
	king_kind = ""
	_gesture_t = 0.0
	champion = -1


## Geste du roi sans coup d'arme : un pouvoir.
func show_gesture(anim: String, seconds: float) -> void:
	_gesture = anim
	_gesture_t = _clock + seconds


## Le roi porte sa vraie arme ; repli sur la lance si la planche manque.
func use_weapon(weapon: String) -> void:
	_king_sheet = atlas.index.get("king_" + weapon, atlas.index.king)


func variation(i: int) -> float:
	return _variation[i]


func sheet_of(i: int, type: int, king: bool) -> int:
	return _king_sheet if king else _sheet[_look[i] if type < 0 else type + 1]


func set_tint(tick: int, men_: float, king: float) -> void:
	_tint_men[tick & 15] = men_
	_tint_king[tick & 15] = king


func hit_by_king(i: int, tick: int) -> void:
	_king_hit[i] = tick


func render(s: BattleSim, cam_x: float, blend: float, clock: float) -> void:
	_clock = clock
	# 1. Clés de tri : profondeur, puis rang (l'arrière d'abord), puis numéro.
	_keys.clear()
	bars.clear()
	var alive := s.alive
	var xs := s.x
	var ys := s.y
	var pxs := s.px
	var pys := s.py
	var rank := s.rank
	var x0 := cam_x / 40.0 - 3.5
	var x1 := (cam_x + 1920.0) / 40.0 + 3.5
	for i in FOE:
		if alive[i] and xs[i] > x0 and xs[i] < x1:
			_keys.append((int(ys[i] * 32.0) + 64 - mini(rank[i], 14) << 12) | i)
	for i in range(FOE, s.foes_hi):
		if alive[i] and xs[i] > x0 and xs[i] < x1:
			_keys.append((int(ys[i] * 32.0) + 64 << 12) | i)
	_special_keys(s)
	_keys.sort()

	# 2. Une image par clé, du fond vers l'avant.
	men.n = 0
	var buf := men.buffer
	var n := 0
	var types := s.type
	var face := s.face
	var moving := s.moving
	var atk := s.atk_tick
	var hit := s.hit_tick
	var stun := s.stun
	var wind := s.wind
	var air := s.air
	var galons := s.galons
	var laurels := s.laurels
	var guard := s.guard
	var burn := s.burn
	var near_x := s.x[s.king]
	var near_y := s.y[s.king]
	var king := s.king
	var tick := s.tick
	var scale := atlas.scale
	var posture := s.posture
	var phalanx := posture == "phalanx"
	var tortoise := posture == "tortoise"
	var since_posture := clock - posture_clock
	var fx_f := atlas.frames[atlas.fx]
	var fx_sheet := atlas.fx + SpriteBatch.MODE * SpriteBatch.OVERLAY
	for key in _keys:
		if n >= CAPACITY - 4:
			break
		var i := key & 4095
		if i >= FLYING or i == king:
			men.n = n
			if i == king:
				_draw_king(s, cam_x, blend, clock)
			else:
				_draw_special(i, s, cam_x, clock)
			n = men.n
			continue
		var ally := i < FOE
		var k := _look[i] if ally else types[i] + 1
		var x := (pxs[i] + (xs[i] - pxs[i]) * blend) * 40.0 - cam_x
		var y := 300.0 + (pys[i] + (ys[i] - pys[i]) * blend) * 26.0
		var sx := scale if face[i] >= 0 else -scale
		var sy := scale
		var tr := 1.0
		var tg := 0.92
		var tb := 0.78
		var ta := 0.0
		var hop := 0.0
		var row := _idle_row[k]
		var column := 0
		var breathes := 0.0
		var braced := false
		# Attaque : l'élan dure exactement la préparation du coup, l'image d'impact tombe dessus.
		var e := (tick - atk[i] - 1 + blend) * DT
		var w := _wind[k]
		var hf := _atk_hit[k]
		if e < w + (_atk_n[k] - hf) / _atk_fps[k]:
			row = _atk_row[k]
			column = clampi(int(e / w * hf), 0, hf) if e < w else mini(hf + int((e - w) * _atk_fps[k]), _atk_n[k] - 1)
			if ally and phalanx:
				braced = true
		elif wind[i] > 0.0:
			row = _atk_row[k]
			column = maxi(hf - 1, 0)
			x += sin(clock * 60.0) * 2.0
		elif moving[i]:
			row = _walk_row[k]
			column = int(clock * _walk_fps[k] + i * 0.37) % _walk_n[k]
			if air[i] > 0.0:
				column = _walk_n[k] / 2
		elif ally and phalanx and rank[i] < 3:
			# Lances baissées : la pose d'estocade, tenue.
			row = _atk_row[k]
			column = hf
			breathes = 2.0
			braced = true
		else:
			breathes = 2.0
		if air[i] > 0.0:
			var p := clampf(1.0 - (air[i] - (blend - 1.0) * DT) / 0.72, 0.0, 1.0)
			hop = sin(p * PI) * 74.0
			sx *= 1.08
		var since := tick - hit[i]
		if since < 5:
			var q := maxf(1.0 - (since - 1 + blend) / 4.0, 0.0)
			if since < 3:
				ta = _tint_king[hit[i] & 15] if _king_hit[i] == hit[i] else _tint_men[hit[i] & 15]
			sy *= 1.0 - 0.14 * q
			sx *= 1.0 + 0.10 * q
			x -= signf(sx) * 5.0 * q
		if stun[i] > 0.15 and ta == 0.0:
			tr = 0.95
			tg = 0.80
			tb = 0.45
			ta = 0.28
			x += roundf(sin(clock * 13.0 + i)) * 2.0
		if ally:
			if guard[i] > 0.0 and ta == 0.0:
				tr = 1.0
				tg = 0.84
				tb = 0.45
				ta = 0.16
		elif burn[i] > 0.0 and ta == 0.0:
			tr = 1.0
			tg = 0.42
			tb = 0.10
			ta = 0.34
		if _heavy[k]:
			ta *= 0.35 # touchés sans arrêt : pas de voile permanent
			bars.append(Vector4(x, y - atlas.tops[_sheet[k]] * scale - 16.0, s.hp[i] / s.max_hp[i], 120.0 if s.enemy_defs[k - 1].get("ai", "") == "boss" else 56.0))
			if wind[i] > 0.0:
				var p := 1.0 - wind[i] / w
				tr = 1.0
				tg = 0.55
				tb = 0.18
				ta = maxf(ta, 0.06 + 0.16 * p)
		var sheet := _sheet[k]
		var f := atlas.frames[sheet]
		var anchor := atlas.anchors[sheet]
		var o := n * 16
		n += 1
		buf[o] = f.z * sx
		buf[o + 1] = 0.0
		buf[o + 3] = roundf(x - anchor.x * sx)
		buf[o + 4] = 0.0
		buf[o + 5] = f.w * sy
		buf[o + 7] = roundf(y - hop - anchor.y * sy)
		buf[o + 8] = tr
		buf[o + 9] = tg
		buf[o + 10] = tb
		buf[o + 11] = ta
		buf[o + 12] = sheet
		buf[o + 13] = column + _variation[i]
		buf[o + 14] = row + hop / 256.0
		buf[o + 15] = 1.0 + breathes
		if ally:
			# Boucliers de la posture, par-dessus l'homme (sauf si le sien est brisé).
			if s.shield[i] > 0.0 and stun[i] <= 0.0:
				var ready := clampf((since_posture - rank[i] * 0.03 - _variation[i] * 0.12) * 6.0, 0.0, 1.0)
				var ox := 0.0
				var oy := 0.0
				var cell := 0.0
				if tortoise and rank[i] > 0:
					cell = FX_SHIELD_UP
					oy = lerpf(-30.0, -66.0, ready) + sin(clock * 2.2 + i) * 1.2
					ox = 4.0
				elif (phalanx and rank[i] == 0 and braced or tortoise) and ready > 0.0:
					cell = FX_SHIELD_FRONT
					ox = (4.0 + 12.0 * ready) * signf(sx)
					oy = -30.0
				if cell > 0.0:
					o = n * 16
					n += 1
					buf[o] = fx_f.z * scale
					buf[o + 1] = 0.0
					buf[o + 3] = roundf(x + ox - 24.0 * scale)
					buf[o + 4] = 0.0
					buf[o + 5] = fx_f.w * scale
					buf[o + 7] = roundf(y + oy - 24.0 * scale)
					buf[o + 8] = 0.0
					buf[o + 9] = 0.0
					buf[o + 10] = 0.0
					buf[o + 11] = 0.0
					buf[o + 12] = fx_sheet
					buf[o + 13] = cell
					buf[o + 14] = 0.0
					buf[o + 15] = 1.0
			# Insignes : le champion et les proches du roi seulement ; sur toute la troupe, ils feraient un tapis.
			var g := galons[i]
			if (g > 0 or laurels[i] > 0) and (i == champion or absf(xs[i] - near_x) < 4.0 and absf(ys[i] - near_y) < 5.0):
				men.n = n
				var up := y - hop - atlas.tops[sheet] * scale - 2.0
				if laurels[i] > 0:
					var zoom := 1.5 if i == champion else 1.0
					men.put(_laurel, SpriteBatch.OVERLAY, 0.0, 0.0, x, up, zoom, zoom, NONE)
					up -= 18.0 * zoom
				if g > 0:
					men.put(_badge[g - 1], SpriteBatch.OVERLAY, 0.0, 0.0, x, up, 1.0, 1.0, NONE)
				n = men.n
		elif stun[i] > 0.3 and (_heavy[k] or i % 3 == 0) and n < CAPACITY - 4:
			men.n = n
			men.put(atlas.fx, SpriteBatch.OVERLAY, FX_STAR, 0.0, x, y - atlas.tops[sheet] * scale - 4.0, 1.0 if fmod(clock * 3.0 + i * 0.3, 1.0) < 0.5 else -1.0, 1.0, NONE)
			n = men.n
	men.n = n
	men.commit()
	if not alive[king]:
		front.n = 0
	front.commit()
	drawn = n


func _special_keys(s: BattleSim) -> void:
	for i in BodiesView.MAX_FLYING:
		if bodies.fly_t[i] >= 0.0:
			_keys.append((int(bodies.fly_y[i] * 32.0) + 64 << 12) | (FLYING + i))
	for i in mini(s.builds.size(), 90):
		if s.builds[i].kind != "oil":
			_keys.append((int(s.builds[i].y * 32.0) + 64 << 12) | (BUILDS + i))
	for i in mini(s.drops.size(), 90):
		_keys.append((int(s.drops[i].y * 32.0) + 70 << 12) | (DROPS + i))
	for i in mini(rocks.size(), 90):
		_keys.append((int(rocks[i].to.y * 32.0) + 64 << 12) | (ROCKS + i))
	if ghost_kind != "" and ghost_kind != "oil":
		_keys.append((int(ghost_at.y * 32.0) + 64 << 12) | GHOST)
	if s.king_down > 0.0:
		_keys.append((int(s.y[s.king] * 32.0) + 64 << 12) | HELMET)
	if not s.banner.is_empty():
		_keys.append((int(float(s.banner.y) * 32.0) + 63 << 12) | BANNER)
	for i in trail.size():
		_keys.append((int(trail[i].y * 32.0) + 60 << 12) | (TRAIL + i))


func _draw_special(slot: int, s: BattleSim, cam_x: float, clock: float) -> void:
	if slot >= TRAIL:
		var t := trail[slot - TRAIL]
		men.put(_king_sheet, SpriteBatch.OVERLAY, 0.5 + t.column, t.row, t.x * 40.0 - cam_x, 300.0 + t.y * 26.0 - t.hop, t.face, 1.0, Color(1.0, 0.75, 0.35, 0.7), t.a)
	elif slot == BANNER:
		var c := atlas.icon_at("banner", "king")
		men.put(atlas.icons, SpriteBatch.OVERLAY, c.x, c.y, float(s.banner.x) * 40.0 - cam_x, 300.0 + float(s.banner.y) * 26.0 - 62.0 + roundf(sin(clock * 3.0)) * 2.0, 2.0, 2.0, NONE)
	elif slot == HELMET:
		var c := atlas.icon_at("king")
		men.put(atlas.icons, SpriteBatch.OVERLAY, c.x, c.y, s.x[s.king] * 40.0 - cam_x, 300.0 + s.y[s.king] * 26.0 - 40.0 + sin(clock * 6.0) * 5.0, 1.0, 1.0, NONE)
	elif slot == GHOST:
		var tint := Color(0.75, 1.0, 0.65, 0.35) if ghost_ok else Color(1.0, 0.25, 0.15, 0.6)
		men.put(atlas.index[ghost_kind], SpriteBatch.OVERLAY, 0.5, 0.0, ghost_at.x * 40.0 - cam_x, 300.0 + ghost_at.y * 26.0, 1.0, 1.0, tint, 0.75)
	elif slot >= ROCKS:
		var r := rocks[slot - ROCKS]
		var p: Vector2 = (r.from as Vector2).lerp(r.to, r.k)
		var up: float = 170.0 * (1.0 - r.k) + 420.0 * r.k * (1.0 - r.k)
		var sheet: int = atlas.index.rock
		men.put_rotated(sheet, SpriteBatch.OVERLAY, 0.5, 0.0, p.x * 40.0 - cam_x, 300.0 + p.y * 26.0 - up, 1.8, 1.8, clock * 7.0, atlas.anchors[sheet], NONE)
	elif slot >= DROPS:
		var d := s.drops[slot - DROPS]
		var c := atlas.icon_at(d.kind)
		if d.t < 3.0 and fmod(d.t * 4.0, 1.0) < 0.35:
			return # bientôt perdu : il clignote
		men.put(atlas.icons, SpriteBatch.OVERLAY, c.x, c.y, d.x * 40.0 - cam_x, 300.0 + d.y * 26.0 - 38.0 + sin(clock * 3.5 + d.x) * 5.0, 1.0, 1.0, NONE)
	elif slot >= BUILDS:
		var b := s.builds[slot - BUILDS]
		var since: int = s.tick - b.hit
		var jolt := sin(since * 2.4) * maxf(0.0, 5.0 - since * 0.7) if since < 8 else 0.0
		var tint := Color(1.0, 0.85, 0.6, 0.30) if since < 3 else NONE
		var x: float = b.x * 40.0 - cam_x + jolt
		var y: float = 300.0 + b.y * 26.0
		if b.building > 0.0:
			men.put(atlas.index[b.kind], SpriteBatch.SITE, clampf(1.0 - b.building / b.total, 0.0, 0.98), 0.0, x, y, 1.0, 1.0, NONE)
		else:
			men.put(atlas.index[b.kind], SpriteBatch.BUILD, clampf(b.hp / b.max_hp, 0.0, 0.98), 0.0, x, y, 1.0, 1.0, tint)
	else:
		bodies.draw_flying(slot - FLYING, men, cam_x)


## Hauteur du roi pendant un bond, en pixels.
func king_hop(s: BattleSim, blend: float) -> float:
	if s.king_leap <= 0.0:
		return 0.0
	var k := clampf(1.0 - (s.king_leap - (blend - 1.0) * DT) / float(s.data.content.powers.leap.time), 0.0, 1.0)
	return roundf(4.0 * k * (1.0 - k) * LEAP)


## Image courante du roi : {colonne, rangée}.
func king_frame(s: BattleSim, blend: float, clock: float) -> Vector2i:
	var all := atlas.animations[_king_sheet]
	var a: Dictionary = all.attack
	if s.king_leap > 0.0 or s.king_dash > 0.0:
		return Vector2i(a.hit_frame, a.row)
	if s.king_spin > 0.0:
		return Vector2i(a.hit_frame, a.row)
	if s.king_charge > 0.0:
		# Arme armée, tenue jusqu'au relâchement.
		a = all.get("heavy", a)
		return Vector2i(maxi(a.hit_frame - 1, 0), a.row)
	if clock < _gesture_t and all.has(_gesture):
		a = all[_gesture]
		return Vector2i(a.hit_frame, a.row)
	var w := king_wind
	if king_kind == "heavy" and all.has("heavy"):
		a = all.heavy
	var hf: int = a.hit_frame
	var e := (s.tick - s.atk_tick[s.king] - 1 + blend) * DT
	if e < w + minf((a.frames - hf) / a.fps, 0.22 if king_kind != "heavy" else 0.34) and not s.king_block:
		return Vector2i(clampi(int(e / w * hf), 0, hf) if e < w else mini(hf + int((e - w) * a.fps), a.frames - 1), a.row)
	if s.moving[s.king]:
		return Vector2i(int(clock * all.walk.fps) % int(all.walk.frames), all.walk.row)
	return Vector2i(0, all.idle.row)


func _draw_king(s: BattleSim, cam_x: float, blend: float, clock: float) -> void:
	var i := s.king
	var x := lerpf(s.px[i], s.x[i], blend) * 40.0 - cam_x
	var y := 300.0 + lerpf(s.py[i], s.y[i], blend) * 26.0
	var dir := 1.0 if s.face[i] >= 0 else -1.0
	if s.king_spin > 0.0:
		dir = 1.0 if fmod(clock * 7.0, 1.0) < 0.5 else -1.0
	if s.king_charge >= float(s.bal.king.charge_time) - 0.001:
		x += roundf(sin(clock * 50.0)) * 2.0
	var hop := king_hop(s, blend)
	var f := king_frame(s, blend, clock)
	var since := s.tick - s.hit_tick[i]
	var tint := Color(1.0, 0.45, 0.35, 0.55) if since < 4 else NONE
	if s.king_grace > 0.0:
		tint = Color(1.0, 0.9, 0.6, 0.25 + 0.2 * sin(clock * 9.0))
	front.n = 0
	for batch: SpriteBatch in [men, front]:
		batch.put(_king_sheet, SpriteBatch.KING, f.x + 0.5, f.y + hop / 256.0, x, y - hop, dir, 1.0, tint, 1.0)
	if s.king_block:
		var fresh := clampf(1.0 - s.king_block_time / float(s.bal.king.parry_window), 0.0, 1.0)
		front.put(atlas.fx, SpriteBatch.OVERLAY, FX_SHIELD_FRONT, 0.0, x + (22.0 + 8.0 * fresh) * dir, y - 38.0, dir * 1.5, 1.5, Color(1.0, 0.96, 0.8, 0.65 * fresh))
	# Repère au-dessus du cimier.
	front.put(atlas.fx, SpriteBatch.OVERLAY, FX_CHEVRON, 0.0, x, y - hop - atlas.tops[_king_sheet] * atlas.scale - 14.0 + roundf(sin(clock * 4.0) * 1.5) * 2.0, 1.5, 1.5, NONE)
	bars.append(Vector4(x, y + 12.0, s.hp[i] / s.max_hp[i], -64.0))
