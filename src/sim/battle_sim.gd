## Simulation de la bataille, sans rendu : pas fixe de 30 Hz, à graine.
## Indices 0..299 : les 300 (l'indice est l'identité de l'homme). Indices ≥ FOE : ennemis (cases réutilisées).
## Le rendu lit les tableaux et `events` (vidé au début de chaque pas) et ne modifie jamais rien.
class_name BattleSim
extends RefCounted

const DT := 1.0 / 30.0
const FOE := 300
const CAP := 900
const CELL := 1.5
const ALLY_GAP := 1.1              ## écart voulu entre deux hommes en assaut
const MAX_SHOTS := 700

## Événements : [Ev, ...arguments]
enum Ev {
	HIT,          ## i, dégâts, source (indice ou -1), coup du roi (bool)
	BLOCK,        ## i
	DEATH,        ## i, type (-1 allié), x, y, direction x du coup, était le roi (bool)
	SHIELD_BREAK, ## i
	SWING,        ## i (le roi seulement), arme, visée Vector2, genre ("hit1", "hit2", "finish", "riposte", "heavy"), force 0..1
	DASH,         ## i
	PARRY,        ## i du roi, source
	NEW_KING,     ## i
	POSTURE,      ## nom
	LINE,         ## x
	JAVELINS,     ## nombre lancé
	WARCRY,       ## x, y, rayon
	DENIED,       ## action refusée : "javelins", "wall", "warcry", "king" (roi à terre), "power1", "power2"
	SHOT_LAND,    ## x, y, genre, équipe
	BLAST,        ## x, y, rayon, genre ("fire", "slam", "zeus", "lightning", "javelin")
	SPAWN_BOSS,   ## i, type
	BOSS_CHARGE,  ## i
	WALL_START,   ## x, y
	BUILT,        ## indice de construction
	BUILD_LOST,   ## x, y, genre
	OIL,          ## x, y
	DROP,         ## x, y, genre
	PICKUP,       ## x, y, genre
	LEAP,         ## i
	CHAIN,        ## PackedVector2Array des points du ricochet
	SHOOT,        ## genre, équipe, x, y du tireur
	POWER,        ## pouvoir, x, y, visée Vector2, rayon ou portée
	RANK_UP,      ## i, nouveau galon (1..3)
	IGNITE,       ## i
}

enum { SHOT_ARROW, SHOT_JAVELIN, SHOT_POT }

var data: GameData
var bal: Dictionary
var rng := RandomNumberGenerator.new()
var events: Array = []
var tick := 0
var time := 0.0

# --- Combattants ---
var alive := PackedByteArray()
var type := PackedInt32Array()     ## -1 allié, sinon indice dans enemy_ids
var x := PackedFloat32Array()
var y := PackedFloat32Array()
var px := PackedFloat32Array()     ## position au pas précédent
var py := PackedFloat32Array()
var hp := PackedFloat32Array()
var max_hp := PackedFloat32Array()
var shield := PackedFloat32Array() ## alliés : 0..shield_max
var cool := PackedFloat32Array()
var wind := PackedFloat32Array()   ## > 0 : coup en préparation
var stun := PackedFloat32Array()
var target := PackedInt32Array()
var face := PackedInt32Array()     ## 1 droite, -1 gauche
var moving := PackedByteArray()
var hit_tick := PackedInt32Array()
var atk_tick := PackedInt32Array() ## pas du dernier coup porté
var air := PackedFloat32Array()    ## > 0 : saut en cours (secondes restantes)
var kills := PackedInt32Array()
var _vx := PackedFloat32Array()    ## recul restant
var _vy := PackedFloat32Array()
var _uid := PackedInt32Array()
var _goal_y := PackedFloat32Array()
var _leapt := PackedByteArray()
var ammo := PackedInt32Array()     ## tireurs : traits restants ; à 0, ils vont au contact

var foes_hi := FOE                 ## borne haute des indices ennemis utilisés
var foes := 0
var allies := 0

# --- Types ennemis, mis à plat ---
var enemy_ids: Array[String] = []
var enemy_defs: Array[Dictionary] = []
var _e_reach := PackedFloat32Array()
var _e_speed := PackedFloat32Array()
var _e_radius := PackedFloat32Array()
var _e_damage := PackedFloat32Array()
var _e_cool := PackedFloat32Array()
var _e_wind := PackedFloat32Array()
var _e_mass := PackedFloat32Array()
var _e_ai: Array[String] = []

# --- Le roi ---
var king := 0
var king_down := 0.0               ## > 0 : succession en cours
var weapon := "spear"
var king_block := false
var king_block_time := 0.0
var king_aim := Vector2.RIGHT
var king_cool := 0.0
var king_wind := 0.0
var king_dash := 0.0
var king_dash_dir := Vector2.RIGHT
var king_dash_cool := 0.0
var king_grace := 0.0
var king_combo := 0                ## prochain coup de l'enchaînement : 0, 1, 2 (coup de grâce)
var king_combo_time := 0.0         ## temps restant pour continuer l'enchaînement
var king_charge := 0.0             ## > 0 : frappe chargée en préparation (secondes)
var king_riposte := 0.0            ## > 0 : la prochaine frappe est une riposte
var king_spin := 0.0               ## > 0 : tourbillon en cours
var king_leap := 0.0               ## > 0 : bond en cours
## Pouvoirs du roi, deux au plus : {id, level, cool, total}
var powers: Array[Dictionary] = []
## Étendard planté : {} ou {x, y, r, t}
var banner := {}
var _strike := ""                  ## genre du coup en préparation
var _strike_force := 0.0
var _leap_level := 1
var _spin_level := 1
var throne := {} # tous ceux qui ont porté le casque : jamais au podium
var _dash_speed := 0.0
var _dash_hit := {}
var _dash_buffer := 0.0

# --- La troupe ---
var posture := "phalanx"
var line_x := 26.0
var rows: Array[PackedInt32Array] = []
var rank := PackedInt32Array()
var row_of := PackedInt32Array()
var fury := 0.0
var warcry_time := 0.0
var rage_time := 0.0
var aegis_time := 0.0
var volleys := 2
var javelin_cool := 0.0
var corpses := 0.0
var fallen: Array[Dictionary] = [] ## {id, wave, king}
var galons := PackedByteArray()    ## 0..3 par homme, selon ses tués
var laurels := PackedByteArray()   ## couronnes de champion de vague ; chacune vaut un galon
var guard := PackedFloat32Array()  ## > 0 : sous Garde royale (secondes restantes)
var burn := PackedFloat32Array()   ## > 0 : en flammes (secondes restantes), ennemis seulement
var _kills_before := PackedInt32Array()
var _volley_clock := 0.0

# --- Projectiles ---
var shot_n := 0
var shot_x0 := PackedFloat32Array()
var shot_y0 := PackedFloat32Array()
var shot_x1 := PackedFloat32Array()
var shot_y1 := PackedFloat32Array()
var shot_t := PackedFloat32Array()
var shot_dur := PackedFloat32Array()
var shot_dmg := PackedFloat32Array()
var shot_kind := PackedInt32Array()
var shot_team := PackedInt32Array() ## 0 allié, 1 ennemi

# --- Zones annoncées, constructions, bonus, boss ---
## {shape: "circle"|"lane", x, y, r, x1 (lane), t, total, kind, src, uid, damage, push}
var telegraphs: Array[Dictionary] = []
## {kind, x, y, w, h, hp, max_hp, building (s restantes), total, burning}
var builds: Array[Dictionary] = []
## {kind, x, y, t}
var drops: Array[Dictionary] = []
## Charges en cours : {i, uid, dir, left, hit}
var charges: Array[Dictionary] = []
var bosses: Array[int] = []

# --- Vague ---
var wave := 0
var active := false
var spawn_queue: Array = []        ## [temps, type, y]
var wave_time := 0.0
var wave_total := 0
var wave_losses := 0
var _end_timer := 0.0
var _hp_mul := 1.0
var _dmg_mul := 1.0

## Modificateurs cumulés (faveurs et améliorations), par clé.
var mods := {}
## Compteurs de la partie, lus par les exploits et le récapitulatif.
var stats := {}

var _gw := 0
var _gh := 0
var _head := PackedInt32Array()
var _jam := PackedFloat32Array()   ## gêne devant chaque hoplite en assaut
var _next := PackedInt32Array()
var _len := 72.0
var _depth := 24.0
var _ally_radius := 0.42
var _next_uid := 1
var _wall_hi := false


func _init(data_: GameData, seed_: int) -> void:
	data = data_
	bal = data.bal
	rng.seed = seed_
	_len = bal.field.length
	_depth = bal.field.depth
	_ally_radius = bal.ally.radius
	line_x = bal.field.start_line
	for id: String in bal.enemies:
		var d: Dictionary = bal.enemies[id]
		enemy_ids.append(id)
		enemy_defs.append(d)
		_e_reach.append(d.reach)
		_e_speed.append(d.speed)
		_e_radius.append(d.radius)
		_e_damage.append(d.damage)
		_e_cool.append(d.cooldown)
		_e_wind.append(d.windup)
		_e_mass.append(d.mass)
		_e_ai.append(d.get("ai", "melee"))
	for a: PackedFloat32Array in [x, y, px, py, hp, max_hp, shield, cool, wind, stun, air, _vx, _vy, _goal_y, burn]:
		a.resize(CAP)
	for a: PackedInt32Array in [type, target, face, hit_tick, atk_tick, kills, _uid, _next, rank, row_of, ammo]:
		a.resize(CAP)
	for a: PackedByteArray in [alive, moving, _leapt]:
		a.resize(CAP)
	for a: PackedFloat32Array in [shot_x0, shot_y0, shot_x1, shot_y1, shot_t, shot_dur, shot_dmg]:
		a.resize(MAX_SHOTS)
	shot_kind.resize(MAX_SHOTS)
	shot_team.resize(MAX_SHOTS)
	hit_tick.fill(-1000)
	atk_tick.fill(-1000)
	_gw = int(ceil(_len / CELL)) + 2
	_gh = int(ceil(_depth / CELL)) + 1
	_head.resize(_gw * _gh)
	_jam.resize(FOE)
	guard.resize(FOE)
	galons.resize(FOE)
	laurels.resize(FOE)
	_kills_before.resize(FOE)
	_head.fill(-1)
	_muster()


func mod(key: String) -> float:
	return mods.get(key, 0.0)


