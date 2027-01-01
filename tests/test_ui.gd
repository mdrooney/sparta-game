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


## Passe le podium de fin de vague, puis attend la fin du dévoilement des cartes.
func _past_podium() -> void:
	_frames(20)
	if main.podium.visible:
		await _tap(KEY_SPACE)
	_frames(60)


## Prend la première carte de chaque choix jusqu'au camp.
func _to_camp() -> void:
	await _past_podium()
	for _i in 4:
		if main.campaign.phase == Campaign.Phase.BOON:
			await _tap(KEY_1)
			_frames(60)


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
	if main.podium.visible:
		_frames(20)
		await _click(Vector2(960, 300))
	check(c.phase == Campaign.Phase.BOON and main.boon.visible and c.offer_kind == "power", "choix d'un pouvoir après la première vague")
	var power: String = c.offer[0]
	await _click(main.boon._cards[0].get_global_rect().get_center())
	check(c.sim.powers.is_empty(), "verrou anti-clic")
	_frames(60)
	await _click(main.boon._cards[0].get_global_rect().get_center())
	check(c.power_level(power) > 0 and c.offer_kind == "boon" and main.boon.visible, "pouvoir pris, l'écran enchaîne sur une faveur")
	await _click(main.boon._cards[1].get_global_rect().get_center())
	check(c.phase == Campaign.Phase.BOON, "verrou de nouveau")
	_frames(60)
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
	check(main.hud._denied.contains("%d corps" % int(s.bal.builds.wall.corpses)), "refus expliqué : " + main.hud._denied)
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
	await _to_camp()


func test_camp_builds() -> void:
	await _open()
	await _camp()
	var c: Campaign = main.campaign
	check(c.phase == Campaign.Phase.CAMP and c.boons.size() == 1 and c.sim.powers.size() == 1, "la touche 1 prend le pouvoir, puis la faveur")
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


# ------------------------------------------------------------------ Podium, faveurs, pouvoirs

## Une offre de faveurs connue, sur l'écran ouvert et dévoilé.
func _offer(ids: Array[String], rarity := 0, left := 1) -> void:
	var c: Campaign = main.campaign
	c.phase = Campaign.Phase.BOON
	c.offer_kind = "boon"
	c.offer.assign(ids)
	c.offer_rarity.clear()
	for _id in ids:
		c.offer_rarity.append(rarity)
	c.picks_left = left
	main._phase = Campaign.Phase.BOON
	main.podium.hide()
	main.boon.open(c)
	_frames(60)


func _powers(ids: Array[String], owned: Array[String]) -> void:
	var c: Campaign = main.campaign
	c.sim.powers.clear()
	for id in owned:
		c.sim.powers.append({"id": id, "level": 2, "cool": 0.0, "total": 1.0})
	c.offer_kind = "power"
	c.offer.assign(ids)
	c.offer_rarity.assign([0, 0, 0])
	c.picks_left = 2
	c.phase = Campaign.Phase.BOON
	main._phase = Campaign.Phase.BOON
	main.boon.open(c)
	_frames(60)


## Trois tueurs connus ; `first` passe devant, même s'il est l'un d'eux.
func _fake_podium(first := -1) -> void:
	var s: BattleSim = main.campaign.sim
	for k in 3:
		s.kills[20 + k] = 12 - k * 3
	if first >= 0:
		s.kills[first] = 50
	_clear_wave()


