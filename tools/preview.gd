## Captures du monde seul, joué par le bot, et mesure du coût de rendu.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy -s tools/preview.gd -- <dossier> [nom ...]
extends SceneTree

const DT := BattleSim.DT

var world: WorldView
var data: GameData
var c: Campaign
var bot: Bot
var out := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	root.size = Vector2i(1920, 1080)
	data = GameData.load_files()
	world = WorldView.new()
	root.add_child(world)
	var wanted := args.slice(1)
	for shot: String in ["vague1", "phalange", "melee", "tortue", "assaut", "roi", "coups", "charges", "jauge", "pouvoirs", "brulures", "ruee", "parade", "cri", "lueurs", "bestiaire", "murs", "zones", "elephant", "cyclope", "roidieu", "camp", "perf"]:
		if wanted.is_empty() or wanted.has(shot):
			print("— ", shot)
			seed(3)
			await call("_shot_" + shot)
	quit()


func _new(wave: int, weapon := "spear", style := "good", seed_ := 4) -> void:
	c = Campaign.new(data, Profile.load_from(data, ""), seed_, weapon)
	bot = Bot.new(style, seed_)
	world.focus_x = -1.0
	world.set_ghost("", Vector2.ZERO, false)
	world.setup(data, c)
	if wave > 0:
		c.wave = wave - 1
		c.phase = Campaign.Phase.CAMP
		c.start_wave()


## Joue sans image, mais en transmettant les événements et le temps au rendu.
func _play(seconds: float, tweak := Callable()) -> void:
	for _i in int(seconds / DT):
		var input := bot.act(c)
		if tweak.is_valid():
			tweak.call(input)
		c.step(input)
		world.on_events(c.sim.events)
		world.render(1.0, DT)
		if c.phase == Campaign.Phase.OVER:
			return


func _save(name: String) -> void:
	world.render(0.5, 0.001)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))


func _hold(posture: String) -> Callable:
	return func(i: BattleInput) -> void:
		i.posture = posture
		i.line_here = false


func _fill(ids: Dictionary, x0: float, x1: float) -> void:
	for id: String in ids:
		for _k in int(ids[id]):
			c.sim.spawn(c.sim.enemy_ids.find(id), c.sim.rng.randf_range(x0, x1), c.sim.rng.randf_range(1.0, 23.0))


func _shot_vague1() -> void:
	_new(1)
	_play(11.0)
	await _save("vague1")


func _shot_phalange() -> void:
	_new(3)
	_play(15.0, _hold("phalanx"))
	await _save("phalange")


func _shot_melee() -> void:
	_new(9)
	_fill({"levy": 190, "mask": 40, "hound": 20, "brute": 5, "archer": 30}, 34.0, 56.0)
	_play(9.0, _hold("phalanx"))
	await _save("melee")


func _shot_tortue() -> void:
	_new(4)
	c.sim.spawn_queue.clear()
	_fill({"archer": 70}, 42.0, 50.0)
	_play(3.4, _hold("tortoise"))
	await _save("tortue")


func _shot_assaut() -> void:
	_new(5, "sword")
	c.sim.spawn_queue.clear()
	_fill({"levy": 150, "mask": 20}, 34.0, 50.0)
	_play(4.0, _hold("assault"))
	await _save("assaut")


func _shot_roi() -> void:
	for w: String in ["spear", "sword", "club", "disc", "bow"]:
		_new(5, w)
		c.sim.spawn_queue.clear()
		_fill({"levy": 110, "brute": 2}, 32.0, 42.0)
		_play(3.0)
		# Attendre un coup, puis avancer juste assez pour le voir.
		for _k in 60:
			_play(DT)
			if c.sim.king_wind > 0.0:
				_play(float(data.content.weapons[w].windup) + 0.07)
				break
		await _save("roi_" + w)


## Le roi seul face à une foule calme : on lui dicte ses gestes, puis on photographie l'instant voulu.
func _duel(weapon: String) -> void:
	_new(5, weapon)
	c.sim.spawn_queue.clear()
	_fill({"levy": 90, "brute": 2}, 30.5, 42.0)
	for i in range(BattleSim.FOE, c.sim.foes_hi):
		c.sim.hp[i] = 400.0
		c.sim.max_hp[i] = 400.0
	c.sim.max_hp[c.sim.king] = 9000.0
	c.sim.hp[c.sim.king] = 9000.0
	for _k in 6:
		_king({})


func _king(keys: Dictionary) -> void:
	var i := BattleInput.new()
	i.aim = Vector2(1.0, 0.1)
	for k: String in keys:
		i.set(k, keys[k])
	c.step(i)
	world.on_events(c.sim.events)
	world.render(1.0, DT)