## Effets à rendement décroissant : plein effet jusqu'à `[0]`, puis tend vers `[0] + [1]` sans jamais s'arrêter.
const CURVES := {"ally_block": [0.15, 0.2], "crit": [0.4, 0.4], "speed": [0.4, 0.4], "javelin_blast": [3.0, 2.0], "free_heal": [0.45, 0.22], "carapace": [4.0, 4.0]}


## Ce que vaut vraiment une somme de faveurs.
static func curved(key: String, v: float) -> float:
	if not CURVES.has(key) or v <= CURVES[key][0]:
		return v
	var knee: float = CURVES[key][0]
	var room: float = CURVES[key][1]
	return knee + room * (1.0 - exp(-(v - knee) / room))


func soft(key: String) -> float:
	return curved(key, mod(key))


func block_bonus() -> float:
	return soft("ally_block") + mod("ally_block_upgrade")


## Galons d'un homme, couronnes comprises.
func veteran(i: int) -> int:
	return galons[i] + laurels[i]


func ally_max_hp(i: int) -> float:
	return bal.ally.hp * (1.0 + mod("ally_hp")) * (1.0 + mod("ally_hp_upgrade")) * (1.0 + float(bal.veterans.bonus) * veteran(i))


## Ennemis tués par un homme depuis le début de la vague.
func wave_kills(i: int) -> int:
	return kills[i] - _kills_before[i]


## Meilleurs tueurs de la vague, rois exclus, morts compris.
func podium(n := 3) -> PackedInt32Array:
	var out: PackedInt32Array = []
	for i in FOE:
		if throne.has(i) or wave_kills(i) <= 0:
			continue
		var at := out.size()
		while at > 0 and wave_kills(out[at - 1]) < wave_kills(i):
			at -= 1
		if at < n:
			out.insert(at, i)
			if out.size() > n:
				out.resize(n)
	return out


func crown_champion(i: int) -> void:
	laurels[i] += 1
	_promote_hp(i)


func _promote_hp(i: int) -> void:
	var top := ally_max_hp(i)
	hp[i] += maxf(top - max_hp[i], 0.0)
	max_hp[i] = top


func add_stat(key: String, n := 1.0) -> void:
	stats[key] = stats.get(key, 0.0) + n


func radius_of(i: int) -> float:
	return _ally_radius if i < FOE else _e_radius[type[i]]


func shield_max() -> float:
	return bal.ally.shield * (1.0 + mod("shield_hp") + 3.0 * mod("ally_block_upgrade"))


func front_x() -> float:
	return line_x


# ------------------------------------------------------------------ Mise en place

func _muster() -> void:
	var n: int = bal.ally.count
	var nrows: int = bal.field.rows
	for r in nrows:
		rows.append(PackedInt32Array())
	for i in n:
		alive[i] = 1
		type[i] = -1
		face[i] = 1
		target[i] = -1
		max_hp[i] = bal.ally.hp
		hp[i] = max_hp[i]
		shield[i] = shield_max()
		cool[i] = rng.randf()
		_uid[i] = _next_uid
		_next_uid += 1
	allies = n
	king = 0
	throne = {0: true}
	max_hp[0] = bal.king.hp
	hp[0] = max_hp[0]
	for i in range(1, n):
		rows[(i - 1) % nrows].append(i)
	_reindex()
	for i in range(1, n):
		var s := slot(i)
		_place(i, s.x, s.y)
	_place(0, line_x + 2.0, _depth * 0.5)


func _place(i: int, ax: float, ay: float) -> void:
	x[i] = ax
	y[i] = ay
	px[i] = ax
	py[i] = ay


## Place de l'homme i dans la formation.
func slot(i: int) -> Vector2:
	var r := row_of[i]
	var gap: float = bal.field.row_gap
	return Vector2(line_x - rank[i] * float(bal.field.rank_gap) + 0.12 * sin(i * 2.4),
			_depth * 0.5 + (r - (rows.size() - 1) * 0.5) * gap)


func _reindex() -> void:
	for r in rows.size():
		var file := rows[r]
		for k in file.size():
			rank[file[k]] = k
			row_of[file[k]] = r


func _balance_rows() -> void:
	var n := allies - (1 if king >= 0 and alive[king] else 0)
	if n <= 0:
		return
	var total := rows.size()
	var used := clampi(ceili(n / 2.0), mini(4, n), total)
	var lo := (total - used) / 2
	var hi := lo + used
	for _pass in 12:
		var longest := -1
		var shortest := -1
		for r in total:
			var size := rows[r].size()
			var out := r < lo or r >= hi
			if out:
				if size > 0:
					longest = r
					shortest = -1
					for q in range(lo, hi):
						if shortest < 0 or rows[q].size() < rows[shortest].size():
							shortest = q
					break
				continue
			if longest < 0 or size > rows[longest].size():
				longest = r
			if shortest < 0 or size < rows[shortest].size():
				shortest = r
		if longest < 0 or shortest < 0:
			break
		var outside := longest < lo or longest >= hi
		if not outside and rows[longest].size() - rows[shortest].size() < 2:
			break
		var moved := rows[longest][-1]
		rows[longest].remove_at(rows[longest].size() - 1)
		rows[shortest].append(moved)
	_reindex()


func _relief() -> void:
	for r in rows.size():
		var file := rows[r]
		if file.size() < 2:
			continue
		for k in range(1, file.size()):
			var w := file[k]
			hp[w] = minf(hp[w] + mod("relief") * 0.5, max_hp[w])
		var a := file[0]
		var b := file[1]
		if hp[a] < max_hp[a] * 0.45 and hp[b] > hp[a] * 1.5:
			file[0] = b
			file.remove_at(1)
			file.append(a)
			rows[r] = file
	_reindex()


# ------------------------------------------------------------------ Vagues

func is_boss_wave(n: int) -> bool:
	return n % int(bal.waves.boss_every) == 0


func boss_of(n: int) -> String:
	return bal.bosses[(n / int(bal.waves.boss_every) - 1) % bal.bosses.size()]


func wave_budget(n: int) -> float:
	var w: Dictionary = bal.waves
	var late := maxi(n - int(w.late_from), 0)
	return w.budget * pow(w.growth, n - 1 - late) * pow(w.growth_late, late)


## Composition de la vague n : {type: nombre}. Toujours la même pour une graine donnée.
func compose(n: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash([rng.seed, n])
	var w: Dictionary = bal.waves
	var budget := wave_budget(n)
	var out := {}
	if is_boss_wave(n):
		out[boss_of(n)] = 1
		budget *= w.boss_budget
	var pool: Array[String] = []
	var weights := PackedFloat32Array()
	for id in enemy_ids:
		var d: Dictionary = bal.enemies[id]
		if d.weight > 0 and n >= int(d.from):
			pool.append(id)
			# La nouveauté d'une vague y est plus présente ; la piétaille s'efface peu à peu.
			var k: float = d.weight
			if id == "levy":
				k = maxf(k - 0.45 * (n - 1), 3.0)
			elif n == int(d.from):
				k *= 1.6
			weights.append(k * r.randf_range(0.6, 1.4))
	# Les poids répartissent le budget (et non le nombre de têtes).
	var sum := 0.0
	for k in weights:
		sum += k
	for i in pool.size():
		var c := int(round(budget * weights[i] / sum / bal.enemies[pool[i]].cost))
		if n == int(bal.enemies[pool[i]].from):
			c = maxi(c, 1)
		if c > 0:
			out[pool[i]] = c
	return out


func start_wave(n: int) -> void:
	wave = n
	active = true
	wave_time = 0.0
	wave_losses = 0
	_end_timer = 0.0
	volleys = int(bal.javelins.volleys) + int(mod("volleys"))
	_kills_before = kills.slice(0, FOE)
	_volley_clock = 0.0
	for p in powers:
		p.cool = 0.0
	javelin_cool = 0.0
	var w: Dictionary = bal.waves
	var over := maxi(n - 15, 0)
	_hp_mul = (1.0 + w.hp_growth * (n - 1)) * pow(w.late_hp, over)
	_dmg_mul = (1.0 + w.damage_growth * (n - 1)) * pow(w.late_damage, over)
	spawn_queue.clear()
	wave_total = 0
	var troops: Array[String] = []
	var comp := compose(n)
	for id: String in comp:
		if bal.enemies[id].get("ai", "") == "boss":
			spawn_queue.append([8.0, enemy_ids.find(id), _depth * 0.5])
			wave_total += 1
			continue
		for _k in int(comp[id]):
			troops.append(id)
	for i in range(troops.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := troops[i]
		troops[i] = troops[j]
		troops[j] = tmp
	# Des escouades serrées, avec des temps morts, plutôt qu'un filet continu.
	var squad: int = int(w.squad) + n * 2
	var groups := maxi(ceili(float(troops.size()) / squad), 1)
	for i in troops.size():
		var g := i / squad
		var t: float = w.duration * g / groups + rng.randf() * 2.0
		spawn_queue.append([t, enemy_ids.find(troops[i]), rng.randf_range(1.0, _depth - 1.0)])
	wave_total += troops.size()
	spawn_queue.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])


func enemies_left() -> int:
	return foes + spawn_queue.size()


func _spawn_due() -> void:
	while not spawn_queue.is_empty() and spawn_queue[-1][0] <= wave_time and foes < int(bal.waves.max_alive):
		var s: Array = spawn_queue.pop_back()
		spawn(s[1], float(bal.field.spawn_x) + rng.randf_range(-1.0, 1.0), s[2])
	# Personne sur le terrain : on n'attend pas la prochaine escouade.
	if foes == 0 and not spawn_queue.is_empty() and spawn_queue[-1][0] > wave_time + 1.5:
		var skip: float = spawn_queue[-1][0] - wave_time - 1.0
		for s: Array in spawn_queue:
			s[0] -= skip


func spawn(t: int, ax: float, ay: float) -> int:
	var i := FOE
	while i < CAP and alive[i]:
		i += 1
	if i >= CAP:
		return -1
	foes_hi = maxi(foes_hi, i + 1)
	foes += 1
	alive[i] = 1
	type[i] = t
	_place(i, ax, clampf(ay, 0.5, _depth - 0.5))
	var d := enemy_defs[t]
	var mul := _hp_mul
	if _e_ai[t] == "boss":
		mul = pow(bal.waves.boss_cycle_hp, (wave - int(d.from)) / (int(bal.waves.boss_every) * bal.bosses.size()))
		bosses.append(i)
		events.append([Ev.SPAWN_BOSS, i, t])
	max_hp[i] = d.hp * mul
	hp[i] = max_hp[i]
	shield[i] = 0.0
	cool[i] = rng.randf() * 0.6
	wind[i] = 0.0
	stun[i] = 0.0
	air[i] = 0.0
	burn[i] = 0.0
	target[i] = -1
	face[i] = -1
	hit_tick[i] = -1000
	atk_tick[i] = -1000
	_vx[i] = 0.0
	_vy[i] = 0.0
	_leapt[i] = 0
	ammo[i] = int(d.get("ammo", 0))
	_goal_y[i] = y[i]
	_uid[i] = _next_uid
	_next_uid += 1
	return i


