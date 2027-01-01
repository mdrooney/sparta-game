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
var boon_totals := {}             ## faveur → valeurs cumulées par modificateur
var points := {}                  ## dieu → points
var oaths: Array[Dictionary] = [] ## serments actifs : {god, tier (0..2)}
var new_oaths: Array[Dictionary] = [] ## file à annoncer ; l'interface la vide
var banned := {}                  ## faveurs bannies pour la partie
var banishes := 0
var offer: Array[String] = []     ## identifiants proposés (faveurs ou pouvoirs)
var offer_rarity: Array[int] = [] ## rareté de chaque carte, 0..3
var offer_kind := "boon"          ## "boon" ou "power"
var picks_left := 0               ## choix restants après celui-ci, pouvoir compris
var rerolls := 0                  ## relances depuis le début du choix
## Par vague terminée ou perdue : {wave, kills, losses, time}
var history: Array[Dictionary] = []
## Bilan du retour au camp : {wave, losses, kills, wood, healed, repaired, interest, king_kills,
##   podium: [{id, kills, total, veteran, alive, champion}]}
var report := {}
var unlocked_now: Array[Dictionary] = [] ## exploits réalisés pendant cette partie
var new_unlocks: Array[Dictionary] = []  ## file à annoncer ; l'interface la vide

var _bronze_seen := 0.0
var _kills_before := 0.0
var _king_kills_before := 0.0
var _totals_seen := {}
var _finished := false


func _init(data_: GameData, profile_: Profile, seed_: int, weapon := "spear") -> void:
	data = data_
	profile = profile_
	sim = BattleSim.new(data, seed_)
	sim.weapon = weapon
	wood = data.bal.camp.wood_base
	banishes = data.bal.camp.banishes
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
	_king_kills_before = sim.stats.get("king_kills", 0.0)
	_raise_free_walls(int(sim.mod("free_walls_each")) + (int(sim.mod("free_walls")) if sim.is_boss_wave(wave) else 0))
	sim.start_wave(wave)
	phase = Phase.BATTLE


## Murs offerts, rangée par rangée devant la ligne.
func _raise_free_walls(n: int) -> void:
	for row in range(1, 20):
		for y: float in [4.0, 20.0, 12.0]:
			if n > 0 and spot_free("wall", sim.line_x + 3.0 * row, y):
				sim.add_build("wall", sim.line_x + 3.0 * row, y, 0.0, true)
				n -= 1
	# Plus de place : les corps prévus restent disponibles.
	sim.corpses += n * float(data.bal.builds.wall.corpses)


func _win_wave() -> void:
	sim.add_stat("waves")
	if wave >= 2 and sim.wave_losses == 0:
		sim.add_stat("perfect_waves")
	var c: Dictionary = data.bal.camp
	var kills: float = sim.stats.get("kills", 0.0) - _kills_before
	_log_wave()
	var champions := _crown_champion()
	sim.end_wave()
	var wood_gain: float = c.wood_base + c.wood_per_wave * wave
	wood += wood_gain
	var heal: float = minf(c.free_heal + sim.soft("free_heal"), 1.0)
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
	var interest: float = minf(bronze * sim.mod("interest"), sim.mod("interest_cap"))
	bronze += interest
	report = {"podium": champions, "king_kills": int(sim.stats.get("king_kills", 0.0) - _king_kills_before), "interest": interest, "wave": wave, "losses": sim.wave_losses, "kills": int(kills), "wood": wood_gain, "healed": healed, "repaired": repaired}
	_check_quests()
	profile.save() # une fermeture brutale ne perd que la vague en cours
	picks_left = 1 + int(sim.mod("extra_pick"))
	offer_kind = "boon"
	if _is_power_wave(wave):
		offer_kind = "power"
		picks_left += 1
	rerolls = 0
	_next_offer()


func _is_power_wave(n: int) -> bool:
	var first: Array = data.bal.camp.power_waves
	return first.has(float(n)) or (n > int(first[-1]) and (n - int(first[-1])) % int(data.bal.camp.power_every) == 0)


## Podium de la vague ; le meilleur survivant reçoit une couronne.
func _crown_champion() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var champion := -1
	for i in sim.podium():
		if champion < 0 and sim.alive[i]:
			champion = i
			sim.crown_champion(i)
			sim.add_stat("champions")
		out.append({"id": i, "kills": sim.wave_kills(i), "total": sim.kills[i], "veteran": sim.veteran(i), "alive": sim.alive[i] == 1, "champion": i == champion})
	return out


