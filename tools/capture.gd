## Captures de chaque écran, jouées par le bot.
## La capture a la taille de l'écran virtuel : « -screen 0 1280x720x24 » pour vérifier une petite fenêtre.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy \
##   -s tools/capture.gd -- /dossier/de/sortie [nom ...]
extends SceneTree

const SHOTS: Array[String] = ["titre", "exploits", "reglages", "aide", "bataille", "vague_forte", "ordre_refuse", "roi_tombe", "podium", "podium_noms", "faveur_verrou", "faveur", "faveur_divine", "faveur_bannir", "pouvoir", "pouvoir_echange", "serment",
		"spectateurs", "noms", "noms_tous", "camp", "camp_pose", "camp_refus", "camp_confirmer", "pause", "pause_manette", "boss", "carre", "mise_au_point", "fin", "fin_exploits"]

var main: Node
var out := ""
var bot := Bot.new("good", 4)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if not args.is_empty() else "."
	var wanted := args.slice(1)
	root.size = DisplayServer.screen_get_size()
	main = load("res://src/main.tscn").instantiate()
	main.save_path = ""
	main.window_path = ""
	main.seed_ = 4
	root.add_child(main)
	await process_frame
	main.set_process(false)
	for shot in SHOTS:
		if wanted.is_empty() or wanted.has(shot):
			_reset()
			await call("_shot_" + shot)
			await _save(shot)
	quit()


func _save(name: String) -> void:
	RenderingServer.render_loop_enabled = true
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	RenderingServer.render_loop_enabled = false # inutile de dessiner pendant que le bot joue
	print("capture ", name, "  vague ", main.campaign.wave, "  vivants ", main.campaign.sim.allies)


func _reset() -> void:
	main.paused = false
	main.input.using_pad = false
	main.input.cursor = Vector2(1300, 560)
	main.profile.done.clear()
	main.profile.totals.clear()
	main.profile.best_score = 0
	main.profile.best_wave = 0
	main.profile.settings.tutorial_seen = true
	main.prefs.names = "near"
	main.viewers.clear()
	main.viewers.hidden = false
	main.audience.hide()
	bot = Bot.new("good", 4)


## Un pas de jeu avec les intentions du bot, par le chemin normal de main.
func _tick(input: BattleInput = null) -> void:
	var c: Campaign = main.campaign
	c.step(input if input else bot.act(c))
	main._seen_events = 0
	main._flush_events()
	main._sync_phase()
	main.world.render(1.0, BattleSim.DT)
	main.labels.advance(BattleSim.DT)
	main.hud.advance(BattleSim.DT)
	main.hints.advance(BattleSim.DT)


func _play(seconds: float, input: BattleInput = null) -> void:
	for i in int(seconds * 30.0):
		if main.campaign.phase != Campaign.Phase.BATTLE:
			return
		_tick(input)
		if i % 30 == 0:
			await process_frame


func _start(wave := 1) -> void:
	main.start_run()
	if wave > 1:
		for id: String in ["ares_edge", "athena_guard", "hera_blood", "quiver", "fury", "relief", "critical"]:
			for _k in 1 + id.length() % 3:
				_grant(id)
		main.campaign.new_oaths.clear()
		if main.campaign.sim.powers.is_empty():
			main.campaign.sim.powers.append({"id": "leap", "level": 2, "cool": 0.0, "total": 1.0})
			main.campaign.sim.powers.append({"id": "royal_guard", "level": 1, "cool": 0.0, "total": 1.0})
		main.campaign.profile = main.profile
		main.debug.jump(wave)
		main._phase = -1
		main._flush_events()
		main._sync_phase()


## Prend une faveur par le vrai chemin, hors de tout choix.
func _grant(id: String) -> void:
	var c: Campaign = main.campaign
	var was := c.phase
	c.phase = Campaign.Phase.BOON
	c.offer_kind = "boon"
	c.offer.assign([id])
	c.offer_rarity.assign([1])
	c.picks_left = 1
	c.take_boon(id)
	c.phase = was


func _until_phase(phase: Campaign.Phase, limit := 200.0) -> void:
	var n := 0
	while main.campaign.phase != phase and n < limit * 30.0:
		_tick()
		n += 1
		if n % 30 == 0:
			await process_frame