# ------------------------------------------------------------------ Pas de simulation

func step(input: BattleInput) -> void:
	events.clear()
	tick += 1
	time += DT
	for i in FOE:
		px[i] = x[i]
		py[i] = y[i]
	for i in range(FOE, foes_hi):
		px[i] = x[i]
		py[i] = y[i]
	if active:
		wave_time += DT
		_spawn_due()
	warcry_time = maxf(warcry_time - DT, 0.0)
	rage_time = maxf(rage_time - DT, 0.0)
	aegis_time = maxf(aegis_time - DT, 0.0)
	javelin_cool = maxf(javelin_cool - DT, 0.0)
	_build_grid()
	_orders(input)
	_step_king(input)
	if tick % 15 == 0:
		_balance_rows()
		if mod("relief") > 0.0 and posture == "phalanx":
			_relief()
	_step_allies()
	_step_effects()
	_step_foes()
	_step_charges()
	_step_shots()
	_step_telegraphs()
	_step_builds()
	_step_drops()
	while foes_hi > FOE and not alive[foes_hi - 1]:
		foes_hi -= 1
	if active and foes == 0 and spawn_queue.is_empty():
		_end_timer += DT


## Vrai quand la vague est nettoyée (après un court délai pour ramasser les bonus).
func wave_cleared() -> bool:
	return active and allies > 0 and _end_timer >= float(bal.waves.end_delay)


func end_wave() -> void:
	active = false
	telegraphs.clear()
	charges.clear()
	drops.clear()
	shot_n = 0
	king_wind = 0.0
	king_charge = 0.0
	king_spin = 0.0
	banner = {}
	guard.fill(0.0)
	posture = "phalanx"


func _build_grid() -> void:
	_head.fill(-1)
	for i in FOE:
		if alive[i]:
			_link(i)
	for i in range(FOE, foes_hi):
		if alive[i]:
			_link(i)


func _link(i: int) -> void:
	var c := clampi(int(y[i] / CELL), 0, _gh - 1) * _gw + clampi(int(x[i] / CELL), 0, _gw - 1)
	_next[i] = _head[c]
	_head[c] = i


## Plus proche adversaire vivant dans un carré de recherche. foe = vrai : on cherche un ennemi.
func nearest(ax: float, ay: float, reach: float, foe: bool, front_only := false) -> int:
	var best := -1
	var bd := (reach + 2.0) * (reach + 2.0)
	var cx0 := clampi(int((ax - reach - 1.0) / CELL), 0, _gw - 1)
	var cx1 := clampi(int((ax + reach + 1.0) / CELL), 0, _gw - 1)
	var cy0 := clampi(int((ay - reach - 1.0) / CELL), 0, _gh - 1)
	var cy1 := clampi(int((ay + reach + 1.0) / CELL), 0, _gh - 1)
	for cy in range(cy0, cy1 + 1):
		var base := cy * _gw
		for cx in range(cx0, cx1 + 1):
			var j := _head[base + cx]
			while j >= 0:
				if (j >= FOE) == foe and alive[j]:
					var dx := x[j] - ax
					var dy := y[j] - ay
					if not front_only or dx > -0.6:
						var d := dx * dx + dy * dy
						if foe:
							var rr := _e_radius[type[j]] - 0.42
							d -= rr * (2.0 * sqrt(d) - rr)
						if d < bd:
							bd = d
							best = j
				j = _next[j]
	if best >= 0 and sqrt(maxf(bd, 0.0)) > reach + 0.42:
		return -1
	return best


# ------------------------------------------------------------------ Ordres

func _orders(input: BattleInput) -> void:
	if input.posture != "" and input.posture != posture and bal.postures.has(input.posture):
		if posture == "assault" and king_down <= 0.0:
			line_x = _line_at(x[king] + 1.0)
		posture = input.posture
		events.append([Ev.POSTURE, posture])
		add_stat("orders")
	if king_down > 0.0:
		if input.line_here or input.javelins or input.warcry or input.wall or input.power1 or input.power2:
			events.append([Ev.DENIED, "king"])
		return
	if input.line_here:
		line_x = _line_at(x[king] - 0.8)
		if posture == "assault":
			posture = "phalanx"
			events.append([Ev.POSTURE, posture])
		events.append([Ev.LINE, line_x])
		add_stat("orders")
	if input.javelins:
		_throw_javelins()
	if input.warcry:
		if fury >= float(bal.warcry.fury_max):
			_warcry()
		else:
			events.append([Ev.DENIED, "warcry"])
	if input.power1:
		_use_power(0)
	if input.power2:
		_use_power(1)
	if input.wall:
		if can_build("wall", 0, 0) and active and not _building():
			var at := Vector2(minf(x[king] + 2.6, _len - 6.0), y[king])
			add_build("wall", at.x, at.y, bal.builds.wall.time)
			add_stat("walls_battle")
		else:
			events.append([Ev.DENIED, "wall"])


## Place de la ligne : jamais si près du bord que les derniers rangs sortent du défilé.
func _line_at(at: float) -> float:
	var deepest := 0
	for r in rows:
		deepest = maxi(deepest, r.size())
	return clampf(at, maxf(4.0, deepest * float(bal.field.rank_gap)), _len - 8.0)


## Un pouvoir part-il ? Le roi doit être libre de ses gestes.
func _use_power(slot_: int) -> void:
	var name := "power%d" % (slot_ + 1)
	if slot_ >= powers.size() or powers[slot_].cool > 0.0 or stun[king] > 0.0 or king_leap > 0.0:
		events.append([Ev.DENIED, name])
		return
	var p := powers[slot_]
	var d: Dictionary = data.content.powers[p.id]
	var force: float = king_damage() * (1.0 + float(bal.king.power_level) * (p.level - 1))
	var reach: float = d.get("reach", d.get("radius", 0.0))
	king_wind = 0.0
	king_charge = 0.0
	p.total = float(d.cooldown) / (1.0 + mod("power_haste"))
	p.cool = 0.0 if rng.randf() < mod("double_power") else p.total
	add_stat("powers_used")
	events.append([Ev.POWER, p.id, x[king], y[king], king_aim, reach])
	match p.id:
		"shield_bash", "spear_throw":
			var shape := {"shape": "arc" if p.id == "shield_bash" else "line", "reach": d.reach, "angle": d.get("angle", 0), "width": d.get("width", 0), "push": d.push, "stun": d.get("stun", 0.0)}
			_hit_shape(shape, force * d.damage)
		"leap":
			king_leap = d.time
			_leap_level = p.level
			air[king] = d.time
			king_dash = d.time
			king_dash_dir = king_aim
			_dash_speed = float(d.range) / float(d.time)
		"royal_guard":
			for i in FOE:
				if alive[i] and i != king and _dist(i, x[king], y[king]) < float(d.radius) + 0.5 * (p.level - 1):
					guard[i] = float(d.time) + p.level - 1
					hp[i] = minf(hp[i] + max_hp[i] * float(d.heal), max_hp[i])
		"whirlwind":
			king_spin = float(d.time) + 0.4 * (p.level - 1)
			_spin_level = p.level
		"banner":
			banner = {"x": x[king], "y": y[king], "r": float(d.radius) + 0.5 * (p.level - 1), "t": float(d.time) + 1.5 * (p.level - 1)}


func _land_leap() -> void:
	var d: Dictionary = data.content.powers.leap
	var ring := {"shape": "arc", "reach": d.radius, "angle": 360, "push": d.push, "stun": d.stun}
	events.append([Ev.BLAST, x[king], y[king], d.radius, "leap"])
	_hit_shape(ring, king_damage() * float(d.damage) * (1.0 + float(bal.king.power_level) * (_leap_level - 1)))


## Brûlures, étendard, soins lents, volées qui reviennent.
func _step_effects() -> void:
	for p in powers:
		p.cool = maxf(p.cool - DT, 0.0)
	if not banner.is_empty():
		banner.t -= DT
		if banner.t <= 0.0:
			banner = {}
	for i in FOE:
		if guard[i] > 0.0:
			guard[i] -= DT
	if active and mod("javelin_regen") > 0.0:
		_volley_clock += DT
		if _volley_clock >= 20.0 / mod("javelin_regen"):
			_volley_clock = 0.0
			volleys += 1
	if tick % 15 == 0:
		var mend := mod("shield_regen") * 0.5
		var rest := float(data.content.powers.banner.heal) * 0.5
		var top := shield_max()
		for i in FOE:
			if not alive[i]:
				continue
			if active and mend > 0.0 and i != king:
				shield[i] = minf(shield[i] + mend, maxf(top, shield[i]))
			if not banner.is_empty() and _dist(i, banner.x, banner.y) < float(banner.r):
				hp[i] = minf(hp[i] + rest, max_hp[i])
	if tick % 10 == 0:
		_step_burns()
		var bite := mod("wall_dps")
		if bite > 0.0 and active:
			_kill_credit = "wall"
			for b in builds:
				if b.kind != "wall" or b.building > 0.0:
					continue
				for e in range(FOE, foes_hi):
					if alive[e] and absf(x[e] - b.x) < b.w * 0.5 + _e_radius[type[e]] + 1.0 and absf(y[e] - b.y) < b.h * 0.5 + 0.5:
						hurt(e, bite / 3.0, b.x, y[e], -1)
			_kill_credit = ""


func _step_burns() -> void:
	var dps: float = bal.burn.dps * (1.0 + 2.0 * mod("ignite")) * (1.0 + 0.05 * wave)
	_kill_credit = "fire"
	for e in range(FOE, foes_hi):
		if burn[e] > 0.0 and alive[e]:
			burn[e] -= 10.0 * DT
			hurt(e, dps / 3.0, x[e] - 1.0, y[e], -1, "burn")
	_kill_credit = ""


func _ignite(e: int) -> void:
	if burn[e] <= 0.0:
		events.append([Ev.IGNITE, e])
	burn[e] = bal.burn.time