## Homme qui a le plus tué dans la partie, rois exclus : eux ont leur propre ligne.
func best_soldier() -> int:
	var best := -1
	for i in BattleSim.FOE:
		if not sim.throne.has(i) and (best < 0 or sim.kills[i] > sim.kills[best]):
			best = i
	return best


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
		if profile.is_unlocked("boon", id) and not banned.has(id):
			out.append(id)
	return out


func luck() -> float:
	var l: Dictionary = data.bal.luck
	return sim.mod("luck") + float(l.per_wave) * wave + (float(l.perfect) if int(report.get("losses", 1)) == 0 else 0.0)


## Rareté au hasard ; la chance gonfle surtout les plus hautes.
func _roll_rarity(at_least := 0) -> int:
	var w: PackedFloat32Array = []
	var sum := 0.0
	for k in data.content.rarities.size():
		var v: float = data.content.rarities[k].weight * (1.0 + luck() * k) if k >= at_least else 0.0
		w.append(v)
		sum += v
	var r := sim.rng.randf() * sum
	for k in w.size():
		r -= w[k]
		if r < 0.0 and w[k] > 0.0:
			return k
	return at_least


func _roll_offer() -> void:
	offer.clear()
	offer_rarity.clear()
	if offer_kind == "power":
		_roll_powers()
		return
	var pool := _boon_pool()
	var n := 3 + int(sim.mod("extra_card"))
	while offer.size() < n and not pool.is_empty():
		# Un dieu déjà servi se représente un peu plus souvent.
		var sum := 0.0
		for id in pool:
			sum += _devotion(id)
		var r := sim.rng.randf() * sum
		var at := pool.size() - 1
		for k in pool.size():
			r -= _devotion(pool[k])
			if r < 0.0:
				at = k
				break
		offer.append(pool[at])
		offer_rarity.append(_roll_rarity(1 if offer.size() == 1 and sim.is_boss_wave(wave) else 0))
		pool.remove_at(at)


func _devotion(id: String) -> float:
	return 1.0 + float(data.bal.luck.devotion) * minf(points.get(data.content.boons[id].god, 0), 6.0) / 3.0


## Un pouvoir neuf tant qu'un emplacement est libre ; ensuite, améliorer l'un des deux ou en échanger un.
func _roll_powers() -> void:
	var fresh: Array[String] = []
	for id: String in data.content.powers:
		if profile.is_unlocked("power", id) and power_level(id) == 0:
			fresh.append(id)
	if sim.powers.size() >= 2:
		for p in sim.powers:
			offer.append(p.id)
	while offer.size() < 3 and not fresh.is_empty():
		offer.append(fresh.pop_at(sim.rng.randi_range(0, fresh.size() - 1)))
	for _id in offer:
		offer_rarity.append(_roll_rarity())


func power_level(id: String) -> int:
	for p in sim.powers:
		if p.id == id:
			return p.level
	return 0


func reroll_cost() -> int:
	return int(round(data.bal.camp.reroll_cost * pow(data.bal.camp.reroll_growth, rerolls)))


func reroll() -> bool:
	if phase != Phase.BOON or bronze < reroll_cost():
		return false
	bronze -= reroll_cost()
	rerolls += 1
	_roll_offer()
	return true


## Une faveur bannie ne reviendra plus de la partie ; une autre prend sa place.
func banish(id: String) -> bool:
	var at := offer.find(id)
	if phase != Phase.BOON or offer_kind != "boon" or at < 0 or banishes <= 0:
		return false
	var pool := _boon_pool().filter(func(b: String) -> bool: return not offer.has(b))
	if pool.is_empty():
		return false
	banishes -= 1
	banned[id] = true
	offer[at] = pool[sim.rng.randi_range(0, pool.size() - 1)]
	offer_rarity[at] = _roll_rarity()
	return true


## Ne rien prendre : un peu de bronze à la place. Un second choix dû reste dû.
func skip_offer() -> bool:
	if phase != Phase.BOON:
		return false
	bronze += data.bal.camp.skip_bronze
	_picked(-1)
	return true


## Prend une carte (faveur ou pouvoir). Avec deux pouvoirs, un nouveau remplace l'emplacement `slot`.
func take_boon(id: String, slot := 0) -> bool:
	var at := offer.find(id)
	if phase != Phase.BOON or at < 0:
		return false
	var rarity := offer_rarity[at] if at < offer_rarity.size() else 0
	if offer_kind == "power":
		_take_power(id, int(data.content.rarities[rarity].levels), slot)
	else:
		var b: Dictionary = data.content.boons[id]
		boons[id] = int(boons.get(id, 0)) + 1
		var sums: Dictionary = boon_totals.get_or_add(id, {})
		for key: String in b.mods:
			var v := boon_value(id, key, rarity)
			sums[key] = sums.get(key, 0.0) + v
			_add_mod(key, v)
		if rarity == 3:
			sim.add_stat("divine_boons")
		_add_points(b.god, int(data.content.rarities[rarity].points))
	_picked(at)
	return true


