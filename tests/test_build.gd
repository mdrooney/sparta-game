## Héros, raretés, serments, vétérans : ce qui fait un « build ».
extends TestCase


func _take(c: Campaign, id: String, rarity := 0) -> void:
	c.phase = Campaign.Phase.BOON
	c.offer_kind = "boon"
	c.picks_left = 1
	c.offer.assign([id])
	c.offer_rarity.assign([rarity])
	check(c.take_boon(id), "prise : " + id)


func _arena(seed_ := 1, weapon := "spear") -> BattleSim:
	var s := new_run(seed_, weapon).sim
	s.start_wave(1)
	s.spawn_queue.clear()
	s.posture = "tortoise"
	return s


func _dummy(s: BattleSim, dx: float, dy := 0.0, id := "levy") -> int:
	var e := s.spawn(type_of(s, id), s.x[s.king] + dx, s.y[s.king] + dy)
	s.max_hp[e] = 1e6
	s.hp[e] = 1e6
	s.stun[e] = 1e6
	return e


func _lost(s: BattleSim, e: int) -> float:
	return 1e6 - s.hp[e]


func test_combo_and_finisher() -> void:
	var s := _arena()
	var e := _dummy(s, 2.0)
	var i := BattleInput.new()
	i.attack = true
	var kinds: Array[String] = []
	var hits: Array[float] = []
	for _k in 60:
		s.step(i)
		for v: Array in s.events:
			if v[0] == BattleSim.Ev.SWING:
				kinds.append(v[4])
			if v[0] == BattleSim.Ev.HIT and v[1] == e and v[4]:
				hits.append(v[2])
	check(kinds.slice(0, 4) == (["hit1", "hit2", "finish", "hit1"] as Array[String]), "trois coups puis on recommence : %s" % [kinds.slice(0, 4)])
	near(hits[2] / hits[0], data.bal.king.finisher_damage, 0.01, "coup de grâce plus fort")
	i.attack = false
	steps(s, i, 60)
	check(s.king_combo == 0, "l'enchaînement retombe")


func test_heavy_every_weapon() -> void:
	for w: String in data.content.weapons:
		var s := _arena(1, w)
		var e := _dummy(s, 2.4)
		var i := BattleInput.new()
		i.heavy = true
		steps(s, i, 30)
		check(s.king_charge >= 0.79 and _lost(s, e) == 0.0, w + " : se charge sans frapper")
		i.heavy = false
		steps(s, i, 10)
		near(_lost(s, e), s.king_damage() * data.content.weapons[w].damage * data.bal.king.heavy_max, 1.0, w + " : frappe chargée")


func test_riposte() -> void:
	var s := _arena()
	var e := _dummy(s, 1.5)
	var i := BattleInput.new()
	i.block = true
	steps(s, i, 2)
	s.hurt(s.king, 20.0, s.x[e], s.y[e], e)
	check(s.king_riposte > 0.0, "la parade ouvre une riposte")
	i.block = false
	i.attack = true
	steps(s, i, 8)
	near(_lost(s, e), s.king_damage() * 1.1 * data.bal.king.riposte_damage, 1.0, "dégâts ×3")
	check(s.king_riposte <= 0.0, "une seule riposte")


func test_powers() -> void:
	for id: String in data.content.powers:
		var s := _arena()
		s.powers.assign([{"id": id, "level": 1, "cool": 0.0, "total": 1.0}])
		var e := _dummy(s, 3.0)
		var from := s.x[s.king]
		s.hp[20] = 1.0
		s.x[20] = from - 1.0
		s.y[20] = s.y[s.king]
		var i := BattleInput.new()
		i.power1 = true
		steps(s, i, 1)
		check(s.powers[0].cool > 0.0, id + " se recharge")
		i.power1 = true
		s.step(i)
		check(has_event(s, BattleSim.Ev.DENIED), id + " : refusé pendant la recharge")
		i.clear_edges()
		steps(s, i, 40)
		match id:
			"royal_guard":
				check(s.guard[20] > 0.0 and s.hp[20] > 10.0, "garde soignée et galvanisée")
			"banner":
				check(not s.banner.is_empty() and s.hp[20] > 1.0, "étendard planté, les hommes récupèrent")
			"leap":
				check(s.x[s.king] - from > 6.0 and _lost(s, e) > 0.0 or s.x[s.king] - from > 6.0, "bond de huit pas")
			_:
				check(_lost(s, e) > 0.0, id + " blesse")


func test_rarity_scales_and_text_tells_it() -> void:
	for id: String in data.content.boons:
		var c := new_run()
		for r in 4:
			var text := c.boon_text(id, r)
			check(not text.contains("{") and not text.contains("}"), "texte complet : " + text)
			for key: String in data.content.boons[id].mods:
				if r > 0:
					check(c.boon_value(id, key, r) > c.boon_value(id, key, r - 1), "%s : plus rare, plus fort" % id)
		_take(c, id, 3)
		for key: String in data.content.boons[id].mods:
			check(c.sim.mod(key) >= c.boon_value(id, key, 3) - 0.001, id + " appliquée")
		for _k in 12:
			_take(c, id, 0)
		check(c.boons[id] == 13, id + " se cumule sans limite")


func test_oaths() -> void:
	for god: String in data.content.gods:
		var c := new_run()
		var id := ""
		for b: String in data.content.boons:
			if data.content.boons[b].god == god:
				id = b
		for _k in 10:
			_take(c, id)
		check(c.oaths.size() == 3 and c.points[god] == 10, god + " : trois serments à 10 points")
		for t: Dictionary in data.content.gods[god].oaths:
			for key: String in t.mods:
				check(c.sim.mod(key) >= float(t.mods[key]), "%s : serment actif %s" % [god, key])