func _throw_javelins() -> void:
	if volleys <= 0 or javelin_cool > 0.0 or foes == 0:
		events.append([Ev.DENIED, "javelins"])
		return
	var j: Dictionary = bal.javelins
	var pool: PackedInt32Array = []
	for i in range(FOE, foes_hi):
		if alive[i]:
			pool.append(i)
	var thrown := 0
	var dmg: float = j.damage * (1.0 + mod("javelin_damage"))
	for i in FOE:
		if not alive[i] or i == king or rng.randf() > float(j.share):
			continue
		for _try in 6:
			var t := pool[rng.randi_range(0, pool.size() - 1)]
			var d := absf(x[t] - x[i])
			if d >= float(j.min_range) and d <= float(j.max_range):
				var dur := 0.45 + d * 0.035
				var lead := -_e_speed[type[t]] * dur * (0.0 if stun[t] > 0.0 or not moving[t] else 0.85)
				_shoot(SHOT_JAVELIN, 0, x[i], y[i], x[t] + lead + rng.randf_range(-0.3, 0.3), y[t] + rng.randf_range(-0.3, 0.3), dur + rng.randf() * 0.35, dmg)
				atk_tick[i] = tick
				thrown += 1
				break
	if thrown == 0:
		events.append([Ev.DENIED, "javelins"])
		return
	volleys -= 1
	javelin_cool = j.cooldown
	events.append([Ev.JAVELINS, thrown])


func _warcry() -> void:
	var w: Dictionary = bal.warcry
	fury = 0.0
	warcry_time = w.duration + mod("warcry_time")
	var r: float = w.radius * (1.0 + mod("warcry_radius"))
	for i in range(FOE, foes_hi):
		if alive[i] and _dist(i, x[king], y[king]) < r:
			stun[i] = maxf(stun[i], w.stun * (0.4 if _e_ai[type[i]] == "boss" else 1.0))
			_cancel(i)
	add_stat("warcries")
	events.append([Ev.WARCRY, x[king], y[king], r])


func _dist(i: int, ax: float, ay: float) -> float:
	return Vector2(x[i] - ax, y[i] - ay).length()


func _gain_fury(n: float) -> void:
	fury = minf(fury + n * (1.0 + mod("fury")), bal.warcry.fury_max)


# ------------------------------------------------------------------ Le roi

func _king_max_hp() -> float:
	return bal.king.hp * (1.0 + 0.5 * mod("king_damage_upgrade")) * (1.0 + 0.5 * mod("ally_hp"))


func _step_king(input: BattleInput) -> void:
	if allies <= 0:
		return
	if king_down > 0.0:
		king_down -= DT
		if king_down <= 0.0:
			_crown()
		return
	var k: Dictionary = bal.king
	var i := king
	king_cool = maxf(king_cool - DT, 0.0)
	king_dash_cool = maxf(king_dash_cool - DT, 0.0)
	king_grace = maxf(king_grace - DT, 0.0)
	king_riposte = maxf(king_riposte - DT, 0.0)
	if king_wind <= 0.0:
		king_combo_time = maxf(king_combo_time - DT, 0.0)
		if king_combo_time <= 0.0:
			king_combo = 0
	_dash_buffer = 0.2 if input.dash else maxf(_dash_buffer - DT, 0.0)
	stun[i] = maxf(stun[i] - DT, 0.0)
	hp[i] = minf(hp[i] + k.regen * DT, max_hp[i])
	if input.aim.length_squared() > 0.001:
		king_aim = input.aim.normalized()
	face[i] = 1 if king_aim.x >= 0.0 else -1
	var free := stun[i] <= 0.0
	if input.block and free and king_wind <= 0.0 and king_spin <= 0.0:
		king_block_time = king_block_time + DT if king_block else 0.0
		king_block = true
	else:
		king_block = false
	var spd: float = k.speed * (1.0 + soft("speed"))
	if king_dash > 0.0:
		king_dash -= DT
		if king_dash < 0.001: # l'arrondi ajoutait un pas à la percée
			king_dash = 0.0
		var v: float = _dash_speed if king_leap > 0.0 else float(k.dash_distance) / float(k.dash_time)
		x[i] += king_dash_dir.x * v * DT
		y[i] += king_dash_dir.y * v * DT
		for e in _foes_in(x[i], y[i], 1.4) if king_leap <= 0.0 else PackedInt32Array():
			if not _dash_hit.has(e):
				_dash_hit[e] = true
				_push(e, king_dash_dir * float(k.dash_push))
				hurt(e, king_damage() / k.damage * k.dash_damage, x[i], y[i], i)
	elif free:
		if _dash_buffer > 0.0 and king_dash_cool <= 0.0:
			_dash_buffer = 0.0
			king_dash = k.dash_time
			king_dash_cool = k.dash_cooldown
			king_dash_dir = input.move.normalized() if input.move.length() > 0.2 else king_aim
			_dash_hit.clear()
			king_wind = 0.0
			king_charge = 0.0
			events.append([Ev.DASH, i])
		if king_block:
			spd *= k.block_speed
		elif king_charge > 0.0:
			spd *= k.charge_slow
		elif king_spin > 0.0:
			pass
		elif input.attack or king_wind > 0.0:
			spd *= k.attack_slow
		var m := input.move.limit_length(1.0)
		x[i] += m.x * spd * DT
		y[i] += m.y * spd * DT
		moving[i] = 1 if m.length() > 0.1 else 0
	else:
		moving[i] = 0
	x[i] = clampf(x[i], 1.0, _len - 3.0)
	y[i] = clampf(y[i], 0.6, _depth - 0.6)
	if king_leap > 0.0:
		king_leap -= DT
		air[i] = maxf(king_leap, 0.0)
		if king_leap < 0.001:
			king_leap = 0.0
			king_dash = 0.0
			_land_leap()
		return
	if king_spin > 0.0:
		king_spin -= DT
		king_charge = 0.0
		if tick % 6 == 0 and free:
			var d: Dictionary = data.content.powers.whirlwind
			atk_tick[i] = tick
			_hit_shape({"shape": "arc", "reach": d.radius, "angle": 360, "push": d.push}, king_damage() * float(d.damage) * (1.0 + float(k.power_level) * (_spin_level - 1)))
		return
	if king_wind > 0.0:
		king_wind -= DT
		if king_wind <= 0.0:
			_king_strike()
		return
	if not free or king_block or king_dash > 0.0:
		king_charge = 0.0
		return
	var w: Dictionary = data.content.weapons[weapon]
	if input.heavy and king_cool <= 0.0:
		king_charge = minf(king_charge + DT, k.charge_time)
		return
	if king_charge > 0.0:
		_strike_force = clampf(king_charge / float(k.charge_time), 0.0, 1.0)
		king_charge = 0.0
		if w.heavy.has("lunge"):
			x[i] = clampf(x[i] + king_aim.x * float(w.heavy.lunge) * _strike_force, 1.0, _len - 3.0)
			y[i] = clampf(y[i] + king_aim.y * float(w.heavy.lunge) * _strike_force, 0.6, _depth - 0.6)
		_wind_up("heavy", 0.1, k.heavy_cooldown)
	elif input.attack and king_cool <= 0.0:
		if king_riposte > 0.0:
			king_riposte = 0.0
			_wind_up("riposte", w.windup * 0.6, w.cycle)
			add_stat("ripostes")
		else:
			_wind_up(["hit1", "hit2", "finish"][king_combo], w.windup, w.cycle)
			king_combo = (king_combo + 1) % 3
			king_combo_time = w.cycle + float(k.combo_window)


func _wind_up(kind: String, wind_: float, cycle: float) -> void:
	_strike = kind
	king_wind = wind_
	king_cool = cycle
	atk_tick[king] = tick
	events.append([Ev.SWING, king, weapon, king_aim, kind, _strike_force if kind == "heavy" else 0.0])


func king_damage() -> float:
	return bal.king.damage * (1.0 + mod("king_damage") + mod("king_damage_upgrade")) * _heat()


## Multiplicateur de dégâts commun : cri, rage, dernier carré.
func _heat() -> float:
	var m := 1.0
	if warcry_time > 0.0:
		m *= bal.warcry.damage
	if rage_time > 0.0:
		m *= bal.drops.rage_damage
	m *= 1.0 + mod("last_stand") * (1.0 - allies / float(bal.ally.count))
	m *= 1.0 + mod("martyr") * fallen.size()
	return m


func _king_strike() -> void:
	var k: Dictionary = bal.king
	var w: Dictionary = data.content.weapons[weapon].duplicate()
	var dmg: float = king_damage() * w.damage
	match _strike:
		"finish":
			dmg *= float(k.finisher_damage) * (1.0 + mod("finisher"))
			w.reach *= k.finisher_reach
			w.width = w.get("width", 0.0) * 1.5
			w.angle = minf(w.get("angle", 0.0) * 1.3, 360.0)
			w.push += k.finisher_push
			w.targets = int(w.get("targets", 0)) + 2
			add_stat("finishers")
		"riposte":
			dmg *= k.riposte_damage
			w = {"shape": "arc", "reach": k.riposte_reach, "angle": k.riposte_angle, "push": 2.0}
		"heavy":
			dmg *= lerpf(k.heavy_min, k.heavy_max, _strike_force)
			w = data.content.weapons[weapon].heavy.duplicate()
			w.back = float(w.get("lunge", 0.0)) * _strike_force # la fente blesse aussi ceux qu'elle traverse
	if _strike == "heavy":
		_kill_credit = "heavy"
	var hit := _hit_shape(w, dmg)
	_kill_credit = ""
	if hit > 0:
		if _strike == "finish" and mod("finisher_bolt") > 0.0:
			_zeus(int(mod("finisher_bolt")))
		# Au-delà de 100 %, une deuxième salve devient possible, puis une troisième.
		var bolts := int(mod("king_lightning")) + int(rng.randf() < fmod(mod("king_lightning"), 1.0))
		if bolts > 0:
			_zeus(3 * bolts)


