## Titre : choix de l'arme, commencer, exploits, réglages, quitter.
class_name TitleScreen
extends Control

signal start
signal quests
signal options
signal quit
signal chosen
signal denied(reason: String)

const MENU := Rect2(112, 0, 400, 62)
const WEAPONS := Rect2(112, 868, 1696, 160)

var data: GameData
var profile: Profile
var input: PlayerInput

var _box: Control
var _cards := {}
var _first: Button
var _info: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme
	hide()


func open() -> void:
	if _box:
		_box.free()
	_cards.clear()
	_box = Control.new()
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_box)
	if ResourceLoader.exists("res://assets/title.png"):
		var art := TextureRect.new()
		art.texture = load("res://assets/title.png")
		art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.size = Vector2(1920, 1080)
		_box.add_child(art)
	_shade(Rect2(0, 0, 1000, 1080), Color(UiKit.STONE, 0.9), Color(UiKit.STONE, 0.0), false)
	_shade(Rect2(0, 660, 1920, 420), Color(UiKit.STONE, 0.0), Color(UiKit.STONE, 0.92), true)
	UiKit.label(_box, "MOLON LABE", Rect2(104, 70, 1200, 150), 124, UiKit.CREAM, UiKit.black)
	UiKit.label(_box, "Trois cents hoplites, un défilé, des vagues sans fin.", Rect2(112, 222, 900, 40), 28, UiKit.CREAM)
	var y := 306.0
	for b: Array in [["Commencer", start.emit], ["Exploits", quests.emit], ["Réglages", options.emit], ["Quitter", quit.emit]]:
		var btn := UiKit.button(_box, b[0], Rect2(MENU.position.x, y, MENU.size.x, MENU.size.y), b[1], 28)
		if y < 310.0:
			_first = btn
			btn.text = "Commencer"
			btn.add_theme_font_override("font", UiKit.black)
			btn.add_theme_stylebox_override("normal", UiKit.box(Color("6e1a17"), UiKit.GOLD, 3))
			btn.add_theme_stylebox_override("hover", UiKit.box(Color("8f2420"), UiKit.CREAM, 3))
		elif b[0] == "Exploits":
			btn.text = "Exploits : %d sur %d" % [profile.done.size(), data.content.quests.size()]
		y += 74.0
	if profile.best_score > 0:
		_shade(Rect2(96, y + 2, 640, 46), Color(UiKit.STONE, 0.9), Color(UiKit.STONE, 0.0), false)
		UiKit.label(_box, "Record : %s points, %s" % [UiKit.grouped(profile.best_score), UiKit.plural(profile.best_wave, "vague repoussée", "vagues repoussées")],
				Rect2(112, y + 8, 800, 34), 24, UiKit.CREAM)
	# Armes en une rangée au pied de l'image : l'éléphant et l'horizon restent dégagés.
	UiKit.label(_box, "L'arme du roi", Rect2(112, WEAPONS.position.y - 50, 568, 40), 28, UiKit.CREAM, UiKit.black)
	var ids: Array = data.content.weapons.keys()
	var step := (WEAPONS.size.x + 16.0) / ids.size()
	for i in ids.size():
		_weapon(ids[i], Rect2(WEAPONS.position.x + i * step, WEAPONS.position.y, step - 16.0, WEAPONS.size.y))
	_info = UiKit.label(_box, "", Rect2(400, WEAPONS.position.y - 46, 1408, 34), 20, UiKit.CREAM)
	_mark()
	show()
	_first.grab_focus()


func _shade(r: Rect2, from: Color, to: Color, vertical: bool) -> void:
	var g := Gradient.new()
	g.set_color(0, from)
	g.set_color(1, to)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_to = Vector2(0, 1) if vertical else Vector2(1, 0)
	var p := UiKit.picture(_box, t, r)
	p.stretch_mode = TextureRect.STRETCH_SCALE
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _weapon(id: String, r: Rect2) -> void:
	var weapon: Dictionary = data.content.weapons[id]
	var open_ := profile.is_unlocked("weapon", id)
	var b := UiKit.button(_box, "", r, _pick.bind(id))
	_cards[id] = b
	var w := r.size.x
	var pic := UiKit.picture(b, UiKit.icon(id), Rect2(14, 12, 64, 64))
	UiKit.label(b, weapon.name, Rect2(90, 12, w - 98, 32), 21, UiKit.CREAM if open_ else UiKit.DIM, UiKit.black)
	var tag := UiKit.label(b, "Verrouillée", Rect2(90, 44, w - 98, 28), 19, UiKit.ALERT, UiKit.black)
	var text := Rect2(16, 88, w - 28, 64)
	if open_:
		tag.name = "Tag"
		UiKit.label(b, weapon.desc, text, 20, UiKit.CREAM, null, HORIZONTAL_ALIGNMENT_LEFT, true)
	else:
		pic.modulate = Color(0.42, 0.4, 0.38)
		UiKit.label(b, profile.quest_for("weapon", id).desc, text, 19, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_LEFT, true)


func _mark() -> void:
	for id: String in _cards:
		var on: bool = profile.settings.weapon == id
		var b: Button = _cards[id]
		b.add_theme_stylebox_override("normal", UiKit.box(UiKit.STONE_HI if on else Color(UiKit.STONE_UP, 0.95), UiKit.GOLD if on else UiKit.EDGE, 4 if on else 2))
		var tag := b.get_node_or_null("Tag") as Label
		if tag:
			tag.text = "◆ Choisie" if on else "Choisir"
			tag.add_theme_color_override("font_color", UiKit.GOLD if on else UiKit.DIM)


func _pick(id: String) -> void:
	if not profile.is_unlocked("weapon", id):
		denied.emit("")
		_info.text = "Exploit requis : « %s ». %s" % [profile.quest_for("weapon", id).name, profile.quest_for("weapon", id).desc]
		return
	profile.settings.weapon = id
	profile.save()
	_info.text = ""
	_mark()
	chosen.emit()


func focus_first() -> void:
	_first.grab_focus()