func test_podium() -> void:
	await _open()
	main.start_run()
	var c: Campaign = main.campaign
	_frames(5)
	main.viewers.request("lectrice", "Lectrice_du_Soir")
	var i: int = main.viewers.index_of("lectrice")
	_fake_podium(i)
	check(main.podium.visible and not main.boon.visible, "le podium passe avant la faveur")
	check(c.report.podium[0].id == i and UiKit.man(data, i) == "Lectrice_du_Soir", "le spectateur est premier sous son nom")
	check(main.world.champion() == i, "champion couronné dans la mêlée")
	_frames(5)
	await _tap(KEY_SPACE)
	check(main.podium.visible, "pas passé par accident")
	main.set_paused(true)
	var at: float = main.podium.age
	_frames(200)
	check(main.podium.visible and main.podium.age == at, "la pause retient le podium")
	main.set_paused(false)
	_frames(20)
	await _pad(JOY_BUTTON_A)
	check(not main.podium.visible and main.boon.visible, "A passe le podium")
	check(c.phase == Campaign.Phase.BOON and c.sim.powers.is_empty(), "sans rien choisir")
	main.start_run()
	_frames(5)
	_fake_podium()
	_frames(int(PodiumScreen.SHOWN * 30.0) + 3)
	check(main.boon.visible, "sans rien faire, la faveur suit")
	await _close()


func test_boon_reroll_ban_skip() -> void:
	await _open()
	main.start_run()
	var c: Campaign = main.campaign
	await _offer(["ares_edge", "athena_guard", "hera_blood"])
	c.bronze = 0.0
	await _tap(KEY_R)
	check(c.rerolls == 0 and main.boon._why.contains("bronze"), "relance refusée et expliquée")
	c.bronze = 1000.0
	var cost := c.reroll_cost()
	await _tap(KEY_R)
	check(c.rerolls == 1 and is_equal_approx(c.bronze, 1000.0 - cost) and c.reroll_cost() > cost, "R relance, la suivante coûte plus")
	check(main.boon._reroll.find_children("*", "Label", true, false)[0].text.contains(str(c.reroll_cost())), "nouveau prix affiché")
	_frames(60)
	var left := c.banishes
	await _tap(KEY_X)
	check(main.boon.banning, "X : mode bannir")
	await _tap(KEY_ESCAPE)
	check(not main.boon.banning and not main.paused, "Échap annule sans mettre en pause")
	await _click(main.boon._ban.get_global_rect().get_center())
	var out: String = c.offer[0]
	await _tap(KEY_1)
	check(c.banned.has(out) and not c.offer.has(out) and c.banishes == left - 1 and c.boons.is_empty(), "faveur bannie, pas prise")
	_frames(60)
	var bronze := c.bronze
	await _click(main.boon._skip.get_global_rect().get_center())
	check(c.phase == Campaign.Phase.CAMP and c.bronze > bronze and c.boons.is_empty(), "passer rapporte du bronze")
	await _close()


func test_two_boons_and_oath() -> void:
	await _open()
	main.start_run()
	var c: Campaign = main.campaign
	c.points["ares"] = int(data.content.gods.ares.oaths[0].at) - 1
	await _offer(["ares_edge", "athena_guard", "hera_blood"], 0, 2)
	check(main.boon._reached("ares_edge", 0) == data.content.gods.ares.oaths[0], "la carte annonce le serment")
	check(main.boon._reached("athena_guard", 0).is_empty(), "et pas les autres")
	await _pad(JOY_BUTTON_DPAD_LEFT)
	main.boon.focus_first()
	await _pad(JOY_BUTTON_A)
	check(c.boons.has("ares_edge") and main.boon.visible and c.offer.size() == 2, "deuxième faveur parmi les restantes")
	check(main.oath._queue.size() == 1 and c.new_oaths.is_empty(), "serment annoncé une fois")
	_frames(60)
	await _pad(JOY_BUTTON_A)
	check(c.phase == Campaign.Phase.CAMP and c.boons.size() == 2, "puis le camp")
	_frames(130)
	check(main.oath._queue.is_empty(), "l'annonce s'efface seule")
	await _close()


