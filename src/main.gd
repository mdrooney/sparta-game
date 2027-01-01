## Déroulé du jeu : titre, bataille à pas fixe, podium, faveur, camp, fin, pause. Relie la simulation au rendu, au son et à l'interface.
extends Node

enum Screen { TITLE, RUN, END }

const MAX_STEPS := 5
## Temps laissé à l'image de la défaite avant le récapitulatif.
const OVER_WAIT := 2.6
const OVER_SPEED := 0.35
const NEUTRAL_LEAD := 10.0      ## au camp, la caméra regarde un peu devant le roi

## Remplaçables par les tests et les captures, avant l'ajout à l'arbre.
var save_path := "user://profile.json"
var window_path := "user://window.cfg"
var seed_ := -1

var data: GameData
var profile: Profile
var prefs: Prefs
var campaign: Campaign
var screen := Screen.TITLE
var paused := false
var debug_used := false
## Constructions posées pendant la partie, par genre.
var placed := {}

var world: WorldView
var audio: GameAudio
var input: PlayerInput
var hints := Hints.new()
var hud: BattleHud
var labels: LabelsView
var banner: QuestBanner
var oath: OathBanner
var podium: PodiumScreen
var boon: BoonScreen
var camp: CampScreen
var title: TitleScreen
var quests: QuestsScreen
var options: SettingsPanel
var pause: PauseMenu
var end: EndScreen
var audience: ViewersScreen
var debug: DebugPanel
var viewers := Viewers.new()
var chat := TwitchChat.new()

var _under: CanvasLayer
var _acc := 0.0
var _phase := -1
var _seen_events := 0
var _over_t := 0.0
var _camp_x := 0.0
var _neutral := BattleInput.new()
var _step_ms := 0.0


func _ready() -> void:
	UiKit.setup()
	data = GameData.load_files()
	profile = Profile.load_from(data, save_path)
	prefs = Prefs.load_from(window_path)
	UiKit.viewers = viewers
	input = PlayerInput.new()
	input.over_ui = func(p: Vector2) -> bool: return screen == Screen.RUN and hud.order_at(p) != ""
	add_child(input)
	audio = GameAudio.new()
	add_child(audio)
	_under = CanvasLayer.new()
	_under.layer = 1
	add_child(_under)
	var over := CanvasLayer.new()
	over.layer = 5
	add_child(over)
	labels = LabelsView.new()
	labels.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud = BattleHud.new()
	hud.input = input
	hud.hints = hints
	hints.input = input
	camp = CampScreen.new()
	camp.input = input
	boon = BoonScreen.new()
	boon.input = input
	podium = PodiumScreen.new()
	podium.input = input
	oath = OathBanner.new()
	oath.data = data
	debug = DebugPanel.new()
	banner = QuestBanner.new()
	banner.data = data
	for c: Control in [labels, hud, camp, boon, podium, oath, banner, debug]:
		_under.add_child(c)
	title = TitleScreen.new()
	title.data = data
	title.profile = profile
	title.input = input
	end = EndScreen.new()
	end.input = input
	pause = PauseMenu.new()
	quests = QuestsScreen.new()
	options = SettingsPanel.new()
	options.prefs = prefs
	audience = ViewersScreen.new()
	audience.viewers = viewers
	audience.chat = chat
	audience.prefs = prefs
	audience.input = input
	for c: Control in [title, end, pause, quests, options, audience]:
		over.add_child(c)
	_connect()
	if not prefs.fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
	get_window().focus_exited.connect(_on_focus_lost)
	Input.joy_connection_changed.connect(_on_pad_changed)
	get_viewport().gui_focus_changed.connect(_on_focus_moved)
	show_title()


## Fermer la fenêtre en pleine partie l'enregistre comme un abandon.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and screen == Screen.RUN and campaign:
		campaign.give_up()


func _exit_tree() -> void:
	chat.close()
	UiKit.release()