func _take_power(id: String, levels_: int, slot: int) -> void:
	for p in sim.powers:
		if p.id == id:
			p.level += levels_
			return
	var fresh := {"id": id, "level": levels_, "cool": 0.0, "total": 1.0}
	if sim.powers.size() < 2:
		sim.powers.append(fresh)
	else:
		# L'échange garde la moitié des niveaux de l'ancien.
		fresh.level += sim.powers[clampi(slot, 0, 1)].level / 2
		sim.powers[clampi(slot, 0, 1)] = fresh


func _picked(at: int) -> void:
	var was_power := offer_kind == "power"
	offer_kind = "boon"
	picks_left -= 1
	if picks_left > 0 and not was_power and at >= 0:
		# Deuxième faveur : on choisit parmi les cartes restantes.
		offer.remove_at(at)
		if at < offer_rarity.size():
			offer_rarity.remove_at(at)
		if not offer.is_empty():
			return
	if picks_left > 0:
		_next_offer()
		return
	offer.clear()
	offer_rarity.clear()
	phase = Phase.CAMP


func _next_offer() -> void:
	phase = Phase.BOON
	_roll_offer()
	if offer.is_empty():
		_picked(-1)


func _add_points(god: String, n: int) -> void:
	var before := int(points.get(god, 0))
	points[god] = before + n
	var tiers: Array = data.content.gods[god].oaths
	for t in tiers.size():
		if before < int(tiers[t].at) and points[god] >= int(tiers[t].at):
			for key: String in tiers[t].mods:
				_add_mod(key, tiers[t].mods[key])
			var o := {"god": god, "tier": t}
			oaths.append(o)
			new_oaths.append(o)
			sim.add_stat("oaths")
			if t == tiers.size() - 1:
				sim.add_stat("grand_oaths")


## Valeur d'un effet à une rareté donnée.
func boon_value(id: String, key: String, rarity: int) -> float:
	var v: Variant = data.content.boons[id].mods[key]
	return float(v[rarity]) if v is Array else float(v) * float(data.content.rarities[rarity].mul)


## Ce que la carte ajoute vraiment, rendement décroissant compris.
func boon_gain(id: String, key: String, rarity: int) -> float:
	var have := sim.mod(key)
	return BattleSim.curved(key, have + boon_value(id, key, rarity)) - BattleSim.curved(key, have)


## Texte de la carte, chiffres compris.
func boon_text(id: String, rarity: int) -> String:
	return _fill(id, func(key: String) -> float: return boon_gain(id, key, rarity))


## Texte du cumul actuel.
func boon_total_text(id: String) -> String:
	var sums: Dictionary = boon_totals.get(id, {})
	return _fill(id, func(key: String) -> float: return BattleSim.curved(key, sums.get(key, 0.0)))


func _fill(id: String, value: Callable) -> String:
	var out: String = data.content.boons[id].desc
	for key: String in data.content.boons[id].mods:
		var v: float = value.call(key)
		out = out.replace("{%s%%}" % key, _number(v * 100.0) + " %").replace("{%s}" % key, _number(v))
	return out


static func _number(v: float) -> String:
	var s := "%.2f" % v if absf(v) < 1.0 else "%.1f" % v if absf(v) < 10.0 else "%.0f" % v
	if s.contains("."):
		s = s.rstrip("0").trim_suffix(".")
	return s.replace(".", ",")


func _add_mod(key: String, value: float) -> void:
	var old_shield := sim.shield_max()
	sim.mods[key] = sim.mod(key) + value
	if key == "ally_hp" or key == "ally_hp_upgrade" or key == "king_damage_upgrade":
		_refresh_hp()
	if key == "shield_hp" or key == "ally_block_upgrade":
		for i in BattleSim.FOE:
			if sim.alive[i]:
				sim.shield[i] += sim.shield_max() - old_shield


## Un maximum relevé donne la vie correspondante aux vivants.
func _refresh_hp() -> void:
	for i in BattleSim.FOE:
		if sim.alive[i]:
			var top := sim._king_max_hp() if i == sim.king else sim.ally_max_hp(i)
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
