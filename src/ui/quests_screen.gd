## Grille des exploits : fait ou à faire, progression, ce que chacun débloque.
class_name QuestsScreen
extends Control

signal closed

var _box: Control
var _back: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme
	hide()


## run : partie en cours, pour montrer l'avancement des exploits « dans une partie » ; null au titre.
func open(data: GameData, profile: Profile, run: Campaign = null) -> void:
	if _box:
		_box.free()
	_box = ColorRect.new()
	(_box as ColorRect).color = Color(UiKit.STONE, 0.97)
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_box)
	var quests: Array = data.content.quests
	UiKit.label(_box, "EXPLOITS", Rect2(40, 28, 700, 70), 54, UiKit.CREAM, UiKit.black)
	UiKit.label(_box, "%d réussis sur %d. Chacun débloque définitivement une arme, une faveur ou une construction." % [profile.done.size(), quests.size()],
			Rect2(42, 96, 1300, 34), 24, UiKit.DIM)
	var rows := ceili(quests.size() / 4.0)
	var h := minf(200.0, (900.0 - 14.0 * (rows - 1)) / rows)
	for i in quests.size():
		_cell(data, profile, run, quests[i], Rect2(40 + (i % 4) * 463, 150 + (i / 4) * (h + 14.0), 449, h))
	_back = UiKit.button(_box, "Retour", Rect2(1620, 40, 259, 60), closed.emit, 26)
	show()
	_back.grab_focus()


func _cell(data: GameData, profile: Profile, run: Campaign, q: Dictionary, r: Rect2) -> void:
	var done := profile.done.has(q.id)
	var p := UiKit.panel(_box, r, UiKit.GOLD if done else UiKit.EDGE, UiKit.STONE_HI if done else UiKit.STONE_UP)
	var reward := UiKit.reward(data, q)
	var pic := UiKit.picture(p, UiKit.icon(reward[2]), Rect2(14, 14, 64, 64))
	if not done:
		pic.modulate = Color(0.5, 0.47, 0.43)
	UiKit.label(p, q.name, Rect2(92, 10, r.size.x - 100, 32), 22, UiKit.CREAM, UiKit.black)
	UiKit.label(p, q.desc, Rect2(92, 40, r.size.x - 104, 56), 19, UiKit.CREAM if not done else UiKit.DIM, null, HORIZONTAL_ALIGNMENT_LEFT, true)
	UiKit.label(p, "%s : %s" % [reward[0], reward[1]], Rect2(16, r.size.y - 74, r.size.x - 30, 28), 19, UiKit.GOLD)
	if done:
		UiKit.label(p, "✓ Réussi", Rect2(16, r.size.y - 42, 200, 30), 20, UiKit.GOOD, UiKit.black)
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
		UiKit.label(p, note, Rect2(16, r.size.y - 42, r.size.x - 30, 30), 18, UiKit.DIM)
		return
	var back := ColorRect.new()
	back.color = UiKit.STONE
	back.position = Vector2(16, r.size.y - 32)
	back.size = Vector2(r.size.x - 190, 12)
	p.add_child(back)
	var fill := ColorRect.new()
	fill.color = UiKit.BRONZE
	fill.size = Vector2(back.size.x * clampf(now / goal, 0.0, 1.0), 12)
	back.add_child(fill)
	UiKit.label(p, "%s / %s" % [UiKit.grouped(int(now)), UiKit.grouped(int(goal))], Rect2(r.size.x - 170, r.size.y - 42, 154, 30), 20, UiKit.CREAM, UiKit.digits, HORIZONTAL_ALIGNMENT_RIGHT)


func focus_first() -> void:
	_back.grab_focus()
