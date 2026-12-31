extends TestCase


func test_start_and_uniqueness() -> void:
	var s := new_run().sim
	check(s.allies == 300, "300 au départ")
	var seen := {}
	for r in s.rows:
		for i in r:
			seen[i] = true
	check(seen.size() == 299 and not seen.has(s.king), "299 en formation, plus le roi")


func test_king_succession() -> void:
	var s := new_run().sim
	var old := s.king
	kill(s, old)
	steps(s, BattleInput.new(), 45)
	check(s.king == old, "pas de successeur avant 2 s")
	steps(s, BattleInput.new(), 20)
	check(s.king != old and s.alive[s.king] == 1, "un survivant devient roi")
	check(s.allies == 299, "un homme de moins")
	for r in s.rows:
		check(not r.has(s.king), "le roi quitte la formation")
	check(s.hp[s.king] > 200.0, "le nouveau roi a la vie d'un roi")


func test_run_ends_only_at_zero() -> void:
	var c := new_run()
	c.start_wave()
	var s := c.sim
	for i in range(0, 299):
		kill(s, i)
	c.step(BattleInput.new())
	check(s.allies == 1 and c.phase != Campaign.Phase.OVER, "un seul survivant : on continue")
	for _i in 70:
		c.step(BattleInput.new())
	check(s.king == 299, "le dernier homme est roi")
	kill(s, 299)
	c.step(BattleInput.new())
	check(c.phase == Campaign.Phase.OVER, "zéro survivant : terminé")
	check(s.fallen.size() == 300, "la stèle compte 300 noms")


func test_dead_never_return() -> void:
	var c := new_run(3)
	var bot := Bot.new("average", 3)
	var last := 300
	var t := 0
	while c.wave < 5 and t < 20000 and c.phase != Campaign.Phase.OVER:
		t += 1
		if c.phase == Campaign.Phase.BATTLE:
			c.step(bot.act(c))
		else:
			bot.camp(c)
		check(c.sim.allies <= last, "le compte ne remonte jamais")
		last = c.sim.allies
	var n := 0
	for i in 300:
		n += c.sim.alive[i]
	check(n == c.sim.allies, "compteur exact")


func test_rows_refill() -> void:
	var s := new_run().sim
	var front := s.rows[10][0]
	var second := s.rows[10][1]
	kill(s, front)
	check(s.rows[10][0] == second and s.rank[second] == 0, "l'homme de derrière avance")
	for i in range(1, 260):
		if s.alive[i] and i != s.king:
			kill(s, i)
	steps(s, BattleInput.new(), 60)
	var used := 0
	for r in s.rows:
		if not r.is_empty():
			used += 1
	check(used <= 21 and used >= 15, "la ligne se resserre : %d files" % used)


func _arrows(posture: String) -> int:
	var s := new_run(5).sim
	s.start_wave(6)
	s.spawn_queue.clear()
	s.posture = posture
	for k in 60:
		s.spawn(type_of(s, "archer"), 40.0 + k % 4, 1.0 + (k % 22))
	for i in range(300, 360):
		s.hp[i] = 1e6
	var input := BattleInput.new()
	for _i in 1500:
		s.step(input)
		for i in range(300, 360):
			s.x[i] = maxf(s.x[i], 38.0)
			s.ammo[i] = 9
	return 300 - s.allies


func test_tortoise_beats_arrows() -> void:
	var a := _arrows("assault")
	var t := _arrows("tortoise")
	check(a >= 6 and t * 3 <= a, "tortue %d pertes, assaut %d" % [t, a])


func test_parry_stuns() -> void:
	var s := new_run().sim
	s.start_wave(1)
	s.spawn_queue.clear()
	var e := s.spawn(type_of(s, "elephant"), s.x[s.king] + 3.0, s.y[s.king])
	var input := BattleInput.new()
	input.aim = Vector2.RIGHT
	input.block = true
	steps(s, input, 2)
	var hp := s.hp[s.king]
	s.hurt(s.king, 50.0, s.x[e], s.y[e], e, "blast")
	check(s.hp[s.king] == hp and s.stun[e] > 2.0, "parade : aucun dégât, boss étourdi")
	check(s.stats.get("boss_parries", 0) == 1.0, "comptée")
	steps(s, input, 20)
	s.hurt(s.king, 50.0, s.x[s.king] + 1.0, s.y[s.king], -1)
	near(hp - s.hp[s.king], 50.0 * 0.15, 1.5, "bouclier levé tôt : 85 % de réduction")


func test_battle_wall() -> void:
	var c := new_run()
	c.start_wave()
	var s := c.sim
	var input := BattleInput.new()
	input.wall = true
	c.step(input)
	check(has_event(s, BattleSim.Ev.DENIED) and s.builds.is_empty(), "refusé sans corps")
	s.corpses = 35
	input.wall = true
	c.step(input)
	input.clear_edges()
	check(s.builds.size() == 1 and is_equal_approx(s.corpses, 5.0), "30 corps consommés")
	for _i in 80:
		c.step(input)
	check(s.builds[0].building <= 0.0, "dressé en 2,5 s")