## Joue jusqu'à l'événement voulu, puis quelques images de plus.
func _until(keys: Dictionary, test: Callable, more := 2) -> void:
	for _k in 90:
		_king(keys)
		if c.sim.events.any(test):
			break
	for _k in more:
		_king({})


func _shot_coups() -> void:
	for w: String in ["spear", "sword", "club"]:
		for kind: String in ["hit1", "hit2", "finish", "riposte"]:
			_duel(w)
			if kind == "riposte":
				c.sim.king_riposte = 1.0
			_until({"attack": true}, func(e: Array) -> bool: return e[0] == BattleSim.Ev.SWING and e[4] == kind, int(float(data.content.weapons[w].windup) / DT) + 2)
			await _save("coup_%s_%s" % [w, kind])


func _shot_charges() -> void:
	for w: String in ["spear", "sword", "club", "disc", "bow"]:
		_duel(w)
		for _k in 30:
			_king({"heavy": true})
		_until({}, func(e: Array) -> bool: return e[0] == BattleSim.Ev.SWING and e[4] == "heavy", 4)
		await _save("charge_" + w)


func _shot_jauge() -> void:
	_duel("spear")
	for _k in 13:
		_king({"heavy": true})
	await _save("jauge_moitie")
	for _k in 14:
		_king({"heavy": true})
	await _save("jauge_pleine")


func _shot_pouvoirs() -> void:
	for id: String in data.content.powers:
		_duel("spear")
		c.sim.powers.append({"id": id, "level": 2, "cool": 0.0, "total": 1.0})
		_king({"power1": true})
		for _k in {"leap": 5, "whirlwind": 12, "royal_guard": 12, "banner": 20, "shield_bash": 5}.get(id, 2):
			_king({})
		await _save("pouvoir_" + id)
		if id == "leap":
			_until({}, func(e: Array) -> bool: return e[0] == BattleSim.Ev.BLAST, 2)
			await _save("pouvoir_leap_chute")


func _shot_brulures() -> void:
	_duel("spear")
	for i in range(BattleSim.FOE, c.sim.foes_hi):
		if i % 3 == 0:
			c.sim.burn[i] = 4.0
			world.on_events([[BattleSim.Ev.IGNITE, i]])
	for _k in 12:
		_king({})
	await _save("brulures")


func _shot_ruee() -> void:
	_new(5)
	c.sim.spawn_queue.clear()
	_fill({"levy": 60}, 33.0, 40.0)
	_play(1.0)
	_play(DT, func(i: BattleInput) -> void:
		i.dash = true
		i.move = Vector2(1.0, 0.3))
	_play(0.17, func(i: BattleInput) -> void: i.move = Vector2(1.0, 0.3))
	await _save("ruee")


func _shot_parade() -> void:
	_new(7)
	c.sim.spawn_queue.clear()
	_fill({"brute": 3, "levy": 60}, 31.0, 36.0)
	_play(2.0)
	var s := c.sim
	s.king_block = true
	s.king_block_time = 0.05
	s.king_aim = Vector2.RIGHT
	var foe := s.nearest(s.x[s.king], s.y[s.king], 12.0, true)
	s.events.clear()
	s.hurt(s.king, 20.0, s.x[s.king] + 2.0, s.y[s.king], foe)
	world.on_events(s.events)
	for _k in 5:
		world.render(1.0, 0.016)
	await _save("parade")


func _shot_cri() -> void:
	_new(6)
	c.sim.spawn_queue.clear()
	_fill({"levy": 160, "mask": 20}, 31.0, 44.0)
	_play(3.0)
	c.sim.fury = 100.0
	_play(DT, func(i: BattleInput) -> void: i.warcry = true)
	_play(0.3)
	await _save("cri")


## Les liserés de Rage d'Arès et de l'Égide.
func _shot_lueurs() -> void:
	_new(6)
	_play(6.0)
	for kind: String in ["rage", "aegis"]:
		c.sim.rage_time = 5.0 if kind == "rage" else 0.0
		c.sim.aegis_time = 5.0 if kind == "aegis" else 0.0
		_play(0.6)
		await _save("lueur_" + kind)


func _shot_bestiaire() -> void:
	_new(9)
	c.sim.spawn_queue.clear()
	var k := 0
	for id: String in ["levy", "archer", "hound", "mask", "alchemist", "brute", "minotaur"]:
		for j in 3:
			var i := c.sim.spawn(c.sim.enemy_ids.find(id), 32.0 + k * 2.4, 5.0 + j * 7.0)
			c.sim.stun[i] = 0.0
		k += 1
	_play(0.3)
	await _save("bestiaire")