func _connect() -> void:
	title.start.connect(func() -> void: start_run())
	for c: Control in [audience, options, quests, pause, end, title, boon, camp]:
		c.visibility_changed.connect(_guard_focus)
	title.quests.connect(func() -> void: _open_quests(null))
	title.options.connect(_open_options)
	title.audience.connect(_open_audience)
	title.quit.connect(func() -> void: get_tree().quit())
	title.chosen.connect(audio.play.bind("ui"))
	title.denied.connect(_on_denied)
	quests.closed.connect(_close_overlay)
	options.closed.connect(_close_overlay)
	options.changed.connect(_apply_settings)
	options.fullscreen.connect(_set_fullscreen)
	pause.resume.connect(func() -> void: set_paused(false))
	pause.quests.connect(func() -> void: _open_quests(campaign))
	pause.options.connect(_open_options)
	pause.audience.connect(_open_audience)
	pause.give_up.connect(_give_up)
	boon.taken.connect(_take_boon)
	boon.skipped.connect(func() -> void:
		if campaign.skip_offer():
			audio.play("buy")
			_after_pick())
	boon.rerolled.connect(audio.play.bind("buy"))
	boon.banished.connect(audio.play.bind("banish"))
	boon.revealed.connect(func(rarity: int) -> void: audio.play("reveal_%d" % rarity))
	podium.done.connect(_open_boon)
	podium.step_shown.connect(func(place: int) -> void: audio.play("champion" if place == 0 else "podium"))
	chat.message.connect(viewers.on_message)
	viewers.enlisted.connect(func(names: PackedStringArray) -> void:
		if screen == Screen.RUN and not viewers.hidden:
			hud.joined(names))
	audience.closed.connect(_close_overlay)
	audience.changed.connect(_apply_settings)
	audience.mask.connect(_mask_names)
	camp.audience.connect(_open_audience)
	boon.denied.connect(_on_denied)
	camp.start_wave.connect(_start_wave)
	camp.bought.connect(func(_kind: String) -> void: audio.play("buy"))
	camp.built.connect(func() -> void:
		placed[camp.placing] = placed.get(camp.placing, 0) + 1
		audio.play("buy")
		_flush_events())
	camp.denied.connect(_on_denied)
	end.again.connect(func() -> void: start_run())
	end.title.connect(show_title)
	debug.used.connect(_on_debug)
	debug.acted.connect(func() -> void:
		_flush_events()
		_sync_phase())


func _on_denied(_why: String) -> void:
	audio.play("denied")


# ------------------------------------------------------------------ Écrans

func _new_campaign(for_profile: Profile) -> void:
	campaign = Campaign.new(data, for_profile, seed_ if seed_ >= 0 else randi(), profile.settings.weapon)
	if world:
		world.free()
	world = WorldView.new()
	add_child(world)
	move_child(world, 0)
	world.setup(data, campaign)
	camp.campaign = campaign
	camp.world = world
	debug.campaign = campaign
	debug.invincible = false
	hud.bind(campaign)
	labels.bind(campaign, world)
	banner.clear()
	oath.clear()
	_apply_settings()
	_acc = 0.0
	_over_t = 0.0
	_seen_events = 0
	_phase = -1
	debug_used = false
	placed.clear()


func show_title() -> void:
	screen = Screen.TITLE
	paused = false
	# Le titre ne touche pas au profil : cette troupe-là n'est qu'un décor.
	_new_campaign(Profile.load_from(data, ""))
	for c: Control in [hud, labels, camp, boon, podium, debug, pause, end, quests, options, audience]:
		c.hide()
	viewers.release()
	title.open()
	audio.set_mood("title")


func start_run() -> void:
	screen = Screen.RUN
	paused = false
	boon.frozen = false
	podium.frozen = false
	_new_campaign(profile)
	viewers.bind(campaign.sim) # avant la première vague : les noms sont là dès le début
	for c: Control in [title, end, pause, quests, options, audience, debug, camp, boon, podium]:
		c.hide()
	hud.show()
	labels.show()
	hints.start(campaign.sim, not profile.settings.tutorial_seen)
	audio.play("ui")
	_start_wave()


func _start_wave() -> void:
	camp.close()
	campaign.start_wave()
	_flush_events()
	_sync_phase()