func test_power_swap() -> void:
	await _open()
	main.start_run()
	var c: Campaign = main.campaign
	_powers(["shield_bash", "leap", "royal_guard"], ["shield_bash", "leap"])
	await _tap(KEY_1)
	check(c.power_level("shield_bash") > 2 and main.boon.swapping == "", "amélioration sans question")
	_powers(["shield_bash", "leap", "royal_guard"], ["shield_bash", "leap"])
	await _tap(KEY_3)
	check(main.boon.swapping == "royal_guard" and c.power_level("royal_guard") == 0, "échange : on demande la case")
	await _tap(KEY_ESCAPE)
	check(main.boon.swapping == "" and not main.paused and c.offer_kind == "power", "retour aux cartes")
	await _tap(KEY_3)
	await _tap(KEY_2)
	check(c.sim.powers[1].id == "royal_guard" and c.sim.powers[0].id == "shield_bash", "deuxième case cédée")
	check(c.offer_kind == "boon" and main.boon.visible, "une faveur suit")
	_powers(["shield_bash", "leap", "spear_throw"], ["shield_bash", "leap"])
	await _click(main.boon._cards[2].get_global_rect().get_center())
	await _click(main.boon._swap_first.get_global_rect().get_center())
	check(c.sim.powers[0].id == "spear_throw", "première case, à la souris")
	_powers(["shield_bash", "leap", "royal_guard"], ["shield_bash", "leap"])
	await _pad(JOY_BUTTON_DPAD_LEFT)
	main.boon._cards[2].grab_focus()
	await _pad(JOY_BUTTON_A)
	check(main.boon.swapping != "" and root.gui_get_focus_owner() == main.boon._swap_first, "manette : focus sur la première case")
	await _pad(JOY_BUTTON_A)
	check(c.sim.powers[0].id == "royal_guard", "A confirme")
	await _close()


# ------------------------------------------------------------------ Coups du roi

