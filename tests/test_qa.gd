## Contrôle qualité : chaque texte tient sa promesse chiffrée, la sauvegarde survit à tout, la pause arrête tout.
extends TestCase


func _boon(c: Campaign, id: String) -> void:
	c.phase = Campaign.Phase.BOON
	c.offer.assign([id])
	check(c.take_boon(id), "faveur prise : " + id)


func _upgrade(c: Campaign, id: String) -> void:
	c.phase = Campaign.Phase.CAMP
	c.bronze = 1e6
	check(c.buy_upgrade(id), "amélioration achetée : " + id)


## Ennemi immobile et presque increvable.
func _dummy(s: BattleSim, id: String, at: Vector2) -> int:
	var e := s.spawn(type_of(s, id), at.x, at.y)
	s.max_hp[e] = 1e5
	s.hp[e] = 1e5
	s.stun[e] = 1e6
	return e


## Dégâts de la troupe, roi absent, sur une rangée de mannequins.
func _troop_damage(prepare: Callable, seconds := 6.0) -> float:
	var c := new_run(5)
	prepare.call(c)
	var s := c.sim
	s._place(0, 5.0, 1.0)
	var dummies: Array[int] = []
	for k in 22:
		dummies.append(_dummy(s, "levy", Vector2(s.line_x + 1.5, 1.5 + k)))
	steps(s, BattleInput.new(), int(seconds * 30.0))
	var sum := 0.0
	for e in dummies:
		sum += 1e5 - s.hp[e]
	return sum


func test_upgrades_keep_their_word() -> void:
	var base := _troop_damage(func(_c: Campaign) -> void: pass)
	near(_troop_damage(func(c: Campaign) -> void: _upgrade(c, "spear")) / base, 1.18, 0.03, "Lances : +18 %")
	var c := new_run()
	_upgrade(c, "armor")
	near(c.sim.max_hp[5], data.bal.ally.hp * 1.15, 0.01, "Cuirasses : +15 % de vie")
	var king := c.sim.king_damage()
	_upgrade(c, "king")
	near(c.sim.king_damage() / king, 1.2, 0.001, "Arme du roi : +20 % de dégâts")
	near(c.sim.max_hp[0], data.bal.king.hp * 1.1, 0.01, "Arme du roi : +10 % de vie")
	var shield := c.sim.shield_max()
	_upgrade(c, "shield")
	near(c.sim.shield_max() / shield, 1.12, 0.001, "Boucliers : 12 % plus solides")


func test_boons_keep_their_word() -> void:
	var b: Dictionary = data.content.boons
	var base := _troop_damage(func(_c: Campaign) -> void: pass)
	near(_troop_damage(func(c: Campaign) -> void: _boon(c, "ares_edge")) / base, 1.0 + b.ares_edge.mods.ally_damage, 0.03, "Tranchant d'Arès")
	# Coups triples : hasard, donc mesure plus longue.
	near(_troop_damage(func(c: Campaign) -> void: _boon(c, "critical"), 40.0) / base * 6.0 / 40.0, 1.0 + 2.0 * b.critical.mods.crit, 0.07, "Œil d'Artémis")
	var c := new_run()
	_boon(c, "fury")
	c.sim._gain_fury(10.0)
	near(c.sim.fury, 10.0 * (1.0 + b.fury.mods.fury), 0.001, "Souffle de Phobos")
	_boon(c, "gravedigger")
	kill(c.sim, _dummy(c.sim, "levy", Vector2(50, 12)))
	near(c.sim.corpses, 1.0 + b.gravedigger.mods.corpses, 0.001, "Fossoyeur : corps")
	c.sim.add_build("wall", 40.0, 12.0, 0.0, true)
	near(c.sim.builds[0].hp, data.bal.builds.wall.hp * (1.0 + b.gravedigger.mods.wall_hp), 0.01, "Fossoyeur : murs")
	_boon(c, "echo")
	c.sim.fury = 100.0
	var far := c.sim.spawn(type_of(c.sim, "levy"), c.sim.x[0] + data.bal.warcry.radius * (1.0 + b.echo.mods.warcry_radius) - 0.5, 12.0)
	c.sim._warcry()
	near(c.sim.warcry_time, data.bal.warcry.duration + b.echo.mods.warcry_time, 0.001, "Écho : durée")
	check(c.sim.stun[far] > 0.0, "Écho : portée")
	_boon(c, "quiver")
	c.sim.start_wave(1)
	check(c.sim.volleys == int(data.bal.javelins.volleys) + 1, "Faisceau de frêne")


func test_king_falls_in_the_middle_of_anything() -> void:
	for what: String in ["wall", "block", "dash", "attack"]:
		var s := new_run().sim
		s.active = true
		s.corpses = 100.0
		var i := BattleInput.new()
		i.move = Vector2.RIGHT
		i.set(what, true)
		steps(s, i, 2)
		kill(s, s.king)
		steps(s, BattleInput.new(), 62)
		check(s.allies == 299 and s.king_down <= 0.0 and s.alive[s.king] == 1, "nouveau roi après une mort pendant : " + what)
		check(not s.king_block and s.king_dash <= 0.0, "le nouveau roi repart de zéro : " + what)


