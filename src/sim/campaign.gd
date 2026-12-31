## Une partie : enchaînement bataille → faveur → camp, ressources, achats, exploits. Sans rendu.
class_name Campaign
extends RefCounted

enum Phase { BATTLE, BOON, CAMP, OVER }

var data: GameData
var sim: BattleSim
var profile: Profile
var phase := Phase.CAMP
var wave := 0                     ## dernière vague lancée
var bronze := 0.0
var wood := 0.0
var levels := {}                  ## amélioration → niveau
var boons := {}                   ## faveur → nombre
var offer: Array[String] = []     ## faveurs proposées
## Par vague terminée ou perdue : {wave, kills, losses, time}
var history: Array[Dictionary] = []
## Bilan du retour au camp : {wave, losses, kills, bronze, wood, healed, repaired}
var report := {}
var unlocked_now: Array[Dictionary] = [] ## exploits réalisés pendant cette partie
var new_unlocks: Array[Dictionary] = []  ## file à annoncer ; l'interface la vide

var _bronze_seen := 0.0
var _kills_before := 0.0
var _totals_seen := {}
var _finished := false


func _init(data_: GameData, profile_: Profile, seed_: int, weapon := "spear") -> void:
	data = data_
	profile = profile_
	sim = BattleSim.new(data, seed_)
	sim.weapon = weapon
	wood = data.bal.camp.wood_base
	for id: String in data.bal.upgrades:
		levels[id] = 0


## Un pas de 1/30 s. À n'appeler qu'en bataille et au camp (au camp, la troupe se replace).
func step(input: BattleInput) -> void:
	if phase == Phase.OVER:
		return
	sim.step(input)
	var gain: float = sim.stats.get("bronze_gain", 0.0)
	bronze += gain - _bronze_seen
	_bronze_seen = gain
	if sim.tick % 15 == 0:
		_check_quests()
	if phase != Phase.BATTLE:
		return
	if sim.allies <= 0:
		_log_wave()
		_finish()
	elif sim.wave_cleared():
		_win_wave()


func start_wave() -> void:
	if phase != Phase.CAMP:
		return
	wave += 1
	_kills_before = sim.stats.get("kills", 0.0)
	if sim.is_boss_wave(wave):
		for k in int(sim.mod("free_walls")):
			sim.add_build("wall", sim.line_x + 5.0, 4.0 + 8.0 * k, 0.0, true)
	sim.start_wave(wave)
	phase = Phase.BATTLE


func _win_wave() -> void:
	sim.add_stat("waves")
	if wave >= 2 and sim.wave_losses == 0:
		sim.add_stat("perfect_waves")
	var c: Dictionary = data.bal.camp
	var kills: float = sim.stats.get("kills", 0.0) - _kills_before
	_log_wave()
	sim.end_wave()
	var wood_gain: float = c.wood_base + c.wood_per_wave * wave
	wood += wood_gain
	var heal: float = minf(c.free_heal + sim.mod("free_heal"), 1.0)
	var healed := 0.0
	var repaired := 0.0
	for i in BattleSim.FOE:
		if sim.alive[i]:
			var h: float = (sim.max_hp[i] - sim.hp[i]) * (1.0 if i == sim.king else heal)
			sim.hp[i] += h
			healed += h
			var s: float = maxf(sim.shield_max() - sim.shield[i], 0.0) * float(c.free_repair)
			sim.shield[i] += s
			repaired += s
	report = {"wave": wave, "losses": sim.wave_losses, "kills": int(kills), "wood": wood_gain, "healed": healed, "repaired": repaired}
	_check_quests()
	profile.save() # une fermeture brutale ne perd que la vague en cours
	_roll_offer()
	phase = Phase.BOON if not offer.is_empty() else Phase.CAMP


func _log_wave() -> void:
	history.append({"wave": wave, "kills": int(sim.stats.get("kills", 0.0) - _kills_before), "losses": sim.wave_losses, "time": sim.wave_time})


func _finish() -> void:
	if _finished:
		return
	_finished = true
	_check_quests()
	phase = Phase.OVER
	profile.record(self)


## Abandonner la partie (menu pause) : elle est enregistrée telle quelle.
func give_up() -> void:
	if phase != Phase.OVER:
		if phase == Phase.BATTLE:
			_log_wave()
		_finish()


func score() -> int:
	return int(sim.stats.get("value", 0.0) * 10.0 + 500.0 * sim.stats.get("waves", 0.0))


# ------------------------------------------------------------------ Faveurs

func _boon_pool() -> Array[String]:
	var out: Array[String] = []
	for id: String in data.content.boons:
		var b: Dictionary = data.content.boons[id]
		if profile.is_unlocked("boon", id) and int(boons.get(id, 0)) < int(b.max):
			out.append(id)
	return out


func _roll_offer() -> void:
	var pool := _boon_pool()
	offer.clear()
	while offer.size() < 3 and not pool.is_empty():
		var at := sim.rng.randi_range(0, pool.size() - 1)
		offer.append(pool[at])
		pool.remove_at(at)


func reroll() -> bool:
	if phase != Phase.BOON or bronze < float(data.bal.camp.reroll_cost):
		return false
	bronze -= data.bal.camp.reroll_cost
	_roll_offer()
	return true


func take_boon(id: String) -> bool:
	if phase != Phase.BOON or not offer.has(id):
		return false
	boons[id] = int(boons.get(id, 0)) + 1
	var m: Dictionary = data.content.boons[id].mods
	for key: String in m:
		_add_mod(key, m[key])
	offer.clear()
	phase = Phase.CAMP
	return true