## Frappe du roi dans une forme : "line", "arc", "chain" ou "fan". Rend le nombre de touchés.
func _hit_shape(w: Dictionary, dmg: float) -> int:
	var ox := x[king]
	var oy := y[king]
	var hit: PackedInt32Array = []
	var back: float = 0.3 + w.get("back", 0.0)
	if w.shape == "chain":
		hit = _chain(ox, oy, w)
	else:
		for e in range(FOE, foes_hi):
			if not alive[e]:
				continue
			var d := Vector2(x[e] - ox, y[e] - oy)
			var r := _e_radius[type[e]]
			var dist := d.length()
			if dist > float(w.reach) + r:
				continue
			match w.shape:
				"line":
					if d.dot(king_aim) > -back and absf(d.cross(king_aim)) < w.width + r:
						hit.append(e)
				"fan":
					var mid := (int(w.rays) - 1) * 0.5
					for n in int(w.rays):
						var ray := king_aim.rotated(deg_to_rad((n - mid) * w.spread))
						if d.dot(ray) > -0.3 and absf(d.cross(ray)) < w.width + r:
							hit.append(e)
							break
				_:
					if dist < 0.8 or absf(king_aim.angle_to(d)) < deg_to_rad(w.angle * 0.5):
						hit.append(e)
	var daze: float = w.get("stun", 0.0)
	for e in hit:
		var dir := Vector2(x[e] - ox, y[e] - oy).normalized()
		_push(e, dir * float(w.push))
		if daze > 0.0:
			stun[e] = maxf(stun[e], daze * (0.4 if _e_ai[type[e]] == "boss" else 1.0))
			_cancel(e)
		hurt(e, dmg, ox, oy, king)
	return hit.size()


func _chain(ox: float, oy: float, w: Dictionary) -> PackedInt32Array:
	var out: PackedInt32Array = []
	var points: PackedVector2Array = [Vector2(ox, oy)]
	var first := -1
	var best := 1e9
	for e in range(FOE, foes_hi):
		if alive[e]:
			var d := Vector2(x[e] - ox, y[e] - oy)
			if d.length() < float(w.reach) and absf(king_aim.angle_to(d)) < 0.6 and d.length() < best:
				best = d.length()
				first = e
	while first >= 0 and out.size() < int(w.targets):
		out.append(first)
		var from := Vector2(x[first], y[first])
		points.append(from)
		first = -1
		best = w.bounce
		for e in range(FOE, foes_hi):
			if alive[e] and not out.has(e) and from.distance_to(Vector2(x[e], y[e])) < best:
				best = from.distance_to(Vector2(x[e], y[e]))
				first = e
	if points.size() > 1:
		events.append([Ev.CHAIN, points])
	return out


func _crown() -> void:
	# Le plus proche survivant ramasse le casque.
	var best := -1
	var bd := 1e9
	for i in FOE:
		if alive[i]:
			var d := _dist(i, x[king], y[king])
			if d < bd:
				bd = d
				best = i
	if best < 0:
		return
	king = best
	throne[best] = true
	for r in rows.size():
		var at := rows[r].find(best)
		if at >= 0:
			rows[r].remove_at(at)
	_reindex()
	max_hp[best] = _king_max_hp()
	hp[best] = max_hp[best]
	king_grace = bal.king.grace
	king_wind = 0.0
	king_dash = 0.0
	king_charge = 0.0
	king_spin = 0.0
	king_leap = 0.0
	king_riposte = 0.0
	king_combo = 0
	king_down = 0.0
	stun[best] = 0.0
	add_stat("kings")
	events.append([Ev.NEW_KING, best])


func _foes_in(ax: float, ay: float, r: float) -> PackedInt32Array:
	var out: PackedInt32Array = []
	for e in range(FOE, foes_hi):
		if alive[e]:
			var dx := x[e] - ax
			var dy := y[e] - ay
			var rr := r + _e_radius[type[e]]
			if dx * dx + dy * dy < rr * rr:
				out.append(e)
	return out


# ------------------------------------------------------------------ La troupe

func _step_allies() -> void:
	var p: Dictionary = bal.postures[posture]
	var a: Dictionary = bal.ally
	var hold := posture != "assault"
	var strikes_in_shell := posture == "tortoise" and mod("tortoise_strike") > 0.0
	var fights: bool = p.attack or strikes_in_shell
	var reach: float = a.reach_phalanx if posture == "phalanx" else a.reach
	var spd: float = a.speed * p.speed * (1.0 + soft("speed"))
	if posture == "tortoise" and mod("carapace") > 0.0:
		spd = a.speed * (1.0 + soft("speed"))
	var chase: float = p.chase
	var dmg: float = a.damage * p.damage * (1.0 + mod("ally_damage")) * (1.0 + mod("ally_damage_upgrade")) * _heat()
	if strikes_in_shell:
		dmg = a.damage * mod("tortoise_strike") * (1.0 + mod("ally_damage")) * (1.0 + mod("ally_damage_upgrade")) * _heat()
	elif posture == "assault":
		dmg *= 1.0 + mod("assault_damage")
	var vet_bonus: float = bal.veterans.bonus
	var blaze := minf(mod("ignite"), 1.0)
	var aura2: float = pow(bal.king.aura_radius, 2)
	var kx := x[king]
	var ky := y[king]
	var king_on := king_down <= 0.0
	var crit := soft("crit")
	var cooldown: float = a.cooldown
	var regroup := hold and foes > 0
	for i in FOE:
		if not alive[i] or i == king:
			continue
		if cool[i] > 0.0:
			cool[i] -= DT
		if stun[i] > 0.0:
			stun[i] -= DT
			wind[i] = 0.0
			moving[i] = 0
			_slide(i)
			continue
		if _vx[i] != 0.0 or _vy[i] != 0.0:
			_slide(i)
		var t := target[i]
		if wind[i] > 0.0:
			wind[i] -= DT
			if wind[i] <= 0.0 and t >= FOE and alive[t]:
				var rr := reach + _e_radius[type[t]] + 0.6
				var dx := x[t] - x[i]
				var dy := y[t] - y[i]
				if dx * dx + dy * dy < rr * rr:
					var d := dmg * (0.9 + 0.2 * rng.randf())
					if king_on and (x[i] - kx) * (x[i] - kx) + (y[i] - ky) * (y[i] - ky) < aura2:
						d *= bal.king.aura_damage
					if crit > 0.0 and rng.randf() < crit:
						d *= 3.0
					if guard[i] > 0.0:
						d *= 2.0
					d *= 1.0 + vet_bonus * (galons[i] + laurels[i])
					if blaze > 0.0 and rng.randf() < blaze:
						_ignite(t)
					hurt(t, d, x[i], y[i], i)
			moving[i] = 0
			continue
		# Recherche de cible, étalée sur plusieurs pas.
		if (tick + i) % 8 == 0 or (t >= 0 and not alive[t]):
			t = -1
			if fights and foes > 0 and (not hold or rank[i] < 3 or (tick + i) % 24 == 0):
				t = nearest(x[i], y[i], reach, true)
				if t < 0 and not hold and (tick + i) % 16 == 0:
					t = _far_foe(x[i], y[i], chase)
			target[i] = t
		if t >= 0:
			var dx := x[t] - x[i]
			var dy := y[t] - y[i]
			var rr := reach + _e_radius[type[t]]
			face[i] = 1 if dx >= 0.0 else -1
			if dx * dx + dy * dy <= rr * rr:
				moving[i] = 0
				if fights and cool[i] <= 0.0:
					wind[i] = a.windup
					cool[i] = cooldown * (0.9 + 0.2 * rng.randf())
					atk_tick[i] = tick
				if not hold:
					# Au contact aussi, on garde ses distances : sinon la troupe s'empile en colonne.
					if (tick + i) % 2 == 0:
						_separate_ally(i)
					continue
			elif not hold:
				var d := sqrt(dx * dx + dy * dy)
				# Pas de place devant : il attend au deuxième rang au lieu de pousser dans le tas.
				var v := spd * clampf(1.0 - _jam[i] * 4.0, 0.0, 1.0)
				x[i] += dx / d * v * DT
				y[i] += dy / d * v * DT
				moving[i] = 1 if v > 0.3 * spd else 0
				if (tick + i) % 2 == 0:
					var push := _separate_ally(i)
					_jam[i] = maxf(-(push.x * dx + push.y * dy) / d, 0.0)
				continue
		# Tenir (ou regagner) sa place.
		var gx: float
		var gy: float
		if hold or foes == 0:
			var s := slot(i)
			gx = s.x
			gy = s.y
		else:
			# En assaut sans cible : avancer avec le roi, chacun à son rang.
			if (tick + i) % 2 == 0:
				_separate_ally(i)
			gx = maxf(x[i], minf(kx + 4.0 - rank[i] * float(bal.field.rank_gap), x[i] + 2.0)) if king_on else x[i]
			gy = y[i]
		var mx := gx - x[i]
		var my := gy - y[i]
		var m := sqrt(mx * mx + my * my)
		if m > 0.12:
			# Un homme loin de sa place court la rejoindre.
			var v: float = maxf(spd, a.speed * 1.3) if m > 3.0 and regroup else (a.speed * 1.4 if foes == 0 else spd)
			var s := minf(v * DT, m)
			x[i] += mx / m * s
			y[i] += my / m * s
			moving[i] = 1 if m > 0.3 else 0
			if t < 0:
				face[i] = 1 if mx > -0.8 else -1
		else:
			moving[i] = 0
			if t < 0:
				face[i] = 1


func _far_foe(ax: float, ay: float, r: float) -> int:
	var best := -1
	var bd := r * r
	for e in range(FOE + tick % 2, foes_hi, 2):
		if alive[e]:
			var dx := x[e] - ax
			var dy := (y[e] - ay) * 1.4
			var d := dx * dx + dy * dy
			if d < bd:
				bd = d
				best = e
	return best


## Écarte un homme de ses voisins, en proportion du chevauchement. Rend la poussée voulue.
func _separate_ally(i: int) -> Vector2:
	var ax := x[i]
	var ay := y[i]
	var cx := clampi(int(ax / CELL), 0, _gw - 1)
	var cy := clampi(int(ay / CELL), 0, _gh - 1)
	var ox := 0.0
	var oy := 0.0
	for gy in range(maxi(cy - 1, 0), mini(cy + 1, _gh - 1) + 1):
		for gx in range(maxi(cx - 1, 0), mini(cx + 1, _gw - 1) + 1):
			var j := _head[gy * _gw + gx]
			while j >= 0:
				if j != i and j < FOE:
					var dx := ax - x[j]
					var dy := ay - y[j]
					var d := dx * dx + dy * dy
					if d < ALLY_GAP * ALLY_GAP and d > 0.0001:
						d = sqrt(d)
						var k := (ALLY_GAP - d) / d * 0.4
						ox += dx * k
						oy += dy * k
				j = _next[j]
	x[i] = clampf(ax + clampf(ox, -0.35, 0.35), 0.5, _len - 0.5)
	y[i] = clampf(ay + clampf(oy, -0.35, 0.35), 0.4, _depth - 0.4)
	return Vector2(ox, oy)