## Réagit au changement de phase de la partie.
func _sync_phase() -> void:
	if int(campaign.phase) == _phase:
		return
	_phase = campaign.phase
	_acc = 0.0
	input.reset()
	boon.hide()
	podium.hide()
	match campaign.phase:
		Campaign.Phase.BATTLE:
			camp.close()
			world.focus_x = -1.0
			hud.show()
			labels.show()
			_release_focus()
			var boss := campaign.sim.is_boss_wave(campaign.wave)
			hud.notice("VAGUE %d" % campaign.wave, "Un colosse approche." if boss else UiKit.plural(campaign.sim.wave_total, "ennemi en marche", "ennemis en marche"),
					UiKit.ALERT if boss else UiKit.CREAM, 2.4, true)
			audio.set_mood("boss" if boss else "battle")
			audio.play("wave_start")
		Campaign.Phase.BOON:
			_release_focus()
			hud.hide()
			labels.hide()
			audio.set_mood("camp")
			audio.play("wave_won")
			for e: Dictionary in campaign.report.get("podium", []):
				if e.champion:
					world.set_champion(e.id)
			if not podium.open(campaign):
				_open_boon()
		Campaign.Phase.CAMP:
			hud.hide()
			labels.hide()
			_camp_x = campaign.sim.x[campaign.sim.king]
			camp.advice = hints.active and campaign.wave == 1
			camp.open(campaign)
			audio.set_mood("camp")
		Campaign.Phase.OVER:
			_over_t = 0.0
			hud.notice("LE DÉFILÉ EST TOMBÉ", "Le dernier des trois cents est mort debout.", UiKit.ALERT, OVER_WAIT + 1.0, true)
			audio.play("defeat")
			audio.set_mood("over")


func _release_focus() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f:
		f.release_focus()


## Après le podium. Les réengagés ne reçoivent leur homme qu'ici : le podium garde les noms de la bataille.
func _open_boon() -> void:
	viewers.on_wave_end()
	if campaign.phase == Campaign.Phase.BOON:
		boon.open(campaign)
		boon.frozen = paused


func _take_boon(id: String, slot := 0) -> void:
	if campaign.take_boon(id, slot):
		audio.play("boon")
		_after_pick()


## Un pouvoir est suivi d'une faveur, une faveur parfois d'une seconde : l'écran se rouvre.
func _after_pick() -> void:
	while not campaign.new_oaths.is_empty():
		oath.push(campaign.new_oaths.pop_front())
		audio.play("oath")
	if campaign.phase == Campaign.Phase.BOON:
		boon.open(campaign)
	else:
		_sync_phase()


func _finish() -> void:
	screen = Screen.END
	hud.hide()
	labels.hide()
	debug.hide()
	camp.close()
	boon.hide()
	podium.hide()
	oath.clear()
	end.open(campaign, profile.last_was_record and not debug_used, placed, debug_used)


func _give_up() -> void:
	paused = false
	pause.hide()
	campaign.give_up()
	_sync_phase()
	_finish()


func set_paused(on: bool, reason := "") -> void:
	if screen != Screen.RUN or campaign.phase == Campaign.Phase.OVER:
		return
	paused = on
	boon.frozen = on
	podium.frozen = on
	input.reset()
	if on:
		pause.open(campaign, input, reason)
	else:
		pause.hide()
		quests.hide()
		options.hide()
		audience.hide()
		_release_focus()
		if input.using_pad:
			_focus_current()


func _open_quests(run: Campaign) -> void:
	audio.play("ui")
	quests.open(data, profile if run == null else run.profile, run)


func _open_options() -> void:
	audio.play("ui")
	options.open(profile, _is_fullscreen())


func _open_audience() -> void:
	audio.play("ui")
	audience.open()


## Tous les noms de spectateurs disparaissent, y compris des annonces déjà affichées.
func _mask_names() -> void:
	viewers.hidden = not viewers.hidden
	if viewers.hidden:
		hud.forget_names()
	_redraw(self)
	if audience.visible:
		audience.refresh()
	elif screen == Screen.RUN and hud.visible:
		hud.notice("NOMS MASQUÉS" if viewers.hidden else "NOMS AFFICHÉS", "F9 pour changer", UiKit.DIM, 1.4)


## Les écrans immobiles (pause, récapitulatif) ne se redessinent pas d'eux-mêmes.
func _redraw(node: Node) -> void:
	for c in node.get_children():
		if c is CanvasItem:
			if not c.visible:
				continue
			c.queue_redraw()
		_redraw(c)


