## Récapitulatif de fin : score, tués, pertes par vague, exploits, et la stèle des 300 noms.
class_name EndScreen
extends Control

signal again
signal title

const LOCK := 0.8
const LINE := 34.0

var campaign: Campaign
var input: PlayerInput
var age := 0.0

var _box: Control
var _first: Button
var _scroll: ScrollContainer
var _stele: Control
var _rows: Array[Dictionary] = []     ## {id, wave, king}
var _auto := true
var _at := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme
	hide()


## note : partie non enregistrée. placed : constructions posées, par genre.
func open(c: Campaign, record: bool, placed: Dictionary, unsaved: bool) -> void:
	campaign = c
	age = 0.0
	_auto = true
	_at = 0.0
	if _box:
		_box.free()
	_box = ColorRect.new()
	(_box as ColorRect).color = Color(0.06, 0.045, 0.035, 0.93)
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_box)
	var s := c.sim
	var survivors := s.allies > 0
	UiKit.label(_box, "LE DÉFILÉ EST TOMBÉ" if not survivors else "LE DÉFILÉ EST ABANDONNÉ", Rect2(40, 26, 1240, 76), 56, UiKit.CREAM, UiKit.black)
	UiKit.label(_box, "à la vague %d, après %s repoussée%s" % [c.wave, UiKit.plural(int(s.stats.get("waves", 0.0)), "vague", "vagues"), "s" if s.stats.get("waves", 0.0) >= 2.0 else ""],
			Rect2(42, 98, 1240, 40), 28, UiKit.GOLD)
	_tiles(record, unsaved)
	_kills()
	_facts(placed)
	_losses()
	_build()
	_unlocks()
	_names()
	_first = UiKit.button(_box, "Rejouer", Rect2(1330, 986, 270, 66), _leave.bind(again), 28)
	UiKit.primary(_first)
	UiKit.button(_box, "Titre", Rect2(1610, 986, 270, 66), _leave.bind(title), 28)
	show()
	_first.grab_focus()


## Les clics de la bataille ne ferment pas le récapitulatif.
func _leave(which: Signal) -> void:
	if age >= LOCK:
		which.emit()


func focus_first() -> void:
	_first.grab_focus()


func _heading(text: String, at: Vector2) -> void:
	UiKit.label(_box, text, Rect2(at, Vector2(600, 32)), 24, UiKit.GOLD, UiKit.black)


func _tiles(record: bool, unsaved: bool) -> void:
	var s := campaign.sim
	var minutes := 0.0
	for h in campaign.history:
		minutes += h.time
	var best := "Nouveau record !" if record else "Record : %s" % UiKit.grouped(campaign.profile.best_score)
	if unsaved:
		best = "Mise au point : non enregistrée"
	var x := 40.0
	for t: Array in [["Score", UiKit.grouped(campaign.score()), best, record and not unsaved],
			["Ennemis tués", UiKit.grouped(int(s.stats.get("kills", 0.0))), "en %s" % UiKit.clock(minutes), false],
			["Par le roi", UiKit.grouped(int(s.stats.get("king_kills", 0.0))), "%d %% du total" % roundi(100.0 * s.stats.get("king_kills", 0.0) / maxf(s.stats.get("kills", 0.0), 1.0)), false]]:
		var p := UiKit.panel(_box, Rect2(x, 148, 290, 132), "order_active" if t[3] else "panel_light")
		UiKit.label(p, t[0], Rect2(28, 14, 240, 28), 20, UiKit.DIM)
		UiKit.label(p, t[1], Rect2(28, 34, 250, 60), 42, UiKit.CREAM, UiKit.digits)
		UiKit.label(p, t[2], Rect2(28, 88, 250, 30), 17, UiKit.GOLD if t[3] else UiKit.DIM)
		x += 300.0
	_best()


## Le meilleur des trois cents, rois exclus : portrait, nom, tués.
func _best() -> void:
	var i := campaign.best_soldier()
	var p := UiKit.panel(_box, Rect2(940, 148, 340, 132), "order_active")
	p.draw.connect(func() -> void:
		UiKit.fit(p, UiKit.likeness(i), Rect2(10, 12, 84, 108))
		UiKit.text(p, UiKit.bold, "Meilleur des trois cents", Vector2(104, 34), 18, UiKit.DIM, HORIZONTAL_ALIGNMENT_LEFT, 0)
		var n := UiKit.shorten(UiKit.names, UiKit.man(campaign.data, i), 222.0, 13)
		UiKit.text(p, UiKit.names, n, Vector2(104, 68), UiKit.fit_size(UiKit.names, n, 222.0, 26, 13), UiKit.GOLD, HORIZONTAL_ALIGNMENT_LEFT, 0)
		UiKit.text(p, UiKit.black, UiKit.plural(campaign.sim.kills[i], "tué", "tués"), Vector2(104, 104), 26, UiKit.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 0))