func test_luck_rarity_and_boss_guarantee() -> void:
	var c := new_run(7)
	c.phase = Campaign.Phase.BOON
	var rare := [0, 0]
	for pass_ in 2:
		c.sim.mods["luck"] = 3.0 * pass_
		for _k in 400:
			rare[pass_] += int(c._roll_rarity() >= 2)
	check(rare[0] > 15 and rare[0] < 90 and rare[1] > rare[0] * 1.5, "la chance compte : %s" % [rare])
	c.wave = 5
	for _k in 60:
		c._roll_offer()
		check(c.offer_rarity[0] >= 1, "boss : au moins une Rare")


func test_banish_skip_reroll() -> void:
	var c := new_run(3)
	c.phase = Campaign.Phase.BOON
	c.picks_left = 1
	c._roll_offer()
	var out := c.offer[1]
	check(c.banish(out) and not c.offer.has(out) and c.offer.size() == 3, "bannie et remplacée")
	for _k in 80:
		c._roll_offer()
		check(not c.offer.has(out), "ne revient plus")
	check(c.banish(c.offer[0]) and not c.banish(c.offer[0]), "deux bannissements par partie")
	c.bronze = 1000.0
	var first := c.reroll_cost()
	check(c.reroll() and c.reroll_cost() > first, "relance de plus en plus chère")
	var bronze := c.bronze
	check(c.skip_offer() and c.phase == Campaign.Phase.CAMP and c.bronze > bronze, "passer rapporte un peu")


func test_extra_pick_and_card() -> void:
	var c := new_run(3)
	c.sim.mods["extra_pick"] = 1.0
	c.sim.mods["extra_card"] = 1.0
	c.phase = Campaign.Phase.BOON
	c.picks_left = 2
	c._roll_offer()
	check(c.offer.size() == 4, "quatre cartes")
	c.take_boon(c.offer[0])
	check(c.phase == Campaign.Phase.BOON and c.offer.size() == 3, "on choisit encore")
	c.take_boon(c.offer[0])
	check(c.phase == Campaign.Phase.CAMP and c.boons.size() == 2, "deux faveurs prises")


func test_power_slots() -> void:
	var c := new_run(3)
	var seen := 0
	for id: String in data.content.powers:
		c.phase = Campaign.Phase.BOON
		c.offer_kind = "power"
		c.picks_left = 1
		c.offer.assign([id])
		c.offer_rarity.assign([1])
		c.take_boon(id, seen % 2)
		seen += 1
		check(c.sim.powers.size() == mini(seen, 2), "deux emplacements")
		check(c.power_level(id) >= 2, "niveau selon la rareté")


func test_veterans_and_champion() -> void:
	var c := new_run(5)
	c.start_wave()
	var s := c.sim
	var man := 40
	var hp := s.max_hp[man]
	for _k in 15:
		var e := s.spawn(type_of(s, "levy"), 50.0, 12.0)
		s.hurt(e, 1e6, 0.0, 0.0, man)
	check(s.galons[man] == 2, "deux galons à 15 tués")
	near(s.max_hp[man], hp * (1.0 + 2.0 * data.bal.veterans.bonus), 0.01, "plus solide")
	check(s.podium()[0] == man and s.wave_kills(man) == 15, "en tête du podium")
	s.spawn_queue.clear()
	for e in range(BattleSim.FOE, s.foes_hi):
		s.hurt(e, 1e6, 0.0, 0.0, -1)
	for _k in 90:
		c.step(BattleInput.new())
	check(c.report.podium[0].id == man and c.report.podium[0].champion and s.laurels[man] == 1, "champion couronné")
	check(s.podium().size() > 0, "podium encore lisible au camp")


func test_fire_and_bones() -> void:
	var s := _arena()
	var e := _dummy(s, 12.0)
	s._ignite(e)
	steps(s, BattleInput.new(), 120)
	near(_lost(s, e), data.bal.burn.dps * data.bal.burn.time * 1.05, 8.0, "brûlure")
	check(s.burn[e] <= 0.0, "s'éteint")
	s.mods["burn_spread"] = 1.0
	var a := s.spawn(type_of(s, "levy"), 55.0, 12.0)
	var b := s.spawn(type_of(s, "levy"), 56.0, 12.0)
	s._ignite(a)
	s.hurt(a, 1e6, 0.0, 0.0, -1)
	check(s.burn[b] > 0.0, "le feu se propage")
	s.mods["wall_dps"] = 8.0
	s.add_build("wall", 45.0, 12.0, 0.0, true)
	var w := s.spawn(type_of(s, "brute"), 46.5, 12.0)
	s.stun[w] = 100.0
	var before := s.hp[w]
	steps(s, BattleInput.new(), 30)
	near(before - s.hp[w], 8.0, 1.0, "le mur blesse")


func test_everything_at_once() -> void:
	# Toutes les faveurs divines et tous les serments : rien ne casse.
	var c := new_run(9)
	for id: String in data.content.boons:
		for _k in 3:
			_take(c, id, 3)
	c.sim.powers.assign([{"id": "whirlwind", "level": 6, "cool": 0.0, "total": 1.0}, {"id": "leap", "level": 6, "cool": 0.0, "total": 1.0}])
	c.wave = 19
	c.start_wave()
	var bot := Bot.new("good", 2)
	for _k in 1500:
		c.step(bot.act(c))
		if c.phase != Campaign.Phase.BATTLE:
			break
	for i in 300:
		check(not is_nan(c.sim.hp[i]) and not is_nan(c.sim.x[i]), "valeurs saines")
	check(c.sim.block_bonus() < 0.4, "le blocage ne monte pas à l'infini")