## Sous un écran ouvert par-dessus, rien ne doit recevoir les flèches ni Entrée.
func _guard_focus() -> void:
	var covered := false
	for c: Control in [audience, options, quests, pause, end, title, boon, camp]:
		var want := Control.FOCUS_BEHAVIOR_DISABLED if covered else Control.FOCUS_BEHAVIOR_INHERITED
		if c.focus_behavior_recursive != want:
			c.focus_behavior_recursive = want
		covered = covered or c.visible


func _close_overlay() -> void:
	audio.play("ui")
	quests.hide()
	options.hide()
	audience.hide()
	input.reset()
	_focus_current()


## Donne le focus au premier élément de l'écran affiché.
func _focus_current() -> void:
	for c: Control in [audience, options, quests, pause, end, title, boon, camp]:
		if c.visible:
			c.focus_first()
			return


# ------------------------------------------------------------------ Entrées générales

func _on_focus_lost() -> void:
	if screen == Screen.RUN and not paused:
		set_paused(true)


func _on_pad_changed(device: int, connected: bool) -> void:
	if not connected and input.using_pad and device == input.pad_device and not paused:
		set_paused(true, "Manette débranchée")


func _on_focus_moved(_c: Control) -> void:
	if input.using_pad:
		audio.play("ui")


func _input(event: InputEvent) -> void:
	# Clavier ou manette sans élément choisi : la première direction en choisit un.
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right") or event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		var menu := screen != Screen.RUN or _halted() or boon.visible or (camp.visible and camp.placing == "")
		if menu and get_viewport().gui_get_focus_owner() == null:
			_focus_current()
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("fullscreen"):
		_set_fullscreen(not _is_fullscreen())
	elif event.is_action_pressed("names"):
		_mask_names()
	elif event.is_action_pressed("debug"):
		if screen == Screen.RUN:
			debug.visible = not debug.visible
	elif camp.visible and not _halted() and camp.confirming() and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		camp.close_confirm()
	elif event.is_action_pressed("pause") or (event.is_action_pressed("ui_cancel") and (_halted() or screen == Screen.TITLE)):
		if quests.visible or options.visible or audience.visible:
			_close_overlay()
		elif screen == Screen.RUN:
			set_paused(not paused)
	elif event is InputEventMouseButton and event.is_action_pressed("attack") and screen == Screen.RUN and not _halted() and campaign.phase == Campaign.Phase.BATTLE:
		var id := hud.order_at(event.position)
		if id != "":
			input.press(id)
	elif camp.visible and not _halted() and camp.placing == "" and (event.is_action_pressed("line") and event is InputEventKey or event.is_action_pressed("attack") and event is InputEventJoypadButton):
		_neutral.line_here = true


# ------------------------------------------------------------------ Boucle

## Temps arrêté : pause, ou écran des spectateurs ouvert depuis le camp.
func _halted() -> bool:
	return paused or audience.visible


func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	chat.poll(dt)
	audience.advance(dt)
	var blend := 1.0
	var view_dt := dt
	if screen == Screen.RUN:
		if _halted():
			view_dt = 0.0
		elif campaign.phase == Campaign.Phase.OVER:
			view_dt = dt * OVER_SPEED
			_over_t += dt
			if _over_t > OVER_WAIT:
				_finish()
		elif campaign.phase != Campaign.Phase.BOON:
			_advance(dt)
			blend = clampf(_acc / BattleSim.DT, 0.0, 1.0)
	if screen != Screen.TITLE: # caché derrière l'illustration
		world.render(blend, view_dt)
		labels.blend = blend
		if labels.visible:
			labels.advance(view_dt)
	if screen == Screen.RUN and not _halted():
		audio.follow(campaign.sim)
		hud.debug_text = _debug_text() if debug.visible else ""
		hud.invincible = debug.invincible
		hud.advance(dt)
		banner.top = 304.0 if camp.visible else 100.0
		banner.advance(dt)
		oath.top = 420.0 if camp.visible else 866.0
		oath.advance(dt)
		podium.advance(dt)
		boon.advance(dt)
		camp.advance(dt)
		if campaign.phase == Campaign.Phase.BATTLE:
			hints.advance(dt)
			if hints.finished():
				hints.active = false
				profile.settings.tutorial_seen = true
				profile.save()
	end.advance(dt)