func _build() -> void:
	_heading("Votre build", Vector2(40, 762))
	BuildStrip.summary(_box, campaign, Rect2(40, 796, 800, 108))
	var p := UiKit.panel(_box, Rect2(850, 796, 430, 108), "panel_light")
	if campaign.boons.is_empty():
		UiKit.label(p, "Aucune faveur", Rect2(0, 38, 430, 30), 20, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER)
	# Deux rangées, resserrées si les faveurs sont nombreuses.
	var per := maxi(ceili(campaign.boons.size() / 2.0), 8)
	BuildStrip.boon_icons(p, campaign, Vector2(14, 14), per, Vector2(minf(50.0, 400.0 / per), 42))


func _kills() -> void:
	_heading("Ennemis tués", Vector2(40, 296))
	var list: Array = []
	for id in campaign.sim.enemy_ids:
		var n := int(campaign.sim.stats.get("kills_" + id, 0.0))
		if n > 0:
			list.append([id, n])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	if list.is_empty():
		UiKit.label(_box, "Aucun", Rect2(40, 334, 300, 30), 22, UiKit.DIM)
	for i in list.size():
		var at := Vector2(40 + (i % 2) * 300, 330 + (i / 2) * 44)
		var pic := UiKit.picture(_box, UiKit.portrait(list[i][0]), Rect2(at.x, at.y, 44, 42))
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		UiKit.label(_box, UiKit.grouped(list[i][1]), Rect2(at.x + 50, at.y + 6, 62, 30), 22, UiKit.CREAM, UiKit.digits, HORIZONTAL_ALIGNMENT_RIGHT)
		UiKit.label(_box, UiKit.enemy(list[i][0], list[i][1]), Rect2(at.x + 122, at.y + 7, 180, 30), 19, UiKit.DIM)