func _slide(i: int) -> void:
	x[i] = clampf(x[i] + _vx[i] * 0.3, 0.5, _len - 0.5)
	y[i] = clampf(y[i] + _vy[i] * 0.3, 0.4, _depth - 0.4)
	_vx[i] *= 0.7
	_vy[i] *= 0.7
	if absf(_vx[i]) + absf(_vy[i]) < 0.03:
		_vx[i] = 0.0
		_vy[i] = 0.0


## Recul total voulu, en unités ; divisé par la masse.
func _push(i: int, by: Vector2) -> void:
	var m := 1.0
	if i >= FOE:
		m = _e_mass[type[i]]
	elif i == king:
		m = 1.6
	_vx[i] += by.x / m
	_vy[i] += by.y / m


# ------------------------------------------------------------------ Les ennemis

func _step_foes() -> void:
	_wall_hi = false
	for b in builds:
		if b.kind == "wall" and b.building <= 0.0:
			_wall_hi = true
	for i in range(FOE, foes_hi):
		if not alive[i]:
			continue
		if _vx[i] != 0.0 or _vy[i] != 0.0:
			_slide(i)
		if stun[i] > 0.0:
			stun[i] -= DT
			moving[i] = 0
			continue
		if air[i] > 0.0:
			# Saut : traverse les rangs.
			air[i] -= DT
			x[i] -= 9.0 * DT
			if air[i] <= 0.0:
				target[i] = -1
			continue
		if cool[i] > 0.0:
			cool[i] -= DT
		var ty := type[i]
		var ai := _e_ai[ty]
		var boss := ai == "boss"
		if wind[i] > 0.0:
			wind[i] -= DT
			moving[i] = 0
			if wind[i] <= 0.0:
				_foe_strike(i, ty, ai)
			continue
		var t := target[i]
		if (tick + i) % 8 == 0 or (t >= 0 and not alive[t]):
			t = nearest(x[i], y[i], 3.0 + _e_radius[ty], false)
			if t < 0 and (tick + i) % 32 == 0 or (t < 0 and target[i] >= 0 and alive[target[i]] == 0):
				t = _far_ally(x[i], y[i])
			elif t < 0:
				t = target[i] if target[i] >= 0 and alive[target[i]] else -1
			target[i] = t
		var gx := x[i] - 3.0
		var gy := _goal_y[i]
		var reach := _e_reach[ty]
		var d := 1e9
		if t >= 0:
			gx = x[t]
			gy = y[t]
			d = sqrt((gx - x[i]) * (gx - x[i]) + (gy - y[i]) * (gy - y[i]))
			face[i] = 1 if gx > x[i] else -1
		if boss:
			if t >= 0 and cool[i] <= 0.0 and d < reach:
				_boss_act(i, ty, d)
				continue
			if d < _e_radius[ty] + 1.2:
				moving[i] = 0
				continue
		elif ai == "ranged" and ammo[i] > 0:
			if d <= reach:
				moving[i] = 0
				if cool[i] <= 0.0:
					wind[i] = _e_wind[ty]
					cool[i] = _e_cool[ty] * (0.85 + 0.3 * rng.randf())
					atk_tick[i] = tick
				if (tick + i) % 3 == 0:
					_separate_foe(i, ty)
				continue
			gy = y[i] + clampf(gy - y[i], -1.0, 1.0)
		elif ai == "charger":
			if t >= 0 and cool[i] <= 0.0 and d < reach and d > 3.0:
				wind[i] = _e_wind[ty]
				cool[i] = _e_cool[ty]
				_lane(i, ty, x[t], y[t])
				continue
			if d <= 1.4 + _e_radius[ty]:
				moving[i] = 0
				if (tick + i) % 40 == 0:
					atk_tick[i] = tick
					hurt(t, _foe_damage(ty) * 0.6, x[i], y[i], i)
				continue
		else:
			if ai == "ranged":
				reach = 1.3
			if ai == "leaper" and not _leapt[i] and t >= 0 and d < 3.2 and t != king and posture != "tortoise":
				_leapt[i] = 1
				air[i] = float(enemy_defs[ty].leap) / 9.0
				events.append([Ev.LEAP, i])
				continue
			if d <= reach + 0.42 + (_e_radius[ty] - 0.42):
				moving[i] = 0
				if cool[i] <= 0.0:
					wind[i] = _e_wind[ty]
					cool[i] = minf(_e_cool[ty], 2.4) * (0.9 + 0.2 * rng.randf())
					atk_tick[i] = tick
					if ai == "sweeper":
						telegraphs.append({"shape": "circle", "x": x[i] + face[i] * 1.6, "y": y[i], "r": enemy_defs[ty].blast, "t": wind[i], "total": wind[i],
								"kind": "sweep", "src": i, "uid": _uid[i], "damage": _foe_damage(ty), "push": enemy_defs[ty].push})
				continue
		var spd := _e_speed[ty]
		if not builds.is_empty():
			var s := _obstacles(i, ty, gx)
			if s.x < 0.0:
				moving[i] = 0
				continue
			spd *= s.x
			if s.y != 0.0:
				gy = y[i] + s.y * 3.0
				gx = x[i] - 0.4
		var mx := gx - x[i]
		var my := gy - y[i]
		var m := maxf(sqrt(mx * mx + my * my), 0.01)
		x[i] += mx / m * spd * DT
		y[i] += my / m * spd * DT
		moving[i] = 1
		if (tick + i) % 2 == 0:
			_separate_foe(i, ty)


func _far_ally(ax: float, ay: float) -> int:
	var best := -1
	var bd := 1e9
	for i in FOE:
		if alive[i]:
			var dx := x[i] - ax
			var dy := y[i] - ay
			var d := dx * dx + dy * dy
			if d < bd:
				bd = d
				best = i
	return best


## x = facteur de vitesse (< 0 : arrêté, occupé à abattre un mur), y = contournement (-1, 0, 1).
func _obstacles(i: int, ty: int, gx: float) -> Vector2:
	var out := Vector2(1.0, 0.0)
	var r := _e_radius[ty]
	for b in builds:
		if b.building > 0.0:
			continue
		var dx: float = x[i] - b.x
		var dy: float = y[i] - b.y
		var hh: float = b.h * 0.5
		match b.kind:
			"wall":
				# Seul un ennemi qui va vers la gauche est arrêté : passé derrière, il peut se retourner.
				if gx < x[i] and dx > 0.0 and dx < b.w * 0.5 + r + 0.7 and absf(dy) < hh + r * 0.5:
					if _e_mass[ty] >= 20.0: # un boss piétine le mur, sans attendre son prochain coup
						b.hp -= float(bal.builds.wall.trample) * DT
						b.hit = tick
						return Vector2(-1.0, 0.0)
					var edge := hh - absf(dy)
					var side := 1.0 if dy >= 0.0 else -1.0
					var by: float = b.y + side * (hh + 0.8)
					if edge < 3.2 and by > 0.6 and by < _depth - 0.6 and not _walled(b.x, by) and _e_mass[ty] < 5:
						return Vector2(0.9, side)
					if cool[i] <= 0.0:
						cool[i] = _e_cool[ty]
						atk_tick[i] = tick
						b.hp -= _foe_damage(ty) * (0.6 if _e_mass[ty] < 5 else 3.0)
						b.hit = tick
					return Vector2(-1.0, 0.0)
			"stakes":
				if absf(dx) < b.w * 0.5 + r and absf(dy) < hh:
					out.x = minf(out.x, bal.builds.stakes.slow)
					if (tick + i) % 10 == 0:
						var dmg: float = bal.builds.stakes.dps / 3.0
						b.hp -= dmg
						_kill_credit = "stakes"
						hurt(i, dmg, x[i] - 1.0, y[i], -1)
						_kill_credit = ""
						if not alive[i]:
							return Vector2(-1.0, 0.0)
	return out


func _walled(ax: float, ay: float) -> bool:
	for b in builds:
		if b.kind == "wall" and b.building <= 0.0 and absf(b.x - ax) < 2.0 and absf(b.y - ay) < b.h * 0.5:
			return true
	return false


func _separate_foe(i: int, ty: int) -> void:
	var r := _e_radius[ty]
	var heavy := _e_mass[ty]
	var ax := x[i]
	var ay := y[i]
	var cx := clampi(int(ax / CELL), 0, _gw - 1)
	var cy := clampi(int(ay / CELL), 0, _gh - 1)
	var ox := 0.0
	var oy := 0.0
	var n := 0
	var y1 := mini(cy + 1, _gh - 1)
	var x1 := mini(cx + 1, _gw - 1)
	for gy in range(maxi(cy - 1, 0), y1 + 1):
		for gx in range(maxi(cx - 1, 0), x1 + 1):
			var j := _head[gy * _gw + gx]
			while j >= 0:
				if j != i:
					var dx := ax - x[j]
					var dy := ay - y[j]
					var want := r + (0.42 if j < FOE else _e_radius[type[j]])
					var d := dx * dx + dy * dy
					if d < want * want and d > 0.0001 and alive[j]:
						d = sqrt(d)
						var k := (want - d) / d
						if j >= FOE:
							var mj := _e_mass[type[j]]
							k *= 0.5 if mj == heavy else (0.9 if mj > heavy else 0.05)
						else:
							k *= 0.9 if heavy < 5 else 0.3
						ox += dx * k
						oy += dy * k
						n += 1
						if n >= 10:
							break
				j = _next[j]
	if n > 0:
		ox = clampf(ox, -0.3, 0.3)
		oy = clampf(oy, -0.3, 0.3)
		x[i] = clampf(ax + ox, 0.5, _len + 2.0)
		y[i] = clampf(ay + oy, 0.4, _depth - 0.4)


func _foe_damage(ty: int) -> float:
	return _e_damage[ty] * _dmg_mul