func _shot_murs() -> void:
	_new(6)
	c.sim.corpses = 200.0
	c.sim.add_build("wall", 32.0, 4.0, 0.0)
	c.sim.add_build("wall", 32.0, 20.0, 0.0)
	c.sim.add_build("stakes", 35.0, 12.0, 0.0)
	c.sim.add_build("oil", 41.0, 12.0, 0.0)
	c.sim.builds[1].hp *= 0.35
	_fill({"levy": 60}, 38.0, 48.0)
	_play(4.0)
	c.sim.add_build("wall", 28.0, 12.0, 2.5)
	c.sim.events.append([BattleSim.Ev.WALL_START, 28.0, 12.0])
	world.on_events([[BattleSim.Ev.WALL_START, 28.0, 12.0]])
	_play(1.1)
	await _save("murs")


func _shot_zones() -> void:
	_new(9)
	c.sim.spawn_queue.clear()
	_fill({"alchemist": 5}, 38.0, 41.0)
	_fill({"brute": 5}, 28.5, 31.0)
	_fill({"minotaur": 3}, 34.0, 36.0)
	_fill({"levy": 30}, 30.0, 40.0)
	_play(1.4)
	_play(DT, func(i: BattleInput) -> void: i.line_here = true)
	_play(0.35)
	await _save("zones")


func _boss(id: String, name: String) -> void:
	_new({"elephant": 5, "cyclops": 10, "godking": 15}[id])
	c.sim.spawn_queue.clear()
	_fill({"levy": 60, "mask": 20}, 33.0, 46.0)
	var b := c.sim.spawn(c.sim.enemy_ids.find(id), 36.0, 12.0)
	var calm := func(i: BattleInput) -> void: i.javelins = false
	_play(1.0, calm)
	for _k in 200:
		_play(DT, calm)
		if c.sim.wind[b] > 0.0 and c.sim.wind[b] < 0.5:
			break
	await _save(name + "_annonce")
	for _k in 40:
		_play(DT)
		if c.sim.wind[b] <= 0.0:
			break
	_play(0.13)
	await _save(name + "_coup")
	c.sim.hp[b] = 1.0
	c.sim.events.clear()
	c.sim.hurt(b, 9999.0, 1.0, 0.0, c.sim.king)
	world.on_events(c.sim.events)
	world.render(1.0, DT)
	_play(1.6)
	await _save(name + "_abattu")


func _shot_elephant() -> void:
	await _boss("elephant", "elephant")


func _shot_cyclope() -> void:
	await _boss("cyclops", "cyclope")


func _shot_roidieu() -> void:
	await _boss("godking", "roidieu")


func _shot_camp() -> void:
	_new(1)
	_play(40.0)
	c.sim.end_wave()
	c.phase = Campaign.Phase.CAMP
	c.sim.drops.append({"kind": "wine", "x": 30.0, "y": 8.0, "t": 9.0})
	c.sim.drops.append({"kind": "zeus", "x": 36.0, "y": 16.0, "t": 9.0})
	world.focus_x = 32.0
	world.set_ghost("wall", Vector2(36.0, 6.0), true)
	for _k in 40:
		world.render(1.0, 0.033)
	await _save("camp")
	world.set_ghost("stakes", Vector2(36.0, 6.0), false)
	await _save("camp_refus")


## 300 + 420 combattants : coût processeur de render(), pas de simulation exclu.
func _shot_perf() -> void:
	for posture: String in ["phalanx", "tortoise", "assault"]:
		_new(9)
		_fill({"levy": 260, "mask": 60, "hound": 40, "archer": 60}, 30.0, 58.0)
		var times: Array[int] = []
		var most := 0
		for _k in 150:
			while c.sim.foes < 420:
				_fill({"levy": 1}, 45.0, 60.0)
			_play(DT, _hold(posture))
			if world._hold <= 0.0:
				times.append(world.cost_usec)
			most = maxi(most, world._crowd.drawn)
		times.sort()
		var sum := 0
		for t in times:
			sum += t
		print("PERF %s : %d vivants + %d ennemis, %d images dessinées, moyenne %.2f ms, médiane %.2f, p95 %.2f, max %.2f" % [posture, c.sim.allies, c.sim.foes, most,
				sum / 1000.0 / times.size(), times[times.size() / 2] / 1000.0, times[times.size() * 95 / 100] / 1000.0, times[-1] / 1000.0])
