## Pause : reprendre, exploits, spectateurs, réglages, abandonner ; touches, améliorations, faveurs et build.
class_name PauseMenu
extends Control

signal resume
signal quests
signal options
signal audience
signal give_up

var _box: Control
var _first: Button
var _quit: Button
var _armed := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme
	hide()


func open(c: Campaign, input: PlayerInput, reason := "") -> void:
	_armed = false
	if _box:
		_box.free()
	_box = ColorRect.new()
	(_box as ColorRect).color = Color(0.05, 0.035, 0.025, 0.78)
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_box)
	var left := UiKit.panel(_box, Rect2(160, 60, 500, 960))
	UiKit.label(left, "PAUSE", Rect2(0, 30, 500, 70), 54, UiKit.CREAM, UiKit.black, HORIZONTAL_ALIGNMENT_CENTER)
	UiKit.label(left, reason if reason != "" else "Vague %d, %d debout" % [maxi(c.wave, 1), c.sim.allies], Rect2(0, 100, 500, 34), 24, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER)
	var y := 150.0
	for b: Array in [["Reprendre", resume.emit], ["Exploits", quests.emit], ["Spectateurs", audience.emit], ["Réglages", options.emit], ["Abandonner la partie", _abandon]]:
		var btn := UiKit.button(left, b[0], Rect2(50, y, 400, 62), b[1], 26)
		if y < 155.0:
			_first = UiKit.primary(btn)
		_quit = btn
		y += 72.0
	UiKit.label(left, "Améliorations", Rect2(50, 528, 400, 30), 22, UiKit.GOLD, UiKit.black)
	var parts: PackedStringArray = []
	for id: String in c.levels:
		parts.append("%s %d" % [c.data.bal.upgrades[id].name, c.levels[id]])
	UiKit.label(left, ", ".join(parts), Rect2(50, 560, 410, 60), 20, UiKit.CREAM, null, HORIZONTAL_ALIGNMENT_LEFT, true)
	UiKit.label(left, "Faveurs", Rect2(50, 634, 400, 30), 22, UiKit.GOLD, UiKit.black)
	if c.boons.is_empty():
		UiKit.label(left, "Aucune pour l'instant", Rect2(50, 668, 400, 30), 20, UiKit.DIM)
	BuildStrip.boon_icons(left, c, Vector2(50, 672), 8)
	var right := UiKit.panel(_box, Rect2(690, 60, 1070, 830))
	UiKit.label(right, "Commandes", Rect2(40, 26, 500, 44), 32, UiKit.CREAM, UiKit.black)
	UiKit.label(right, "Manette" if input.using_pad else "Clavier et souris", Rect2(630, 34, 400, 34), 22, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_RIGHT)
	y = 80.0
	for row: Array in [["move", "Marcher", ""], ["attack", "Frapper", "maintenir : deux coups, puis le coup de grâce"], ["heavy", "Charger", "maintenir, puis relâcher à pleine charge"],
			["block", "Bouclier", "levé juste avant le coup : parade, puis riposte en frappant"], ["dash", "Percée", "ruée qui repousse et blesse"],
			["power1", "Pouvoir 1", _power(c, 0, input)], ["power2", "Pouvoir 2", _power(c, 1, input)]]:
		_row(right, y, input.label(row[0]), row[1], row[2])
		y += 51.0
	y += 6.0
	for o: Dictionary in UiKit.ORDERS:
		_row(right, y, input.label(o.id), o.name, o.tip)
		y += 51.0
	BuildStrip.summary(_box, c, Rect2(690, 906, 1070, 114))
	show()
	_first.grab_focus()


func _power(c: Campaign, i: int, input: PlayerInput) -> String:
	if i >= c.sim.powers.size():
		return "à choisir après une vague"
	return c.data.content.powers[c.sim.powers[i].id].name + ("" if input.using_pad else ", aussi au bouton latéral de la souris")


func _row(parent: Control, y: float, key: String, name_: String, tip: String) -> void:
	var cap := UiKit.panel(parent, Rect2(40, y, 164, 42), "keycap")
	UiKit.label(cap, key, Rect2(0, 4, 164, 32), 20, UiKit.STONE, UiKit.black, HORIZONTAL_ALIGNMENT_CENTER)
	UiKit.label(parent, name_, Rect2(224, y + 6, 150, 32), 23, UiKit.GOLD, UiKit.black)
	UiKit.label(parent, tip, Rect2(372, y + 9, 680, 32), 19, UiKit.CREAM)


## Deux appuis pour abandonner.
func _abandon() -> void:
	if _armed:
		give_up.emit()
		return
	_armed = true
	_quit.text = "Confirmer l'abandon"
	_quit.add_theme_color_override("font_color", UiKit.ALERT)


func focus_first() -> void:
	_first.grab_focus()