func _advance(dt: float) -> void:
	_acc += dt
	var in_camp := campaign.phase == Campaign.Phase.CAMP
	var frame := _neutral
	if in_camp:
		_neutral.move = input.camp_move() if not camp.confirming() else Vector2.ZERO
		_neutral.aim = _neutral.move if _neutral.move != Vector2.ZERO else Vector2.RIGHT
		_move_camera(dt)
	else:
		frame = input.sample(campaign.sim, world)
	var n := 0
	while _acc >= BattleSim.DT:
		_acc -= BattleSim.DT
		n += 1
		debug.apply()
		var t := Time.get_ticks_usec()
		campaign.step(frame)
		_step_ms = lerpf(_step_ms, (Time.get_ticks_usec() - t) / 1000.0, 0.05)
		frame.clear_edges()
		_seen_events = 0
		_flush_events()
		_sync_phase()
		if int(campaign.phase) != int(Campaign.Phase.CAMP if in_camp else Campaign.Phase.BATTLE):
			return
		if n >= MAX_STEPS: # machine trop lente : on ralentit plutôt que de sauter
			_acc = 0.0
			return


func _move_camera(dt: float) -> void:
	var to := campaign.sim.x[campaign.sim.king] + NEUTRAL_LEAD
	if camp.placing != "" and input.using_pad:
		to = camp.spot.x
	_camp_x = lerpf(_camp_x, to, 1.0 - exp(-4.0 * dt))
	world.focus_x = maxf(_camp_x, 0.0)


## Transmet les événements pas encore lus. Certains naissent entre deux pas (construction posée, murs offerts).
func _flush_events() -> void:
	var all := campaign.sim.events
	var fresh := all.slice(_seen_events)
	_seen_events = all.size()
	if not fresh.is_empty():
		world.on_events(fresh)
		audio.on_events(fresh, campaign.sim)
		labels.on_events(fresh)
		for e: Array in fresh:
			if e[0] == BattleSim.Ev.DEATH and e[2] < 0:
				viewers.on_death(e[1])
		hud.on_events(fresh)
		hints.on_events(fresh)
		_feel(fresh)
	while not campaign.new_unlocks.is_empty():
		banner.push(campaign.new_unlocks.pop_front())
		audio.play("unlock")


## Vibrations de la manette.
func _feel(events: Array) -> void:
	if not input.using_pad:
		return
	for e: Array in events:
		match int(e[0]):
			BattleSim.Ev.PARRY:
				input.rumble(0.4, 0.7, 0.18)
			BattleSim.Ev.HIT:
				if e[1] == campaign.sim.king:
					input.rumble(0.5, 0.3, 0.12)
			BattleSim.Ev.SWING:
				if e[4] in ["finish", "riposte", "heavy"]:
					input.rumble(0.3, 0.7 if e[4] == "heavy" else 0.5, 0.14)
			BattleSim.Ev.POWER:
				input.rumble(0.4, 0.8, 0.22)
			BattleSim.Ev.WARCRY, BattleSim.Ev.BOSS_CHARGE:
				input.rumble(0.3, 0.9, 0.35)


# ------------------------------------------------------------------ Réglages

func _apply_settings() -> void:
	audio.set_volumes(profile.settings.music, profile.settings.sfx)
	world.reduced_flash = profile.settings.reduced_flash
	world.shake = profile.settings.shake
	boon.calm = profile.settings.reduced_flash
	labels.mode = prefs.names
	labels.numbers = prefs.numbers


func _is_fullscreen() -> bool:
	return DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN


func _set_fullscreen(on: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_MAXIMIZED)
	prefs.store("fullscreen", on)


# ------------------------------------------------------------------ Mise au point

## La partie continue sur une copie du profil que rien n'écrit : ni record, ni exploit.
func _on_debug() -> void:
	if debug_used:
		return
	debug_used = true
	var ghost := Profile.load_from(data, "")
	ghost.totals = profile.totals.duplicate()
	ghost.done = profile.done.duplicate()
	ghost.best_score = profile.best_score
	ghost.best_wave = profile.best_wave
	ghost.settings = profile.settings
	campaign.profile = ghost
	hud.notice("MISE AU POINT", "Cette partie ne sera pas enregistrée.", UiKit.DIM, 2.0)


func _debug_text() -> String:
	return "%d images/s, simulation %.1f ms, %d ennemis%s" % [Engine.get_frames_per_second(), _step_ms, campaign.sim.foes, ", INVINCIBLE" if debug.invincible else ""]
