## Grille des exploits : fait ou à faire, progression, ce que chacun débloque.
class_name QuestsScreen
extends Control

signal closed

var _box: Control
var _back: Button
var _scroll: ScrollContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme
	hide()


## run : partie en cours, pour montrer l'avancement des exploits « dans une partie » ; null au titre.
func open(data: GameData, profile: Profile, run: Campaign = null) -> void:
	if _box:
		_box.free()
	_box = ColorRect.new()
	(_box as ColorRect).color = UiKit.STONE
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_box)
	var quests: Array = data.content.quests
	UiKit.band(_box, "EXPLOITS", 960, 12)
	UiKit.label(_box, "%d réussis sur %d. Chacun débloque définitivement une arme, une faveur, un pouvoir ou une construction." % [profile.done.size(), quests.size()],
			Rect2(0, 106, 1920, 34), 23, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER)
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(40, 150)
	_scroll.size = Vector2(1860, 916)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box.add_child(_scroll)
	var grid := Control.new()
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(grid)
	var rows := ceili(quests.size() / 4.0)
	# Cinq rangées tiennent à l'écran ; au-delà, la grille défile.
	var h := clampf((912.0 - 10.0 * (rows - 1)) / rows, 172.0, 200.0)
	grid.custom_minimum_size = Vector2(1840, rows * (h + 10.0) - 10.0)
	for i in quests.size():
		_cell(data, profile, run, quests[i], Rect2((i % 4) * 461, (i / 4) * (h + 10.0), 451, h), grid)
	_back = UiKit.button(_box, "Retour", Rect2(1620, 26, 259, 60), closed.emit, 26)
	show()
	_back.grab_focus()


func _cell(data: GameData, profile: Profile, run: Campaign, q: Dictionary, r: Rect2, grid: Control) -> void:
	var done := profile.done.has(q.id)
	var p := UiKit.panel(grid, r, "order_active" if done else "panel_light")
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	var reward := UiKit.reward(data, q)
	var pic := UiKit.picture(p, UiKit.icon(reward[2]), Rect2(22, 18, 64, 64))
	if not done:
		pic.modulate = Color(0.5, 0.47, 0.43)
	UiKit.label(p, q.name, Rect2(98, 14, r.size.x - 114, 32), 22, UiKit.CREAM, UiKit.black)
	UiKit.label(p, q.desc, Rect2(98, 42, r.size.x - 118, 56), 18, UiKit.CREAM if not done else UiKit.DIM, null, HORIZONTAL_ALIGNMENT_LEFT, true)
	UiKit.label(p, "%s : %s" % [reward[0], reward[1]], Rect2(26, r.size.y - 74, r.size.x - 46, 28), 19, UiKit.GOLD)
	if done:
		UiKit.label(p, "✓ Réussi", Rect2(26, r.size.y - 44, 200, 30), 20, UiKit.GOOD, UiKit.black)
		return
	var goal := float(q.value)
	var now := 0.0
	var note := ""
	if q.scope == "total":
		now = profile.totals.get(q.stat, 0.0)
	elif run:
		now = run.quest_value(q)
	else:
		note = "À réussir en une seule partie"
	if note != "":
		UiKit.label(p, note, Rect2(26, r.size.y - 44, r.size.x - 46, 30), 18, UiKit.DIM)
		return
	var back := ColorRect.new()
	back.color = UiKit.STONE
	back.position = Vector2(26, r.size.y - 34)
	back.size = Vector2(r.size.x - 200, 12)
	p.add_child(back)
	var fill := ColorRect.new()
	fill.color = UiKit.BRONZE
	fill.size = Vector2(back.size.x * clampf(now / goal, 0.0, 1.0), 12)
	back.add_child(fill)
	UiKit.label(p, "%s / %s" % [UiKit.grouped(int(now)), UiKit.grouped(int(goal))], Rect2(r.size.x - 176, r.size.y - 44, 154, 30), 20, UiKit.CREAM, UiKit.digits, HORIZONTAL_ALIGNMENT_RIGHT)


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_down", true) or event.is_action_pressed("ui_up", true)):
		_scroll.scroll_vertical += 120 if event.is_action_pressed("ui_down", true) else -120
		get_viewport().set_input_as_handled()


func focus_first() -> void:
	_back.grab_focus()