func _foe_strike(i: int, ty: int, ai: String) -> void:
	var t := target[i]
	if ai == "ranged" and ammo[i] <= 0:
		ai = "melee"
	match ai:
		"ranged":
			if t < 0 or not alive[t]:
				return
			ammo[i] -= 1
			var d := absf(x[t] - x[i])
			if enemy_defs[ty].shot == "pot":
				var tx := x[t] - 1.0
				var dur := 1.5
				_shoot(SHOT_POT, 1, x[i], y[i], tx, y[t], dur, _foe_damage(ty))
				telegraphs.append({"shape": "circle", "x": tx, "y": y[t], "r": enemy_defs[ty].blast, "t": dur, "total": dur, "kind": "fire", "src": -1, "uid": 0,
						"damage": _foe_damage(ty), "push": 0.5})
			else:
				# Tir en cloche dans la masse, pas seulement sur le premier rang.
				var tx := x[t] - rng.randf() * 5.0
				_shoot(SHOT_ARROW, 1, x[i], y[i], tx, clampf(y[t] + rng.randf_range(-2.0, 2.0), 0.5, _depth - 0.5), 0.6 + d * 0.035, _foe_damage(ty))
		"melee", "leaper":
			if t >= 0 and alive[t]:
				var rr := minf(_e_reach[ty], 2.0) + 1.0
				if (x[t] - x[i]) * (x[t] - x[i]) + (y[t] - y[i]) * (y[t] - y[i]) < rr * rr:
					hurt(t, _foe_damage(ty) * (0.6 if ammo[i] == 0 and enemy_defs[ty].has("ammo") else 1.0), x[i], y[i], i)


func _cancel(i: int) -> void:
	wind[i] = 0.0
	for k in range(telegraphs.size() - 1, -1, -1):
		if telegraphs[k].src == i and telegraphs[k].uid == _uid[i]:
			telegraphs.remove_at(k)
	for k in range(charges.size() - 1, -1, -1):
		if charges[k].i == i:
			charges.remove_at(k)


func _lane(i: int, ty: int, tx: float, ty_: float) -> void:
	var dir := Vector2(tx - x[i], (ty_ - y[i]) * 0.5).normalized()
	face[i] = 1 if dir.x > 0.0 else -1
	telegraphs.append({"shape": "lane", "x": x[i], "y": y[i], "dir": dir, "len": 13.0, "r": _e_radius[ty] + 0.5, "t": wind[i], "total": wind[i],
			"kind": "charge", "src": i, "uid": _uid[i], "damage": _foe_damage(ty), "push": enemy_defs[ty].push})


func _boss_act(i: int, ty: int, d: float) -> void:
	var def := enemy_defs[ty]
	var moves: Array = def.moves
	var act: String = moves[rng.randi_range(0, moves.size() - 1)]
	if act == "slam" and d > float(def.blast) + 1.5:
		act = moves[0]
	elif act != "slam" and d < 3.5 and rng.randf() < 0.5 and moves.has("slam"):
		act = "slam"
	var t := target[i]
	var w := _e_wind[ty]
	wind[i] = w
	cool[i] = _e_cool[ty]
	atk_tick[i] = tick
	var base := {"t": w, "total": w, "src": i, "uid": _uid[i], "damage": _foe_damage(ty), "push": def.push}
	match act:
		"charge":
			_lane(i, ty, x[t], y[t])
		"slam":
			telegraphs.append(base.merged({"shape": "circle", "x": x[i] + face[i] * 1.5, "y": y[i], "r": def.blast, "kind": "slam"}))
		"throw":
			var a := _random_ally()
			telegraphs.append(base.merged({"shape": "circle", "x": x[a], "y": y[a], "r": 3.0, "kind": "rock"}))
		"lightning":
			for _k in 4:
				var a := _random_ally()
				telegraphs.append(base.merged({"shape": "circle", "x": x[a], "y": y[a], "r": 2.2, "kind": "lightning"}))
		"summon":
			var id := enemy_ids.find(def.summon[0])
			for _k in int(def.summon[1]):
				spawn(id, minf(x[i] + rng.randf_range(2.0, 6.0), _len), rng.randf_range(1.0, _depth - 1.0))


func _random_ally() -> int:
	for _k in 40:
		var i := rng.randi_range(0, FOE - 1)
		if alive[i]:
			return i
	for i in FOE:
		if alive[i]:
			return i
	return king


func _step_telegraphs() -> void:
	for k in range(telegraphs.size() - 1, -1, -1):
		if k >= telegraphs.size():
			continue
		var g := telegraphs[k]
		g.t -= DT
		if g.src >= 0 and (not alive[g.src] or _uid[g.src] != g.uid):
			telegraphs.remove_at(k)
			continue
		if g.t > 0.0:
			continue
		telegraphs.remove_at(k)
		if g.shape == "lane":
			if g.src >= 0:
				charges.append({"i": g.src, "uid": g.uid, "dir": g.dir, "left": g.len, "hit": {}, "damage": g.damage, "push": g.push, "r": g.r})
				events.append([Ev.BOSS_CHARGE, g.src])
			continue
		events.append([Ev.BLAST, g.x, g.y, g.r, g.kind])
		for i in FOE:
			if not alive[i] or _dist(i, g.x, g.y) > float(g.r):
				continue
			var from := Vector2(g.x, g.y)
			if g.src >= 0 and g.kind != "rock" and g.kind != "lightning":
				from = Vector2(x[g.src], y[g.src])
			_push(i, (Vector2(x[i], y[i]) - from).normalized() * float(g.push))
			var contact: bool = g.kind == "slam" or g.kind == "sweep"
			hurt(i, g.damage, from.x, from.y, g.src if contact else -1, "blast")
			if g.src >= 0 and stun[g.src] > 0.0 and contact:
				break # parade : le coup s'arrête net


func _step_charges() -> void:
	for k in range(charges.size() - 1, -1, -1):
		if k >= charges.size():
			continue
		var c := charges[k]
		var i: int = c.i
		if not alive[i] or _uid[i] != c.uid or stun[i] > 0.0:
			charges.remove_at(k)
			continue
		var v: float = 15.0 * DT
		x[i] = clampf(x[i] + c.dir.x * v, 1.0, _len)
		y[i] = clampf(y[i] + c.dir.y * v, 0.5, _depth - 0.5)
		moving[i] = 1
		c.left -= v
		for a in FOE:
			if alive[a] and not c.hit.has(a) and _dist(a, x[i], y[i]) < float(c.r) + 0.4:
				c.hit[a] = true
				var side := signf(y[a] - y[i]) if y[a] != y[i] else 1.0
				_push(a, Vector2(c.dir.x * 0.8, side) * float(c.push))
				hurt(a, c.damage, x[i], y[i], i, "charge")
				if stun[i] > 0.0:
					break
		for b in builds:
			if b.building > 0.0 or b.kind == "oil":
				continue
			if absf(x[i] - b.x) < b.w * 0.5 + _e_radius[type[i]] and absf(y[i] - b.y) < b.h * 0.5 + 0.3:
				# Un obstacle arrête la charge et étourdit.
				b.hp -= 260.0
				b.hit = tick
				stun[i] = 2.5
				if b.kind == "stakes":
					_kill_credit = "stakes"
					hurt(i, bal.builds.stakes.charge_damage * (1.0 if _e_mass[type[i]] < 20 else 3.0), b.x, b.y, -1)
					_kill_credit = ""
				break
		if c.left <= 0.0 or not alive[i] or stun[i] > 0.0:
			var at := charges.find(c) # une parade a pu déjà retirer cette charge
			if at >= 0:
				charges.remove_at(at)


# ------------------------------------------------------------------ Dégâts

var _kill_credit := ""


## Inflige des dégâts à i. kind : "melee", "arrow", "blast", "charge".
func hurt(i: int, dmg: float, sx: float, sy: float, src: int, kind := "melee") -> void:
	if not alive[i] or dmg <= 0.0:
		return
	if i < FOE:
		if aegis_time > 0.0:
			return
		if i == king:
			if king_grace > 0.0 or king_dash > 0.0:
				return
			var facing := Vector2(sx - x[i], sy - y[i]).dot(king_aim) > -0.2
			if king_block and facing:
				if king_block_time <= float(bal.king.parry_window):
					events.append([Ev.PARRY, i, src])
					king_riposte = bal.king.riposte_window
					king_cool = 0.0
					if mod("parry_bolt") > 0.0:
						_zeus(int(mod("parry_bolt")))
					add_stat("parries")
					_gain_fury(bal.warcry.fury_per_parry)
					if src >= FOE and alive[src]:
						var boss := _e_ai[type[src]] == "boss"
						_cancel(src)
						stun[src] = bal.king.parry_stun
						_push(src, Vector2(x[src] - x[i], y[src] - y[i]).normalized() * 1.5)
						if boss:
							add_stat("boss_parries")
					if kind == "arrow":
						add_stat("arrows_blocked")
					return
				dmg *= 1.0 - float(bal.king.block)
				events.append([Ev.BLOCK, i])
		else:
			var p: Dictionary = bal.postures[posture]
			var chance: float = (p.block_arrow if kind == "arrow" else p.block) + block_bonus()
			if posture == "assault":
				chance += mod("assault_block")
			if not banner.is_empty() and _dist(i, banner.x, banner.y) < float(banner.r):
				chance += float(data.content.powers.banner.block)
			if warcry_time > 0.0:
				dmg *= 1.0 - minf(mod("warcry_armor"), 0.9)
			chance = minf(chance, 0.95)
			if shield[i] <= 0.0 or stun[i] > 0.0:
				chance = 0.0
			elif kind != "arrow" and (sx - x[i]) * face[i] < -0.4:
				chance = 0.0 # pris à revers
			elif kind == "blast" or kind == "charge":
				chance *= 0.6 if posture == "tortoise" else 0.25
			if chance > 0.0 and rng.randf() < minf(chance, 0.96):
				shield[i] -= dmg * float(bal.ally.shield_wear) * (0.5 if posture == "tortoise" else 1.0)
				events.append([Ev.BLOCK, i])
				if kind == "arrow":
					add_stat("arrows_blocked")
				if shield[i] <= 0.0:
					shield[i] = 0.0
					events.append([Ev.SHIELD_BREAK, i])
				elif kind == "melee" and src >= FOE and mod("thorns") > 0.0:
					hurt(src, mod("thorns"), x[i], y[i], i)
				if posture == "tortoise" and mod("carapace") > 0.0 and src >= FOE:
					_push(src, Vector2(0.8 * soft("carapace"), 0.0))
				return
	hp[i] -= dmg
	hit_tick[i] = tick
	events.append([Ev.HIT, i, dmg, src, src == king and src >= 0])
	if hp[i] <= 0.0:
		_die(i, src, sx)


