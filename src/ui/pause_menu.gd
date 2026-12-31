## Pause : reprendre, exploits, réglages, abandonner ; rappel des touches et état de la partie.
class_name PauseMenu
extends Control

signal resume
signal quests
signal options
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
	var left := UiKit.panel(_box, Rect2(200, 170, 480, 740))
	UiKit.label(left, "PAUSE", Rect2(0, 28, 480, 70), 54, UiKit.CREAM, UiKit.black, HORIZONTAL_ALIGNMENT_CENTER)
	UiKit.label(left, reason if reason != "" else "Vague %d, %d debout" % [maxi(c.wave, 1), c.sim.allies], Rect2(0, 100, 480, 34), 24, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER)
	var y := 166.0
	for b: Array in [["Reprendre", resume.emit], ["Exploits", quests.emit], ["Réglages", options.emit], ["Abandonner la partie", _abandon]]:
		var btn := UiKit.button(left, b[0], Rect2(50, y, 380, 64), b[1], 26)
		if y < 170.0:
			_first = btn
		_quit = btn
		y += 78.0
	UiKit.label(left, "Améliorations", Rect2(50, 494, 380, 30), 22, UiKit.GOLD, UiKit.black)
	var parts: PackedStringArray = []
	for id: String in c.levels:
		parts.append("%s %d" % [c.data.bal.upgrades[id].name, c.levels[id]])
	UiKit.label(left, ", ".join(parts), Rect2(50, 526, 400, 60), 20, UiKit.CREAM, null, HORIZONTAL_ALIGNMENT_LEFT, true)
	UiKit.label(left, "Faveurs", Rect2(50, 600, 380, 30), 22, UiKit.GOLD, UiKit.black)
	if c.boons.is_empty():
		UiKit.label(left, "Aucune pour l'instant", Rect2(50, 632, 400, 30), 20, UiKit.DIM)
	var k := 0
	for id: String in c.boons:
		var b: Dictionary = c.data.content.boons[id]
		var pic := UiKit.picture(left, UiKit.icon(id), Rect2(48 + (k % 8) * 49, 632 + (k / 8) * 34, 32, 32))
		pic.mouse_filter = Control.MOUSE_FILTER_STOP
		pic.tooltip_text = "%s : %s" % [b.name, b.desc]
		if c.boons[id] > 1:
			UiKit.label(left, "×%d" % c.boons[id], Rect2(pic.position + Vector2(16, 14), Vector2(32, 22)), 16, UiKit.GOLD, UiKit.black)
		k += 1
	var right := UiKit.panel(_box, Rect2(720, 170, 1000, 740))
	UiKit.label(right, "Commandes", Rect2(40, 28, 500, 44), 32, UiKit.CREAM, UiKit.black)
	UiKit.label(right, "Manette" if input.using_pad else "Clavier et souris", Rect2(560, 34, 400, 34), 22, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_RIGHT)
	y = 92.0
	for row: Array in [["move", "Marcher", ""], ["attack", "Frapper", "maintenir"], ["block", "Bouclier", "levé juste avant le coup : parade, l'attaquant est étourdi"],
			["dash", "Percée", "ruée qui repousse et blesse"]]:
		_row(right, y, input.label(row[0]), row[1], row[2])
		y += 56.0
	y += 8.0
	for o: Dictionary in UiKit.ORDERS:
		_row(right, y, input.label(o.id), o.name, o.tip)
		y += 56.0
	show()
	_first.grab_focus()


func _row(parent: Control, y: float, key: String, name_: String, tip: String) -> void:
	var cap := UiKit.panel(parent, Rect2(40, y, 164, 42), Color("a8966f"), UiKit.CREAM)
	UiKit.label(cap, key, Rect2(0, 5, 164, 32), 20, UiKit.STONE, UiKit.black, HORIZONTAL_ALIGNMENT_CENTER)
	UiKit.label(parent, name_, Rect2(224, y + 6, 150, 32), 23, UiKit.GOLD, UiKit.black)
	UiKit.label(parent, tip, Rect2(372, y + 9, 616, 32), 19, UiKit.CREAM)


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