func _axis(axis: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await process_frame


func _saw(kind: int, test: Callable, frames := 20) -> bool:
	for _i in frames:
		_frames(1)
		for e: Array in main.campaign.sim.events:
			if e[0] == kind and test.call(e):
				return true
	return false


func test_heavy_and_powers() -> void:
	await _open()
	main.start_run()
	var s: BattleSim = main.campaign.sim
	s.powers.append({"id": "shield_bash", "level": 1, "cool": 0.0, "total": 1.0})
	s.powers.append({"id": "royal_guard", "level": 1, "cool": 0.0, "total": 1.0})
	_frames(10)
	var heavy := func(e: Array) -> bool: return e[4] == "heavy"
	await _key(KEY_SHIFT)
	_frames(10)
	check(s.king_charge > 0.1, "Maj charge")
	_frames(30)
	await _key(KEY_SHIFT, false)
	check(_saw(BattleSim.Ev.SWING, heavy), "relâcher frappe")
	_frames(40) # la frappe chargée laisse une récupération
	await _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_frames(15)
	check(s.king_charge > 0.1, "RT charge, sans frapper")
	await _axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	check(_saw(BattleSim.Ev.SWING, heavy), "RT relâché frappe")
	_frames(20)
	await _tap(KEY_C)
	check(_saw(BattleSim.Ev.POWER, func(e: Array) -> bool: return e[1] == "shield_bash"), "C lance le premier pouvoir")
	await _tap(KEY_C)
	_frames(2)
	check(main.hud._denied.contains("encore"), "recharge expliquée : " + main.hud._denied)
	_frames(20)
	await _pad(JOY_BUTTON_RIGHT_STICK)
	check(_saw(BattleSim.Ev.POWER, func(e: Array) -> bool: return e[1] == "royal_guard"), "R3 lance le second")
	s.powers[1].cool = 0.0
	_frames(20)
	await _click(main.hud.power_rect(1).get_center())
	check(_saw(BattleSim.Ev.POWER, func(e: Array) -> bool: return e[1] == "royal_guard"), "un clic sur la case aussi")
	await _close()


func test_no_key_conflict() -> void:
	for table: Dictionary in [PlayerInput.KEYS, PlayerInput.PAD, PlayerInput.AXES, PlayerInput.MOUSE]:
		var seen := {}
		for action: String in table:
			if action.begins_with("ui_"): # les menus ne sont pas ouverts pendant la bataille
				continue
			for k: Variant in (table[action] if table[action] is Array else [table[action]]):
				check(not seen.has(str(k)), "%s et %s sur la même touche" % [action, seen.get(str(k), "")])
				seen[str(k)] = action
	var input := PlayerInput.new()
	for pad: bool in [false, true]:
		input.using_pad = pad
		for action: String in ["attack", "heavy", "block", "dash", "power1", "power2"]:
			check(input.label(action) != "", "libellé : " + action)
	input.free()


# ------------------------------------------------------------------ Spectateurs

func test_viewers_screen() -> void:
	await _open()
	await _click(_button(main.title, "Spectateurs").get_global_rect().get_center())
	var v: ViewersScreen = main.audience
	check(v.visible, "ouvert depuis le titre")
	v._channel.text = "pas une chaîne !"
	await _click(v._link.get_global_rect().get_center())
	check(main.chat.state == TwitchChat.State.OFF and v._state.text.contains("invalide"), "chaîne invalide expliquée")
	v._list.text = "Ana, Bob\n名無しさん"
	await _click(_button(v, "Inscrire").get_global_rect().get_center())
	check(main.viewers.roster().size() == 3 and v._rows[2].name.text == "名無しさん", "liste collée")
	await _click((v._rows[1].button as Button).get_global_rect().get_center())
	check(main.viewers.roster().size() == 2 and v._rows[1].name.text == "名無しさん", "Bob retiré")
	await _tap(KEY_F9)
	check(main.viewers.hidden and v._rows[0].name.text == "Nom masqué", "F9 masque aussi la liste")
	await _tap(KEY_F9)
	var mode: String = main.prefs.names
	await _click(v._mode.get_global_rect().get_center())
	check(main.prefs.names != mode and main.labels.mode == main.prefs.names, "affichage des noms changé")
	await _tap(KEY_ESCAPE)
	check(not v.visible and main.title.visible, "Échap revient au titre")
	main.start_run()
	check(main.viewers.count() == 2, "deux hommes attribués au départ")
	main.chat.message.emit("carla", "Carla", "!300")
	check(main.viewers.index_of("carla") >= 0, "!300 dans le chat : un homme")
	_frames(30)
	check(main.hud._journal.any(func(j: Dictionary) -> bool: return j.text.contains("Carla")), "arrivée annoncée")
	await _tap(KEY_F9)
	check(not main.hud._journal.any(func(j: Dictionary) -> bool: return j.text.contains("Carla")), "F9 efface aussi le journal")
	await _tap(KEY_F9)
	var i: int = main.viewers.index_of("ana")
	kill(main.campaign.sim, i)
	main._flush_events()
	check(main.viewers.index_of("ana") < 0 and main.hud._journal.any(func(j: Dictionary) -> bool: return j.text.begins_with("Ana est tombé")), "mort annoncée")
	_clear_wave()
	await _to_camp()
	check(main.viewers.index_of("ana") >= 0, "nom de la liste réengagé seul")
	await _click(_button(main.camp, "Spectateurs").get_global_rect().get_center())
	var tick: int = main.campaign.sim.tick
	_frames(20)
	check(v.visible and main.campaign.sim.tick == tick, "ouvert au camp, le temps s'arrête")
	await _tap(KEY_ESCAPE)
	check(not v.visible and not main.paused, "Échap ramène au camp")
	main.set_paused(true)
	main.input.using_pad = true
	main.pause.focus_first()
	_button(main.pause, "Spectateurs").grab_focus()
	await _pad(JOY_BUTTON_A)
	check(v.visible, "ouvert depuis la pause à la manette")
	await _pad(JOY_BUTTON_B)
	check(not v.visible and main.paused, "B revient à la pause")
	await _close()


func test_viewer_names_are_never_stored() -> void:
	var cfg := "user://test_prefs.cfg"
	var save := "user://test_profile_names.json"
	var old := ConfigFile.new()
	old.set_value("window", "fullscreen", false)
	old.save(cfg)
	var p := Prefs.load_from(cfg)
	check(not p.fullscreen and p.numbers and p.names == "near", "ancien fichier relu, le reste par défaut")
	p.store("channel", "ma_chaine")
	p.store("numbers", false)
	var q := Prefs.load_from(cfg)
	check(not q.fullscreen and not q.numbers and q.channel == "ma_chaine", "préférences conservées")
	main = load("res://src/main.tscn").instantiate()
	main.save_path = save
	main.window_path = cfg
	main.seed_ = 3
	root.add_child(main)
	await process_frame
	main.set_process(false)
	main.viewers.request("zorglub", "Zorglub")
	main.start_run()
	_frames(10)
	main.prefs.store("names", "all")
	main._give_up()
	for path: String in [cfg, save]:
		var text := FileAccess.get_file_as_string(path)
		check(text != "" and not text.to_lower().contains("zorglub"), "aucun nom dans " + path)
	await _close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(cfg))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save))