func _die(i: int, src: int, sx: float) -> void:
	alive[i] = 0
	hp[i] = 0.0
	wind[i] = 0.0
	var was_king := i == king and i < FOE
	events.append([Ev.DEATH, i, type[i], x[i], y[i], signf(x[i] - sx), was_king])
	if i < FOE:
		allies -= 1
		wave_losses += 1
		add_stat("losses")
		fallen.append({"id": i, "wave": wave, "king": was_king})
		if was_king:
			king_down = bal.king.succession
			fury = 0.0
			king_block = false
			king_dash = 0.0
			king_wind = 0.0
			king_cool = 0.0
			king_charge = 0.0
			king_spin = 0.0
			king_leap = 0.0
			king_riposte = 0.0
		else:
			var r := row_of[i]
			var at := rows[r].find(i)
			if at >= 0:
				rows[r].remove_at(at)
				var file := rows[r]
				for k in range(at, file.size()):
					rank[file[k]] = k
		if src >= FOE and alive[src]:
			kills[src] += 1
		if mod("last_breath") > 0.0:
			for e in _foes_in(x[i], y[i], 2.0):
				hurt(e, mod("last_breath"), x[i], y[i], -1)
		return
	foes -= 1
	bosses.erase(i)
	if burn[i] > 0.0:
		burn[i] = 0.0
		if mod("burn_spread") > 0.0:
			for e in _foes_in(x[i], y[i], 2.5):
				_ignite(e)
	var ty := type[i]
	var def := enemy_defs[ty]
	var boss := _e_ai[ty] == "boss"
	add_stat("kills")
	add_stat("kills_" + enemy_ids[ty])
	add_stat("value", def.value)
	add_stat("bronze_gain", def.bronze * (1.0 + mod("bronze")))
	corpses += (12.0 if boss else 1.0) * (1.0 + mod("corpses"))
	if boss:
		add_stat("boss_kills")
	if _kill_credit != "":
		add_stat(_kill_credit + "_kills")
	if src >= 0 and src < FOE:
		kills[src] += 1
		if src == king:
			add_stat("king_kills")
			_gain_fury(bal.warcry.fury_per_king_kill)
			var heal := mod("king_kill_heal")
			if heal > 0.0:
				heal_around(x[king], y[king], 5.0, heal)
		else:
			_gain_fury(bal.warcry.fury_per_kill)
			if posture == "assault" and mod("lifesteal") > 0.0:
				hp[src] = minf(hp[src] + mod("lifesteal"), max_hp[src])
			var steps: Array = bal.veterans.kills
			if galons[src] < steps.size() and kills[src] >= int(steps[galons[src]]):
				galons[src] += 1
				_promote_hp(src)
				add_stat("veterans%d" % galons[src])
				events.append([Ev.RANK_UP, src, galons[src]])
	if boss or rng.randf() < bal.drops.rate * (1.0 + mod("drops")):
		_drop(x[i], y[i])


func heal_around(ax: float, ay: float, r: float, amount: float) -> void:
	for i in FOE:
		if alive[i] and hp[i] < max_hp[i] and _dist(i, ax, ay) < r:
			hp[i] = minf(hp[i] + amount, max_hp[i])


# ------------------------------------------------------------------ Projectiles

func _shoot(kind: int, team: int, ax: float, ay: float, bx: float, by: float, dur: float, dmg: float) -> void:
	if shot_n >= MAX_SHOTS:
		return
	var n := shot_n
	shot_n += 1
	shot_kind[n] = kind
	shot_team[n] = team
	shot_x0[n] = ax
	shot_y0[n] = ay
	shot_x1[n] = bx
	shot_y1[n] = by
	shot_t[n] = 0.0
	shot_dur[n] = dur
	shot_dmg[n] = dmg
	events.append([Ev.SHOOT, kind, team, ax, ay])


func _step_shots() -> void:
	var n := 0
	while n < shot_n:
		shot_t[n] += DT
		if shot_t[n] < shot_dur[n]:
			n += 1
			continue
		var kind := shot_kind[n]
		var team := shot_team[n]
		var bx := shot_x1[n]
		var by := shot_y1[n]
		var from := shot_x0[n]
		var dmg := shot_dmg[n]
		shot_n -= 1
		for a: PackedFloat32Array in [shot_x0, shot_y0, shot_x1, shot_y1, shot_t, shot_dur, shot_dmg]:
			a[n] = a[shot_n]
		shot_kind[n] = shot_kind[shot_n]
		shot_team[n] = shot_team[shot_n]
		if kind == SHOT_POT:
			continue # l'impact est porté par la zone annoncée
		events.append([Ev.SHOT_LAND, bx, by, kind, team])
		if team == 1:
			var t := nearest(bx, by, 0.7, false)
			if t >= 0:
				hurt(t, dmg, from, by, -1, "arrow")
		else:
			var blast := soft("javelin_blast")
			var blaze := mod("ignite") > 0.0 and rng.randf() < mod("ignite") * 2.0
			_kill_credit = "javelin"
			if blast > 0.0:
				events.append([Ev.BLAST, bx, by, blast, "javelin"])
				for e in _foes_in(bx, by, blast):
					if blaze:
						_ignite(e)
					hurt(e, dmg * 0.5, from, by, -1, "arrow")
			else:
				var t := nearest(bx, by, 0.9, true)
				if t >= 0:
					hurt(t, dmg, from, by, -1, "arrow")
			_kill_credit = ""


# ------------------------------------------------------------------ Constructions

func _building() -> bool:
	for b in builds:
		if b.building > 0.0:
			return true
	return false


## Une construction du genre est-elle possible (hors coût en bois et bronze, géré par la campagne) ?
func can_build(kind: String, wood: float, bronze: float) -> bool:
	var d: Dictionary = bal.builds[kind]
	var n := 0
	for b in builds:
		if b.kind == kind:
			n += 1
	return n < int(d.max) and corpses >= float(d.corpses) and (d.wood == 0 or wood >= float(d.wood)) and (d.bronze == 0 or bronze >= float(d.bronze))


## Pose une construction ; time = 0 : immédiate. Les corps sont consommés ici.
func add_build(kind: String, ax: float, ay: float, time_: float, free := false) -> void:
	var d: Dictionary = bal.builds[kind]
	if not free:
		corpses -= float(d.corpses)
	var hp_: float = d.hp * (1.0 + (mod("wall_hp") if kind == "wall" else 0.0))
	var hh: float = d.h * 0.5
	builds.append({"kind": kind, "x": ax, "y": clampf(ay, hh, _depth - hh), "w": d.w, "h": d.h, "hp": hp_, "max_hp": hp_,
			"building": time_, "total": maxf(time_, 0.01), "burning": 0.0, "hit": -1000})
	if kind == "wall":
		add_stat("walls_built")
	if time_ > 0.0:
		events.append([Ev.WALL_START, ax, ay])
	else:
		events.append([Ev.BUILT, builds.size() - 1])


func _step_builds() -> void:
	var built: Array[Dictionary] = []
	for k in range(builds.size() - 1, -1, -1):
		var b := builds[k]
		if b.building > 0.0:
			b.building -= DT
			if b.building <= 0.0:
				built.append(b)
			continue
		if b.kind == "oil" and active:
			if b.burning > 0.0:
				b.burning -= DT
				if tick % 6 == 0:
					_kill_credit = "oil"
					for e in _in_rect(b):
						hurt(e, bal.builds.oil.dps * 0.2 * (2.5 if _e_mass[type[e]] >= 20 else 1.0), x[e] - 1.0, y[e], -1)
					_kill_credit = ""
				if b.burning <= 0.0:
					b.hp = 0.0
			elif tick % 10 == 0:
				var weight := 0.0
				for e in _in_rect(b):
					weight += _e_mass[type[e]]
				if weight >= float(bal.builds.oil.trigger):
					b.burning = bal.builds.oil.burn
					events.append([Ev.OIL, b.x, b.y])
		if b.hp <= 0.0:
			events.append([Ev.BUILD_LOST, b.x, b.y, b.kind])
			if b.kind == "wall" and mod("wall_blast") > 0.0:
				events.append([Ev.BLAST, b.x, b.y, 3.5, "fire"])
				_kill_credit = "wall"
				for e in _foes_in(b.x, b.y, 3.5):
					hurt(e, mod("wall_blast") * (1.0 + 0.05 * wave), b.x, b.y, -1)
				_kill_credit = ""
			builds.remove_at(k)
	# Indices annoncés une fois les suppressions faites.
	for b in built:
		events.append([Ev.BUILT, builds.find(b)])


func _in_rect(b: Dictionary) -> PackedInt32Array:
	var out: PackedInt32Array = []
	for e in range(FOE, foes_hi):
		if alive[e] and absf(x[e] - b.x) < b.w * 0.5 + 0.3 and absf(y[e] - b.y) < b.h * 0.5:
			out.append(e)
	return out


# ------------------------------------------------------------------ Bonus au sol

func _drop(ax: float, ay: float, forced := "") -> void:
	var table: Dictionary = bal.drops.table
	var kind := forced
	if kind == "":
		var sum := 0.0
		for id: String in table:
			sum += table[id]
		var r := rng.randf() * sum
		for id: String in table:
			r -= table[id]
			if r <= 0.0:
				kind = id
				break
	drops.append({"kind": kind, "x": minf(ax, _len - 6.0), "y": ay, "t": float(bal.drops.life)})
	events.append([Ev.DROP, ax, ay, kind])


func _step_drops() -> void:
	for k in range(drops.size() - 1, -1, -1):
		var d := drops[k]
		d.t -= DT
		if king_down <= 0.0 and allies > 0 and _dist(king, d.x, d.y) < float(bal.drops.radius):
			_pickup(d)
			drops.remove_at(k)
		elif d.t <= 0.0:
			drops.remove_at(k)


func _pickup(d: Dictionary) -> void:
	var b: Dictionary = bal.drops
	match d.kind:
		"wine":
			for i in FOE:
				if alive[i] and _dist(i, x[king], y[king]) < float(b.wine_radius):
					hp[i] = minf(hp[i] + max_hp[i] * b.wine_heal, max_hp[i])
		"rage":
			rage_time = b.rage_time
		"aegis":
			aegis_time = b.aegis_time
		"zeus":
			_zeus(b.zeus_targets)
		"bundle":
			volleys += 1
			javelin_cool = 0.0
	add_stat("pickups")
	events.append([Ev.PICKUP, d.x, d.y, d.kind])


func _zeus(n: int) -> void:
	var pool: PackedInt32Array = []
	for e in range(FOE, foes_hi):
		if alive[e]:
			pool.append(e)
	for _k in mini(n, pool.size()):
		var at := rng.randi_range(0, pool.size() - 1)
		var e := pool[at]
		pool.remove_at(at)
		events.append([Ev.BLAST, x[e], y[e], 1.2, "zeus"])
		hurt(e, bal.drops.zeus_damage * (1.0 + 0.06 * wave), x[e] - 1.0, y[e], king, "blast")