func _add_mod(key: String, value: float) -> void:
	var old_shield := sim.shield_max()
	sim.mods[key] = sim.mod(key) + value
	if key == "ally_hp" or key == "ally_hp_upgrade" or key == "king_damage_upgrade":
		_refresh_hp()
	if key.begins_with("ally_block"):
		for i in BattleSim.FOE:
			if sim.alive[i]:
				sim.shield[i] += sim.shield_max() - old_shield


## Un maximum relevé donne la vie correspondante aux vivants.
func _refresh_hp() -> void:
	var hp: float = data.bal.ally.hp * (1.0 + sim.mod("ally_hp")) * (1.0 + sim.mod("ally_hp_upgrade"))
	for i in BattleSim.FOE:
		if sim.alive[i]:
			var top := sim._king_max_hp() if i == sim.king else hp
			sim.hp[i] += maxf(top - sim.max_hp[i], 0.0)
			sim.max_hp[i] = top


# ------------------------------------------------------------------ Camp

func upgrade_cost(id: String) -> int:
	var u: Dictionary = data.bal.upgrades[id]
	return int(round(u.cost * pow(u.growth, levels[id])))


func upgrade_maxed(id: String) -> bool:
	return levels[id] >= int(data.bal.upgrades[id].get("max", 9999))


func buy_upgrade(id: String) -> bool:
	var cost := upgrade_cost(id)
	if phase != Phase.CAMP or bronze < cost or upgrade_maxed(id):
		return false
	bronze -= cost
	levels[id] += 1
	var u: Dictionary = data.bal.upgrades[id]
	# Les améliorations se multiplient avec les faveurs, sauf pour les javelots.
	_add_mod(u.mod if u.mod == "javelin_damage" else u.mod + "_upgrade", u.step)
	return true


func heal_cost() -> int:
	var missing := 0.0
	for i in BattleSim.FOE:
		if sim.alive[i]:
			missing += sim.max_hp[i] - sim.hp[i]
	return ceili(missing * float(data.bal.camp.heal_cost)) if missing > 1.0 else 0


func repair_cost() -> int:
	var missing := 0.0
	var top := sim.shield_max()
	for i in BattleSim.FOE:
		if sim.alive[i] and i != sim.king:
			missing += maxf(top - sim.shield[i], 0.0)
	return ceili(missing * float(data.bal.camp.repair_cost)) if missing > 1.0 else 0


## Soigne tout, ou au prorata du bronze disponible.
func heal_all() -> bool:
	var cost := heal_cost()
	if phase != Phase.CAMP or cost <= 0 or bronze < 1.0:
		return false
	var part := minf(bronze / cost, 1.0)
	for i in BattleSim.FOE:
		if sim.alive[i]:
			sim.hp[i] += (sim.max_hp[i] - sim.hp[i]) * part
	bronze = maxf(bronze - cost, 0.0)
	return true


func repair_all() -> bool:
	var cost := repair_cost()
	if phase != Phase.CAMP or cost <= 0 or bronze < 1.0:
		return false
	var part := minf(bronze / cost, 1.0)
	for i in BattleSim.FOE:
		if sim.alive[i]:
			sim.shield[i] += maxf(sim.shield_max() - sim.shield[i], 0.0) * part
	bronze = maxf(bronze - cost, 0.0)
	return true


func build_unlocked(kind: String) -> bool:
	return profile.is_unlocked("build", kind)


func can_build(kind: String) -> bool:
	return phase == Phase.CAMP and build_unlocked(kind) and sim.can_build(kind, wood, bronze)


## Un emplacement est libre s'il est dans le défilé et ne chevauche pas une autre construction.
func spot_free(kind: String, ax: float, ay: float) -> bool:
	var d: Dictionary = data.bal.builds[kind]
	if ax < 6.0 or ax > float(data.bal.field.length) - 12.0:
		return false
	var cy := clampf(ay, d.h * 0.5, float(data.bal.field.depth) - d.h * 0.5)
	for b in sim.builds:
		if absf(b.x - ax) < (b.w + d.w) * 0.5 - 0.05 and absf(b.y - cy) < (b.h + d.h) * 0.5 - 0.05:
			return false
	return true


func build(kind: String, ax: float, ay: float) -> bool:
	if not can_build(kind) or not spot_free(kind, ax, ay):
		return false
	var d: Dictionary = data.bal.builds[kind]
	wood -= d.wood
	bronze -= d.bronze
	sim.add_build(kind, ax, ay, 0.0)
	return true


## Prochaine vague : {type: nombre}.
func preview() -> Dictionary:
	return sim.compose(wave + 1)


# ------------------------------------------------------------------ Exploits

func _check_quests() -> void:
	for key: String in sim.stats:
		var now: float = sim.stats[key]
		var d: float = now - _totals_seen.get(key, 0.0)
		if d > 0.0:
			profile.totals[key] = profile.totals.get(key, 0.0) + d
			_totals_seen[key] = now
	for q: Dictionary in data.content.quests:
		if profile.done.has(q.id):
			continue
		if quest_value(q) >= float(q.value):
			profile.done[q.id] = true
			unlocked_now.append(q)
			new_unlocks.append(q)
			profile.save()


func quest_value(q: Dictionary) -> float:
	return profile.totals.get(q.stat, 0.0) if q.scope == "total" else sim.stats.get(q.stat, 0.0)