func test_same_seed_same_battle() -> void:
	var seen := {}
	for _k in 2:
		var c := new_run(12)
		var bot := Bot.new("good", 12)
		c.wave = 5
		c.start_wave()
		for _i in 600:
			c.step(bot.act(c))
		seen[hash([c.sim.x, c.sim.y, c.sim.hp, c.sim.stats])] = true
	check(seen.size() == 1, "même graine, même bataille")


func test_damaged_saves() -> void:
	var path := "user://qa_profile.json"
	for text: String in ["[]", "null", "{\"version\": 99, \"inconnu\": 1}", "{\"totals\": [1], \"done\": [\"q_wave3\"], \"best_score\": \"x\", \"settings\": {\"music\": \"fort\", \"weapon\": \"bow\"}}"]:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		var p := Profile.load_from(data, path)
		check(p.done.is_empty() and p.best_score == 0 and p.settings.weapon == "spear", "sauvegarde abîmée ignorée : " + text)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var lost := Profile.load_from(data, "/proc/absent/profile.json")
	lost.save()
	check(lost.runs == 0, "dossier non inscriptible : pas d'arrêt")


## Fermeture brutale en pleine partie : ni exploit, ni avancement des exploits « au total » perdu après une vague gagnée.
func test_progress_survives_a_crash() -> void:
	var path := "user://qa_crash.json"
	var c := Campaign.new(data, Profile.load_from(data, path), 1)
	c.start_wave()
	c.sim.add_stat("waves", 3.0)
	steps_of(c, 20)
	c.sim.add_stat("javelin_kills", 500.0)
	c.sim.spawn_queue.clear()
	for e in range(BattleSim.FOE, c.sim.foes_hi):
		c.sim.hurt(e, 1e6, 0.0, 0.0, -1)
	steps_of(c, 80)
	check(c.phase == Campaign.Phase.BOON, "vague gagnée")
	var again := Profile.load_from(data, path)
	check(again.done.has("q_wave3"), "exploit conservé")
	near(again.totals.get("javelin_kills", 0.0), 500.0, 0.1, "total des javelots conservé")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func steps_of(c: Campaign, n: int) -> void:
	for _i in n:
		c.step(BattleInput.new())


func test_pause_freezes_the_boon_choice() -> void:
	var main: Node = load("res://src/main.tscn").instantiate()
	main.save_path = ""
	main.window_path = ""
	main.seed_ = 3
	root.add_child(main)
	await process_frame
	main.set_process(false)
	main.start_run()
	main.campaign.sim.spawn_queue.clear()
	for _i in 120:
		main._process(DT)
	check(main.campaign.phase == Campaign.Phase.BOON and not main.boon.locked(), "choix ouvert")
	main.set_paused(true)
	var e := InputEventKey.new()
	e.physical_keycode = KEY_2
	e.keycode = KEY_2
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await process_frame
	check(main.campaign.phase == Campaign.Phase.BOON and main.campaign.boons.is_empty(), "en pause, la touche 2 ne prend pas de faveur")
	main.queue_free()
	await process_frame


func test_orders_near_edge_and_king_down() -> void:
	var s := new_run().sim
	s.active = true
	s.x[s.king] = 1.0
	var i := BattleInput.new()
	i.line_here = true
	s.step(i)
	var out := 0
	for a in BattleSim.FOE:
		if a != s.king and s.slot(a).x < 0.0:
			out += 1
	check(out == 0, "toute la troupe reste dans le défilé : %d dehors" % out)
	kill(s, s.king)
	s.step(i)
	check(has_event(s, BattleSim.Ev.DENIED), "roi à terre : l'ordre est refusé avec un message")


func test_dash_length() -> void:
	var s := new_run().sim
	s.active = true
	var from := s.x[s.king]
	var i := BattleInput.new()
	i.aim = Vector2.RIGHT
	i.dash = true
	s.step(i)
	steps(s, BattleInput.new(), 15)
	near(s.x[s.king] - from, data.bal.king.dash_distance, 0.1, "la percée fait la longueur annoncée")


func test_assault_does_not_pile_up() -> void:
	var c := new_run(3)
	c.wave = 4
	c.start_wave()
	var i := BattleInput.new()
	i.posture = "assault"
	var worst := 0.0
	for t in 450:
		c.step(i)
		if t % 50 == 0:
			var s := c.sim
			var tight := 0
			for a in BattleSim.FOE:
				for b in BattleSim.FOE:
					if a != b and s.alive[a] and s.alive[b] and Vector2((s.x[a] - s.x[b]) * 40.0, (s.y[a] - s.y[b]) * 26.0).length() < 12.0:
						tight += 1
						break
			worst = maxf(worst, tight / float(maxi(s.allies, 1)))
	check(worst < 0.6, "hommes empilés : %d %%" % int(worst * 100))