func test_labels_do_not_overlap() -> void:
	await _open()
	for k in 320:
		main.viewers.request("spectateur_%d" % k, "Spectateur_numero_%d" % k)
	main.prefs.names = "all"
	main.start_run()
	_frames(40)
	var l: LabelsView = main.labels
	main.world.set_champion(37)
	l._choose()
	check(l.tags.size() > 5 and l.tags[0] == 37, "le champion d'abord, %d noms" % l.tags.size())
	var rects: Array[Rect2] = []
	for i in l.tags:
		var w: float = l._line(i).size.x
		var at := l._feet(i)
		rects.append(Rect2(at.x - w * 0.5, at.y - l._lift(i) - 22.0, w, 20.0))
	for a in rects.size():
		for b in a:
			check(not rects[a].intersects(rects[b]), "noms %d et %d superposés" % [a, b])
	l.mode = "near"
	l._choose()
	var s: BattleSim = main.campaign.sim
	for i in l.tags:
		check(i == 37 or s.galons[i] >= 3 or Vector2(s.x[i] - s.x[s.king], s.y[i] - s.y[s.king]).length() < LabelsView.NEAR, "« proches » seulement")
	l.mode = "none"
	l._choose()
	check(l.tags.is_empty(), "aucun nom")
	await _close()


func test_damage_numbers() -> void:
	await _open()
	main.start_run()
	_frames(5)
	var l: LabelsView = main.labels
	var s: BattleSim = main.campaign.sim
	var hit := [BattleSim.Ev.HIT, BattleSim.FOE, 40.0, 0, true]
	l.on_events([hit])
	check(l._numbers.is_empty(), "un coup ordinaire n'affiche rien")
	var heavy := [BattleSim.Ev.SWING, s.king, "spear", Vector2.RIGHT, "heavy", 1.0]
	l.on_events([heavy, hit, hit, hit])
	check(l._numbers.size() == 1 and l._numbers[0].hits == 3 and is_equal_approx(l._numbers[0].sum, 120.0), "un seul chiffre pour trois touchés")
	l._numbers.clear()
	main.prefs.numbers = false
	main._apply_settings()
	l.on_events([heavy, hit])
	check(l._numbers.is_empty(), "désactivable")
	await _close()


func test_all_quests_are_reachable() -> void:
	await _open()
	main._open_quests(null)
	var found := {}
	for l: Label in main.quests.find_children("*", "Label", true, false):
		found[l.text] = true
	for q: Dictionary in data.content.quests:
		check(found.has(q.name), "exploit affiché : " + q.name)
		check(UiKit.reward(data, q)[1] != "", "récompense nommée : " + q.name)
	var grid: Control = main.quests._scroll.get_child(0)
	check(grid.custom_minimum_size.y <= main.quests._scroll.size.y or main.quests._scroll.get_v_scroll_bar().max_value > main.quests._scroll.size.y, "tout tient, ou défile")
	await _close()
