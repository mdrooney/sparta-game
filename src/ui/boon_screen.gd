## Faveur des dieux : trois cartes, une relance payante, un court verrou contre les clics accidentels.
class_name BoonScreen
extends Control

signal taken(id: String)
signal rerolled
signal denied(reason: String)

const LOCK := 0.6
const CARD := Vector2(420, 400)

var campaign: Campaign
var input: PlayerInput
var age := 0.0

var _cards: Array[Button] = []
var _reroll: Button
var _why := ""
var _why_t := 0.0
var _wait: ColorRect
var _help: Label
var _box: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.035, 0.025, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	hide()


func open(c: Campaign) -> void:
	campaign = c
	age = 0.0
	_why_t = 0.0
	if _box:
		_box.free()
	_cards.clear()
	_box = Control.new()
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	UiKit.label(_box, "UNE FAVEUR DES DIEUX", Rect2(0, 190, 1920, 80), 62, UiKit.CREAM, UiKit.black, HORIZONTAL_ALIGNMENT_CENTER)
	UiKit.label(_box, "Vague %d repoussée. %s debout, %s." % [c.wave, UiKit.grouped(c.sim.allies),
			UiKit.plural(int(c.report.get("losses", 0)), "tombé", "tombés") if int(c.report.get("losses", 0)) > 0 else "aucune perte"], Rect2(0, 272, 1920, 40), 28, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER)
	var n := c.offer.size()
	var x := 960.0 - (n * CARD.x + (n - 1) * 40.0) * 0.5
	for i in n:
		_card(c.offer[i], i, Vector2(x + i * (CARD.x + 40.0), 344))
	var cost := int(c.data.bal.camp.reroll_cost)
	_reroll = UiKit.button(_box, "Demander d'autres faveurs : %d bronze (vous en avez %s)" % [cost, UiKit.grouped(int(c.bronze))],
			Rect2(560, 800, 800, 60), _on_reroll, 24)
	if c.bronze < cost:
		_reroll.add_theme_color_override("font_color", UiKit.DIM)
	_wait = ColorRect.new()
	_wait.color = UiKit.GOLD
	_wait.position = Vector2(760, 886)
	_box.add_child(_wait)
	_help = UiKit.label(_box, "", Rect2(0, 900, 1920, 34), 22, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER)
	show()
	advance(0.0)
	if input.using_pad:
		focus_first()


func _card(id: String, i: int, at: Vector2) -> void:
	var b: Dictionary = campaign.data.content.boons[id]
	var card := UiKit.button(_box, "", Rect2(at, CARD), _pick.bind(i))
	_cards.append(card)
	var bar := ColorRect.new()
	bar.color = UiKit.BRONZE
	bar.position = Vector2(2, 2)
	bar.size = Vector2(CARD.x - 4, 8)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(bar)
	UiKit.picture(card, UiKit.icon(id), Rect2(CARD.x * 0.5 - 64, 34, 128, 128))
	UiKit.label(card, b.name, Rect2(16, 180, CARD.x - 32, 44), 32, UiKit.CREAM, UiKit.black, HORIZONTAL_ALIGNMENT_CENTER)
	UiKit.label(card, UiKit.fr(b.desc), Rect2(32, 236, CARD.x - 64, 100), 24, UiKit.CREAM, null, HORIZONTAL_ALIGNMENT_CENTER, true)
	var have := int(campaign.boons.get(id, 0))
	UiKit.label(card, "Nouvelle" if have == 0 else "Déjà %d sur %d" % [have, int(b.max)], Rect2(24, CARD.y - 48, 260, 30), 20, UiKit.DIM)
	UiKit.label(card, str(i + 1), Rect2(CARD.x - 74, CARD.y - 58, 50, 44), 34, UiKit.GOLD, UiKit.black, HORIZONTAL_ALIGNMENT_RIGHT)


func locked() -> bool:
	return age < LOCK


func focus_first() -> void:
	if not _cards.is_empty():
		_cards[0].grab_focus()


func advance(dt: float) -> void:
	if not visible:
		return
	age += dt
	var k := clampf(age / LOCK, 0.0, 1.0)
	_wait.visible = locked()
	_wait.size = Vector2(400 * k, 6)
	for c in _cards:
		c.modulate = Color(0.62, 0.6, 0.58) if locked() else Color.WHITE
	_why_t -= dt
	_help.add_theme_color_override("font_color", UiKit.ALERT if _why_t > 0.0 else UiKit.DIM)
	_help.text = _why if _why_t > 0.0 else "" if locked() else ("Stick ou croix pour choisir, A pour prendre" if input.using_pad else "Clic, ou touches 1, 2, 3")


## Vrai pendant le menu pause : les touches 1, 2, 3 ne choisissent rien.
var frozen := false


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or frozen:
		return
	for i in 3:
		if event.is_action_pressed(PlayerInput.POSTURES[i]):
			get_viewport().set_input_as_handled()
			_pick(i)


func _pick(i: int) -> void:
	if locked() or not visible or i >= campaign.offer.size():
		return
	taken.emit(campaign.offer[i])


func _on_reroll() -> void:
	if locked():
		return
	var why := UiKit.missing(campaign.data.bal.camp.reroll_cost, campaign.bronze, "bronze")
	if why != "":
		_why = why
		_why_t = 2.0
		denied.emit(why)
	elif campaign.reroll():
		rerolled.emit()
		open(campaign)