func test_wall_blocks() -> void:
	var s := new_run().sim
	s.start_wave(1)
	s.spawn_queue.clear()
	for y in [4.0, 12.0, 20.0]:
		s.add_build("wall", 40.0, y, 0.0, true)
	var e := s.spawn(type_of(s, "levy"), 46.0, 12.0)
	steps(s, BattleInput.new(), 300)
	check(s.alive[e] == 1 and s.x[e] > 40.0, "bloqué par le mur")
	check(s.builds[1].hp < s.builds[1].max_hp, "il l'attaque")


func test_boss_tramples_wall() -> void:
	for id: String in ["elephant", "cyclops", "godking"]:
		var s := new_run().sim
		s.start_wave(5)
		s.spawn_queue.clear()
		s.add_build("wall", 44.0, 12.0, 0.0, true)
		s.spawn(type_of(s, id), 47.0, 12.0)
		for _i in 600:
			s.step(BattleInput.new())
			if s.builds.is_empty():
				break
		check(s.builds.is_empty(), id + " piétine le mur")


func test_foe_behind_wall_turns_back() -> void:
	var s := new_run().sim
	var o := s._obstacles(_foe_by_wall(s), 0, 60.0)
	check(o.x > 0.0, "il peut repartir vers la droite")
	o = s._obstacles(s.FOE, 0, 0.0)
	check(o.x < 0.0, "arrêté vers la gauche")


func _foe_by_wall(s: BattleSim) -> int:
	s.start_wave(1)
	s.spawn_queue.clear()
	s.add_build("wall", 40.0, 12.0, 0.0, true)
	return s.spawn(type_of(s, "levy"), 41.2, 12.0)


func test_parried_charge_keeps_others() -> void:
	var s := new_run().sim
	s.start_wave(9)
	s.spawn_queue.clear()
	var other := s.spawn(type_of(s, "minotaur"), 60.0, 3.0)
	var e := s.spawn(type_of(s, "minotaur"), s.x[s.king] + 1.5, s.y[s.king])
	var base := {"dir": Vector2.LEFT, "left": 13.0, "r": 1.4, "push": 1.0, "damage": 30.0}
	for i: int in [e, other]:
		s.charges.append(base.merged({"i": i, "uid": s._uid[i], "hit": {}}))
	var input := BattleInput.new()
	input.aim = Vector2.RIGHT
	input.block = true
	s.step(input)
	check(s.stun[e] > 0.0, "charge parée")
	check(s.charges.size() == 1 and s.charges[0].i == other, "l'autre charge continue")


func test_charge_stopped_by_stakes() -> void:
	var s := new_run().sim
	s.start_wave(9)
	s.spawn_queue.clear()
	s.add_build("stakes", 33.0, 12.0, 0.0, true)
	var e := s.spawn(type_of(s, "minotaur"), 36.5, 12.0)
	s.cool[e] = 0.0
	var lost := false
	for _i in 200:
		s.step(BattleInput.new())
		if s.stun[e] > 0.0:
			lost = true
			break
	check(lost and s.x[e] > 32.0, "les pieux brisent la charge")


func test_every_enemy_and_boss_runs() -> void:
	for id: String in data.bal.enemies:
		var s := new_run(2).sim
		s.start_wave(10)
		s.spawn_queue.clear()
		s.spawn(type_of(s, id), 40.0, 12.0)
		steps(s, BattleInput.new(), 500)
		for i in 300:
			if is_nan(s.x[i]) or is_nan(s.hp[i]):
				check(false, id + " : NaN")
				break
		check(true, id)


func test_every_weapon_hits() -> void:
	for w: String in data.content.weapons:
		var s := new_run(2, w).sim
		s.start_wave(1)
		s.spawn_queue.clear()
		s.posture = "tortoise"
		var e := s.spawn(type_of(s, "brute"), s.x[s.king] + 2.4, s.y[s.king])
		var input := BattleInput.new()
		input.aim = Vector2.RIGHT
		input.attack = true
		steps(s, input, 30)
		check(s.hp[e] < s.max_hp[e], w + " touche")


func test_performance() -> void:
	var s := new_run(1).sim
	s.start_wave(12)
	s.spawn_queue.clear()
	for k in 420:
		s.spawn(type_of(s, ["levy", "mask", "archer", "hound"][k % 4]), 30.0 + (k / 22) * 0.9, 1.0 + (k % 22))
	for i in range(300, 720):
		s.hp[i] = 1e6
	var t := Time.get_ticks_usec()
	steps(s, BattleInput.new(), 90)
	var ms := (Time.get_ticks_usec() - t) / 90000.0
	print("    pas moyen à 300 + 420 : %.2f ms" % ms)
	check(ms < 10.0, "moins de 10 ms : %.2f" % ms)