func _to_boon(wave := 6) -> void:
	_start(wave)
	await _play(10.0)
	main.campaign.sim.spawn_queue.clear()
	main.debug.kill_wave()
	await _until_phase(Campaign.Phase.BOON)
	main.campaign.bronze = 214.0
	main.podium.hide()
	main._open_boon()


func _to_camp(wave := 6) -> void:
	await _to_boon(wave)
	while main.campaign.phase == Campaign.Phase.BOON:
		main._take_boon(main.campaign.offer[0])
	main.oath.clear()
	for _i in 90:
		main._advance(1.0 / 30.0)
		main.world.render(1.0, 1.0 / 30.0)
	main.camp.advance(0.3)


func _shot_titre() -> void:
	main.profile.done["q_wave3"] = true
	main.profile.best_score = 48210
	main.profile.best_wave = 11
	main.show_title()
	main.world.render(1.0, 0.03)


func _some_quests() -> void:
	for id: String in ["q_wave3", "q_wave7", "q_walls", "q_perfect", "q_elephant"]:
		main.profile.done[id] = true
	main.profile.totals = {"king_kills": 412.0, "javelin_kills": 96.0, "kills_archer": 71.0, "pickups": 9.0}


func _shot_exploits() -> void:
	_some_quests()
	main.show_title()
	main._open_quests(null)


func _shot_reglages() -> void:
	main.show_title()
	main._open_options()


func _shot_aide() -> void:
	main.profile.settings.tutorial_seen = false
	_start()
	await _play(6.0)


func _shot_bataille() -> void:
	_start(3)
	await _play(19.0)


func _shot_vague_forte() -> void:
	_start(9)
	main.campaign.sim.corpses = 64.0
	main.campaign.bronze = 1243.0
	await _play(24.0)
	main.banner.push(main.data.content.quests[4])
	main.banner.advance(0.5)
	main.hud.advance(0.5)


func _shot_ordre_refuse() -> void:
	_start(2)
	await _play(8.0)
	var i := BattleInput.new()
	i.wall = true
	_tick(i)
	main.input.cursor = main.hud.order_rect(4).get_center()
	main.hud.advance(0.05)


func _shot_roi_tombe() -> void:
	_start(4)
	await _play(16.0)
	var s: BattleSim = main.campaign.sim
	s.king_grace = 0.0
	s.king_dash = 0.0
	s.hurt(s.king, 1e6, s.x[s.king] - 5.0, s.y[s.king], -1)
	main._flush_events()
	await _play(2.6)


func _shot_faveur_verrou() -> void:
	await _to_boon()
	main.boon.advance(0.25)


func _shot_faveur() -> void:
	await _to_boon()
	main.boon.advance(1.0)


func _to_podium(wave := 6) -> void:
	_start(wave)
	await _play(14.0)
	main.campaign.sim.spawn_queue.clear()
	main.debug.kill_wave()
	await _until_phase(Campaign.Phase.BOON)


func _shot_podium() -> void:
	await _to_podium()
	for _i in 60:
		main.podium.advance(1.0 / 30.0)


const CHAT: Array[String] = ["Lectrice_du_Soir", "pixelounet", "Un_Nom_De_25_Caracteres_X", "Макс_Орлов", "名無しの槍兵", "zelda_fan_92", "CafeCroissant", "TonTonRetro", "Nébuleuse", "gg_marmotte", "OlivierDuSud", "Kriss"]


func _shot_podium_noms() -> void:
	_crowd(300)
	await _to_podium()
	var p: Array = main.campaign.report.podium
	for k in p.size():
		main.viewers._names[p[k].id] = CHAT[[2, 3, 0][k]]
	p[1].alive = false
	main.campaign.sim.galons[p[0].id] = 3
	main.campaign.sim.galons[p[2].id] = 1
	for _i in 60:
		main.podium.advance(1.0 / 30.0)


func _crowd(n: int) -> void:
	for k in n:
		var name := CHAT[k % CHAT.size()] + (str(k / CHAT.size()) if k >= CHAT.size() else "")
		main.viewers.request(name, name)


func _shot_noms() -> void:
	_crowd(300)
	_start(9)
	await _play(20.0)
	main.world.set_champion(8)
	main.labels._choose()


