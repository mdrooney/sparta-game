## Parcours réel de l'interface : titre, vague, faveur, camp, fin. Les entrées passent par le chemin du joueur.
extends TestCase

var main: Node


func _open() -> void:
	main = load("res://src/main.tscn").instantiate()
	main.save_path = ""
	main.window_path = ""
	main.seed_ = 3
	root.add_child(main)
	await process_frame
	main.set_process(false)


func _close() -> void:
	main.queue_free()
	await process_frame


func _frames(n: int, dt := 1.0 / 30.0) -> void:
	for _i in n:
		main._process(dt)


func _key(code: Key, down := true) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await process_frame


func _tap(code: Key) -> void:
	await _key(code)
	await _key(code, false)


func _click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	root.push_input(m, true)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.position = at
		e.global_position = at
		e.pressed = down
		root.push_input(e, true)
	await process_frame


func _pad(b: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await process_frame


func _button(from: Node, text: String) -> Button:
	for b: Button in from.find_children("*", "Button", true, false):
		if b.text.begins_with(text) and b.is_visible_in_tree():
			return b
	return null


## Vide la vague en cours, sans passer par le panneau de mise au point.
func _clear_wave() -> void:
	main.campaign.sim.spawn_queue.clear()
	main.debug.kill_wave()
	for _i in 90:
		if main.campaign.phase == Campaign.Phase.BOON:
			return
		_frames(1)


func test_whole_run() -> void:
	await _open()
	check(main.title.visible and main.screen == 0, "le titre s'ouvre")
	await _click(_button(main.title, "Commencer").get_global_rect().get_center())
	var c: Campaign = main.campaign
	check(main.screen == 1 and c.phase == Campaign.Phase.BATTLE and c.wave == 1, "Commencer lance la vague 1")
	check(main.hud.visible and not main.title.visible, "interface de bataille")
	_frames(60)
	check(c.sim.wave_time > 1.9, "la simulation avance")
	_clear_wave()
	check(c.phase == Campaign.Phase.BOON and main.boon.visible, "faveur après la vague")
	await _click(main.boon._cards[1].get_global_rect().get_center())
	check(c.phase == Campaign.Phase.BOON, "verrou de 0,6 s")
	_frames(20)
	var wanted: String = c.offer[1]
	await _click(main.boon._cards[1].get_global_rect().get_center())
	check(c.phase == Campaign.Phase.CAMP and c.boons.has(wanted), "carte cliquée, puis camp")
	check(main.camp.visible and not main.hud.visible, "écran du camp")
	c.bronze = 500.0
	await _click((main.camp._live["up_armor"] as Button).get_global_rect().get_center())
	check(c.levels.armor == 1 and c.bronze < 500.0, "amélioration achetée")
	await _click((main.camp._live.go as Button).get_global_rect().get_center())
	check(c.phase == Campaign.Phase.BATTLE and c.wave == 2, "vague 2 sans confirmation après un achat")
	for i in BattleSim.FOE:
		if c.sim.alive[i]:
			kill(c.sim, i)
	_frames(2)
	check(c.phase == Campaign.Phase.OVER and main.screen == 1, "la défaite reste un instant à l'écran")
	_frames(90)
	check(main.screen == 2 and main.end.visible, "récapitulatif")
	check(main.end._rows.size() == 300, "300 noms sur la stèle")
	check(main.profile.runs == 1, "partie enregistrée une fois")
	_frames(30)
	await _click(_button(main.end, "Titre").get_global_rect().get_center())
	check(main.title.visible and not main.end.visible, "retour au titre")
	await _close()


func test_orders_by_key_click_and_pad() -> void:
	await _open()
	main.start_run()
	var s: BattleSim = main.campaign.sim
	_frames(30)
	await _tap(KEY_3)
	_frames(2)
	check(s.posture == "tortoise", "touche 3 : tortue")
	await _click(main.hud.order_rect(1).get_center())
	_frames(2)
	check(s.posture == "assault", "clic sur Assaut")
	await _pad(JOY_BUTTON_DPAD_LEFT)
	check(main.input.using_pad, "manette reconnue")
	_frames(2)
	check(s.posture == "phalanx", "croix gauche : phalange")
	check(main.input.label("wall") == "RB", "libellés de la manette")
	await _tap(KEY_F)
	check(not main.input.using_pad, "retour au clavier")
	_frames(2)
	check(main.hud._denied.contains("30 corps"), "refus expliqué : " + main.hud._denied)
	var from: float = s.x[s.king]
	await _key(KEY_D)
	_frames(20)
	await _key(KEY_D, false)
	check(s.x[s.king] > from + 2.0, "D fait marcher le roi")
	await _close()


func test_pause() -> void:
	await _open()
	main.start_run()
	_frames(10)
	await _tap(KEY_ESCAPE)
	check(main.paused and main.pause.visible, "Échap met en pause")
	var at: int = main.campaign.sim.tick
	_frames(20)
	check(main.campaign.sim.tick == at, "rien ne bouge en pause")
	await _tap(KEY_ESCAPE)
	check(not main.paused and not main.pause.visible, "Échap reprend")
	main._on_focus_lost()
	check(main.paused, "perte de focus")
	main.set_paused(false)
	main.input.using_pad = true
	main._on_pad_changed(main.input.pad_device, false)
	check(main.paused, "manette débranchée")
	await _click(_button(main.pause, "Exploits").get_global_rect().get_center())
	check(main.quests.visible, "exploits depuis la pause")
	await _tap(KEY_ESCAPE)
	check(main.paused and not main.quests.visible, "Échap ferme d'abord les exploits")
	await _click(_button(main.pause, "Abandonner").get_global_rect().get_center())
	check(main.screen == 1, "un seul appui n'abandonne pas")
	await _click(_button(main.pause, "Confirmer").get_global_rect().get_center())
	check(main.screen == 2 and main.end.visible and main.profile.runs == 1, "abandon : récapitulatif")
	await _close()


func _camp() -> void:
	main.start_run()
	_frames(5)
	_clear_wave()
	_frames(25)
	await _tap(KEY_1)
	_frames(2)


func test_camp_builds() -> void:
	await _open()
	await _camp()
	var c: Campaign = main.campaign
	check(c.phase == Campaign.Phase.CAMP, "la touche 1 prend la première faveur")
	c.sim.corpses = 60.0
	main.camp.refresh()
	await _click((main.camp._live.build_wall as Button).get_global_rect().get_center())
	check(main.camp.placing == "wall", "pose en cours")
	var at: Vector2 = main.world.world_to_screen(Vector2(34, 12))
	await _click(at)
	_frames(1)
	check(c.sim.builds.is_empty() or c.sim.builds.size() == 1, "au plus un mur")
	check(c.sim.builds.size() == 1, "clic : mur posé")
	if c.sim.builds.size() == 1:
		near(c.sim.builds[0].x, 34.0, 1.0, "posé sous le curseur")
	await _click(at)
	_frames(1)
	check(c.sim.builds.size() == 1 and main.camp._toast.contains("impossible"), "chevauchement refusé et expliqué")
	await _click(at, MOUSE_BUTTON_RIGHT)
	check(main.camp.placing == "", "clic droit annule")
	await _click((main.camp._live.build_oil as Button).get_global_rect().get_center())
	check(main.camp.placing == "" and main.camp._toast.begins_with("Verrouillé"), "fosse verrouillée")
	await _close()


func test_camp_confirm() -> void:
	await _open()
	await _camp()
	var c: Campaign = main.campaign
	c.bronze = 300.0
	await _click((main.camp._live.go as Button).get_global_rect().get_center())
	check(c.phase == Campaign.Phase.CAMP and main.camp.confirming(), "confirmation si rien n'est dépensé")
	await process_frame
	await _click((main.camp._live.confirm_yes as Button).get_global_rect().get_center())
	check(c.phase == Campaign.Phase.BATTLE and c.wave == 2, "puis la vague 2")
	await _close()


func test_camp_without_means() -> void:
	await _open()
	await _camp()
	var c: Campaign = main.campaign
	c.bronze = 0.0
	c.wood = 0.0
	c.sim.corpses = 0.0
	await _click((main.camp._live.go as Button).get_global_rect().get_center())
	check(c.phase == Campaign.Phase.BATTLE, "pas de confirmation inutile")
	await _close()


func test_pad_builds() -> void:
	await _open()
	await _camp()
	var c: Campaign = main.campaign
	c.wood = 20.0
	await _pad(JOY_BUTTON_DPAD_LEFT)
	(main.camp._live.build_stakes as Button).grab_focus()
	await _pad(JOY_BUTTON_A)
	check(main.camp.placing == "stakes", "A choisit les pieux")
	_frames(1)
	await _pad(JOY_BUTTON_A)
	check(c.sim.builds.size() == 1, "A pose au curseur")
	await _pad(JOY_BUTTON_B)
	check(main.camp.placing == "" and not main.paused, "B annule sans mettre en pause")
	await _close()


func test_locked_weapon_and_settings() -> void:
	await _open()
	main.title._pick("bow")
	check(main.profile.settings.weapon == "spear", "arme verrouillée refusée")
	main.profile.done["q_archers"] = true
	main.title._pick("bow")
	main.start_run()
	check(main.campaign.sim.weapon == "bow", "arme débloquée en main")
	main._open_options()
	main.options._store("reduced_flash", true)
	check(main.world.reduced_flash, "flashs réduits appliqués aussitôt")
	await _close()


func test_debug_is_not_recorded() -> void:
	await _open()
	main.start_run()
	_frames(5)
	await _tap(KEY_F1)
	check(main.debug.visible, "F1 ouvre le panneau")
	await _click(_button(main.debug, "Aller").get_global_rect().get_center())
	check(main.campaign.wave == 5 and main.campaign.phase == Campaign.Phase.BATTLE, "saut à la vague 5")
	await _click(_button(main.debug, "Tuer").get_global_rect().get_center())
	_frames(80)
	check(main.campaign.phase == Campaign.Phase.BOON, "vague tuée")
	main._give_up()
	check(main.profile.runs == 0 and main.profile.done.is_empty(), "ni record ni exploit")
	await _close()


func test_hints() -> void:
	await _open()
	main.start_run()
	_frames(40)
	check(main.hints.current == "move", "première bulle")
	main.campaign.sim.corpses = 40.0
	main.hints.current = ""
	main.hints._gap = 0.0
	_frames(300)
	check(main.hints.shown.has("wall") or main.hints.current != "", "une bulle suit une situation")
	main.campaign.sim.wave = 4
	_frames(2)
	check(main.profile.settings.tutorial_seen, "aide enregistrée comme vue")
	await _close()


func test_names_are_unique() -> void:
	var seen := {}
	for i in 300:
		seen[UiKit.soldier(data, i)] = true
	check(seen.size() == 300, "300 noms différents : %d" % seen.size())


func test_every_content_has_words() -> void:
	for id: String in data.bal.enemies:
		check(UiKit.ENEMIES.has(id), "nom d'ennemi : " + id)
	for id: String in data.bal.drops.table:
		check(UiKit.DROPS.has(id), "nom de bonus : " + id)
	for p: String in data.bal.postures:
		check(PlayerInput.POSTURES.has(p), "posture : " + p)