func _facts(placed: Dictionary) -> void:
	_heading("Faits d'armes", Vector2(680, 296))
	var s := campaign.sim
	var walls := int(s.stats.get("walls_built", 0.0))
	var lines: Array = [["Rois tombés", str(s.fallen.filter(func(f: Dictionary) -> bool: return f.king).size())],
			["Parades", str(int(s.stats.get("parries", 0.0)))], ["Cris de guerre", str(int(s.stats.get("warcries", 0.0)))],
			["Murs dressés", str(walls) if walls == 0 else "%d, dont %d en bataille" % [walls, int(s.stats.get("walls_battle", 0.0))]],
			["Pieux, fosses d'huile", "%d, %d" % [placed.get("stakes", 0), placed.get("oil", 0)]]]
	var best := {}
	for h in campaign.history:
		if best.is_empty() or float(h.kills) / (h.losses + 1) > float(best.kills) / (best.losses + 1):
			best = h
	if not best.is_empty():
		lines.append(["Plus belle vague", "la %de : %d tués, %s" % [best.wave, best.kills, UiKit.plural(best.losses, "perte", "pertes")] if best.wave > 1 else "la 1re : %d tués, %s" % [best.kills, UiKit.plural(best.losses, "perte", "pertes")]])
	var y := 332.0
	for l: Array in lines:
		UiKit.label(_box, l[0], Rect2(680, y, 250, 30), 20, UiKit.DIM)
		UiKit.label(_box, l[1], Rect2(900, y, 380, 30), 20, UiKit.CREAM, UiKit.black, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 36.0


## Pertes par vague : une barre par vague, valeur au-dessus.
func _losses() -> void:
	_heading("Hommes tombés, vague par vague", Vector2(40, 562))
	var chart := Control.new()
	chart.position = Vector2(40, 594)
	chart.size = Vector2(1240, 160)
	chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(chart)
	chart.draw.connect(func() -> void:
		var hist := campaign.history
		if hist.is_empty():
			return
		var top := 1
		for h in hist:
			top = maxi(top, h.losses)
		var step := minf(1240.0 / hist.size(), 96.0)
		var base := 130.0
		chart.draw_rect(Rect2(0, base, 1240, 2), UiKit.EDGE)
		for i in hist.size():
			var h: Dictionary = hist[i]
			var x := i * step
			var tall := roundf(100.0 * h.losses / top)
			chart.draw_rect(Rect2(x + 4, base - tall, step - 8, tall), UiKit.CARMINE)
			if step >= 30.0 or h.losses == top:
				UiKit.text(chart, UiKit.digits, str(h.losses), Vector2(x + step * 0.5, base - tall - 7), 18, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 0)
			if step >= 26.0 or i % 5 == 0:
				UiKit.text(chart, UiKit.bold, str(h.wave), Vector2(x + step * 0.5, base + 26), 18, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER, 0))


func _unlocks() -> void:
	_heading("Exploits réussis pendant cette partie", Vector2(40, 916))
	var list := campaign.unlocked_now
	if list.is_empty():
		UiKit.label(_box, "Aucun cette fois. La liste est au titre, dans « Exploits ».", Rect2(40, 954, 1200, 32), 22, UiKit.DIM)
	var shown := mini(list.size(), 6)
	for i in shown:
		var reward := UiKit.reward(campaign.data, list[i])
		var p := UiKit.panel(_box, Rect2(40 + (i % 3) * 418, 950 + (i / 3) * 62, 404, 58), "panel_light")
		if i == 5 and list.size() > 6:
			UiKit.label(p, "et %d autres" % (list.size() - 5), Rect2(20, 4, 370, 28), 19, UiKit.CREAM, UiKit.black)
			UiKit.label(p, "à voir au titre, dans « Exploits »", Rect2(20, 29, 370, 28), 18, UiKit.DIM)
			break
		UiKit.picture(p, UiKit.icon(reward[2]), Rect2(18, 13, 32, 32))
		UiKit.label(p, list[i].name, Rect2(66, 4, 330, 28), 19, UiKit.CREAM, UiKit.black)
		UiKit.label(p, reward[1], Rect2(66, 29, 330, 28), 18, UiKit.GOLD)


func _names() -> void:
	var s := campaign.sim
	_rows.clear()
	for f in s.fallen:
		_rows.append({"id": f.id, "wave": f.wave, "king": f.king})
	for i in BattleSim.FOE:
		if s.alive[i]:
			_rows.append({"id": i, "wave": 0, "king": i == s.king})
	var p := UiKit.panel(_box, Rect2(1330, 26, 550, 940))
	UiKit.label(p, "LES TROIS CENTS", Rect2(0, 20, 550, 44), 32, UiKit.CREAM, UiKit.black, HORIZONTAL_ALIGNMENT_CENTER)
	UiKit.label(p, "dans l'ordre où ils sont tombés", Rect2(0, 62, 550, 30), 20, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER)
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(20, 104)
	_scroll.size = Vector2(516, 816)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(_scroll)
	_stele = Control.new()
	_stele.custom_minimum_size = Vector2(500, _rows.size() * LINE + 20.0)
	_stele.mouse_filter = Control.MOUSE_FILTER_PASS
	_stele.draw.connect(_draw_names)
	_scroll.add_child(_stele)
	_scroll.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _stele.queue_redraw())
	_scroll.gui_input.connect(func(e: InputEvent) -> void: _auto = _auto and not e is InputEventMouseButton)
	_scroll.get_v_scroll_bar().gui_input.connect(func(e: InputEvent) -> void: _auto = _auto and not e is InputEventMouseButton)


## Seules les lignes visibles sont dessinées.
func _draw_names() -> void:
	var from := maxi(int(_scroll.scroll_vertical / LINE) - 1, 0)
	var last_wave := -1
	for i in range(from, mini(from + 27, _rows.size())):
		var r := _rows[i]
		var y := i * LINE + 26.0
		if i > 0:
			last_wave = _rows[i - 1].wave
		if r.wave != last_wave and i > 0:
			_stele.draw_rect(Rect2(8, i * LINE, 480, 1), UiKit.EDGE)
		var viewer := UiKit.is_viewer(r.id)
		if viewer:
			UiKit.diamond(_stele, Vector2(16, y - 7), 6.0, UiKit.GOLD)
		var font: Font = UiKit.names if viewer else UiKit.black if r.king else UiKit.bold
		UiKit.text(_stele, font, UiKit.shorten(font, UiKit.man(campaign.data, r.id), 320.0, 22), Vector2(30 if viewer else 12, y), 22, UiKit.GOLD if r.king else UiKit.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 0)
		UiKit.text(_stele, UiKit.bold, ("roi, " if r.king else "") + ("vague %d" % r.wave if r.wave > 0 else "debout"), Vector2(484, y), 19, UiKit.DIM, HORIZONTAL_ALIGNMENT_RIGHT, 0)


func advance(dt: float) -> void:
	if not visible:
		return
	age += dt
	var stick := PlayerInput.stick("aim").y
	if stick != 0.0:
		_auto = false
		_scroll.scroll_vertical += int(stick * 900.0 * dt)
	elif _auto and age > 2.0:
		_at += 26.0 * dt
		_scroll.scroll_vertical = int(_at)