func _shot_noms_tous() -> void:
	_crowd(300)
	main.prefs.names = "all"
	_start(9)
	await _play(20.0)


func _shot_spectateurs() -> void:
	main.show_title()
	_crowd(31)
	main.start_run()
	main.show_title()
	main._open_audience()
	main.audience._channel.text = "ma_chaine"


func _shot_faveur_divine() -> void:
	await _to_boon()
	var c: Campaign = main.campaign
	c.offer.assign(["static", "athena_guard", "ares_edge", "tyche"])
	c.offer_rarity.assign([0, 1, 2, 3])
	c.points["zeus"] = 2
	main.boon.open(c)
	main.boon.advance(0.62)


func _shot_faveur_bannir() -> void:
	await _to_boon()
	main.boon.advance(2.0)
	main.boon._toggle_ban()
	main.boon.advance(0.01)


func _shot_pouvoir() -> void:
	_start()
	await _play(6.0)
	main.campaign.sim.spawn_queue.clear()
	main.debug.kill_wave()
	await _until_phase(Campaign.Phase.BOON)
	main.podium.hide()
	main._open_boon()
	main.boon.advance(2.0)


func _shot_pouvoir_echange() -> void:
	await _to_boon(9)
	var c: Campaign = main.campaign
	c.offer_kind = "power"
	c.offer.assign(["leap", "royal_guard", "spear_throw"])
	c.offer_rarity.assign([0, 1, 2])
	main.boon.open(c)
	main.boon.advance(2.0)
	main.boon._pick(2)


func _shot_serment() -> void:
	await _to_boon()
	main.boon.advance(2.0)
	main.oath.push({"god": "athena", "tier": 1})
	main.oath.advance(0.6)


func _shot_camp() -> void:
	await _to_camp(7)
	var s: BattleSim = main.campaign.sim
	for i in range(1, 120):
		s.hp[i] *= 0.25
		s.shield[i] *= 0.4
	main.camp.refresh()


func _shot_camp_pose() -> void:
	await _to_camp()
	main.camp._begin("stakes")
	main.input.cursor = Vector2(1180, 560)
	main.camp.advance(0.03)
	main.world.render(1.0, 0.03)


func _shot_camp_refus() -> void:
	await _to_camp(4)
	main.campaign.sim.corpses = 90.0
	main.camp._begin("wall")
	main.input.cursor = Vector2(1180, 560)
	main.camp.advance(0.03)
	main.camp.place()
	main.camp.advance(0.03)
	main.camp.place()
	main.world.render(1.0, 0.03)


func _shot_camp_confirmer() -> void:
	await _to_camp(3)
	main.camp._go()


func _shot_pause() -> void:
	_start(8)
	await _play(8.0)
	main.set_paused(true)


func _shot_pause_manette() -> void:
	main.input.using_pad = true
	_start(5)
	await _play(12.0)
	main.set_paused(true, "Manette débranchée")


func _shot_boss() -> void:
	_start(5)
	await _play(20.0)


func _shot_carre() -> void:
	_start(7)
	await _play(14.0)
	var s: BattleSim = main.campaign.sim
	for i in range(1, 300):
		if s.alive[i] and s.allies > 38 and i != s.king:
			s.shield[i] = 0.0
			s.hurt(i, 1e6, s.x[i] - 5.0, s.y[i], -1)
	main._flush_events()
	await _play(1.0)


func _shot_mise_au_point() -> void:
	_start(6)
	await _play(10.0)
	main._on_debug()
	main.debug.show()
	main.hud.debug_text = main._debug_text()
	main.hud.advance(0.03)


## Une vraie partie du bot, menée au bout.
func _full_run(style: String) -> void:
	bot = Bot.new(style, 4)
	_start()
	while main.campaign.phase != Campaign.Phase.OVER:
		await _until_phase(Campaign.Phase.BOON, 10.0)
		if main.campaign.phase == Campaign.Phase.BOON:
			bot.camp(main.campaign)
			main._flush_events()
			main._sync_phase()
	main._finish()
	main.end.advance(1.0)


func _shot_fin() -> void:
	await _full_run("idle")


func _shot_fin_exploits() -> void:
	await _full_run("average")
	await process_frame
	await process_frame
	main.end._scroll.scroll_vertical = 3400
