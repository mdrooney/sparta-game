## Podium de fin de vague : les trois meilleurs tueurs, gros et clair, lisible dans une vidéo compressée. Passable.
class_name PodiumScreen
extends Control

signal done
signal step_shown(place: int)

const LOCK := 0.5
const SHOWN := 4.0
const FLOOR := 886.0              ## bas des marches
const ZOOM := 3
const MAN := 6.0                  ## agrandissement des soldats
## Zones de repli, en pixels source, si l'image manque.
const PLAIN: Array[Dictionary] = [{"width": 164, "height": 124, "stand": [82, 3], "text": [13, 43, 138, 68]}, {"width": 156, "height": 100, "stand": [78, 3], "text": [13, 43, 130, 44]},
		{"width": 156, "height": 90, "stand": [78, 3], "text": [13, 43, 130, 34]}]
## Par place : centre et instant d'apparition (troisième, deuxième, puis premier).
const PLACES: Array[Dictionary] = [{"x": 960.0, "at": 0.55}, {"x": 450.0, "at": 0.28}, {"x": 1470.0, "at": 0.04}]
## Par place : nom, tués, total (taille, puis ligne de base dans la zone de texte).
const WORDS: Array[Array] = [[[50, 54], [84, 130], [26, 186]], [[42, 42], [50, 90], [22, 120]], [[38, 34], [40, 70], [20, 94]]]

var campaign: Campaign
var input: PlayerInput
var age := 0.0
var _next := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()


## Faux s'il n'y a personne à montrer.
func open(c: Campaign) -> bool:
	campaign = c
	age = 0.0
	_next = 0
	visible = not (c.report.get("podium", []) as Array).is_empty()
	queue_redraw()
	return visible


func advance(dt: float) -> void:
	if not visible:
		return
	age += dt
	var n: int = campaign.report.podium.size()
	while _next < n and age >= float(PLACES[n - 1 - _next].at):
		step_shown.emit(n - 1 - _next)
		_next += 1
	queue_redraw()
	if age > SHOWN:
		_leave()


func _leave() -> void:
	if visible:
		hide()
		done.emit()


func skip() -> void:
	if visible and age >= LOCK:
		_leave()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		skip()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_accept") or event.is_action_pressed("dash")) and not frozen:
		get_viewport().set_input_as_handled()
		skip()


## Vrai pendant le menu pause.
var frozen := false


static func _ease(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return 1.0 - pow(1.0 - t, 3.0)


func _draw() -> void:
	if campaign == null:
		return
	draw_rect(Rect2(0, 0, 1920, 1080), Color(0.05, 0.035, 0.025, 0.80 * _ease(age / 0.25)))
	var title := "LES HÉROS DE LA VAGUE %d" % campaign.report.wave
	var w := ceilf((UiKit.black.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 50).x + 150.0) / 16.0) * 16.0
	draw_style_box(UiKit.skin("title_band"), Rect2(960 - w * 0.5, 24, w, 88))
	UiKit.text(self, UiKit.black, title, Vector2(960, 86), 50, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 0)
	var list: Array = campaign.report.podium
	for k in list.size():
		var k_in := _ease((age - float(PLACES[k].at)) / 0.3)
		if k_in > 0.0:
			_place(k, list[k], k_in)
	_king(_ease((age - 0.9) / 0.3))
	if age >= LOCK:
		UiKit.text(self, UiKit.bold, "%s : continuer" % ("A" if input.using_pad else "Clic ou Espace"), Vector2(960, 1056), 22, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER, 6)


func _place(k: int, e: Dictionary, k_in: float) -> void:
	var d: Dictionary = UiKit.spec("podium_%d" % (k + 1))
	if d.is_empty():
		d = PLAIN[k]
	var size_ := Vector2(d.width, d.height) * ZOOM
	var at := Vector2(float(PLACES[k].x) - size_.x * 0.5, FLOOR - size_.y + (1.0 - k_in) * 90.0).round()
	if k == 0 and e.alive:
		for r in 12: # gloire derrière le premier
			var a := r / 12.0 * TAU + age * 0.15
			var c := Vector2(at.x + size_.x * 0.5, at.y - 120.0)
			draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(a - 0.09), sin(a - 0.09)) * 300.0, c + Vector2(cos(a + 0.09), sin(a + 0.09)) * 300.0]), Color(UiKit.GOLD, 0.10 * k_in))
	var step := UiKit.art("podium_%d" % (k + 1), ZOOM)
	if step:
		draw_texture(step, at, Color(1, 1, 1, k_in))
	else:
		draw_style_box(UiKit.skin("panel_light"), Rect2(at, size_))
		UiKit.text(self, UiKit.black, str(k + 1), at + Vector2(size_.x * 0.5, 100), 60, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 0)
	var zone := Rect2(at + Vector2(d.text[0], d.text[1]) * ZOOM, Vector2(d.text[2], d.text[3]) * ZOOM)
	var x := zone.get_center().x
	var w: Array = WORDS[k]
	var name_ := UiKit.shorten(UiKit.names, UiKit.man(campaign.data, e.id), zone.size.x - 20.0, 20)
	UiKit.text(self, UiKit.names, name_, Vector2(x, zone.position.y + w[0][1]), UiKit.fit_size(UiKit.names, name_, zone.size.x - 20.0, w[0][0], 20), UiKit.GOLD if k == 0 else UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 0)
	var shown := roundi(float(e.kills) * _ease((age - float(PLACES[k].at) - 0.1) / 0.5))
	var big: int = w[1][0]
	var word := " tué" if e.kills == 1 else " tués"
	var half := UiKit.digits.get_string_size(str(e.kills), HORIZONTAL_ALIGNMENT_LEFT, -1, big).x + UiKit.black.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, big * 2 / 3).x
	UiKit.text(self, UiKit.digits, str(shown), Vector2(x - half * 0.5, zone.position.y + w[1][1]), big, UiKit.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 0)
	UiKit.text(self, UiKit.black, word, Vector2(x + half * 0.5, zone.position.y + w[1][1]), big * 2 / 3, UiKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 0)
	UiKit.text(self, UiKit.bold, "%s au total" % UiKit.grouped(e.total), Vector2(x, zone.position.y + w[2][1]), w[2][0], UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 0)
	var galons: int = mini(campaign.sim.galons[e.id], 3)
	if galons > 0: # sur la pierre, à gauche du numéro
		_badge("rank_%d" % galons, Vector2(at.x + 84.0, zone.position.y - 12.0), 3)
	_man(e, at + Vector2(d.stand[0], float(d.stand[1]) + 2.0) * ZOOM, k_in)


## Le soldat debout sur sa marche ; au-dessus, sa couronne, ou la mention de sa mort.
func _man(e: Dictionary, feet: Vector2, k_in: float) -> void:
	var t := UiKit.likeness(e.id)
	if t == null:
		return
	var s := t.get_size() * MAN
	draw_texture_rect(t, Rect2((feet - Vector2(s.x * 0.5, s.y)).round(), s), false, Color(1, 1, 1, k_in) if e.alive else Color(0.46, 0.50, 0.66, 0.9 * k_in))
	var y := feet.y - s.y - 6.0
	if not e.alive:
		UiKit.text(self, UiKit.black, "Tombé au combat", Vector2(feet.x, y), 28, Color(UiKit.ALERT, k_in), HORIZONTAL_ALIGNMENT_CENTER, 9)
	elif e.champion:
		y -= _badge("laurel_small", Vector2(feet.x, y), 4)
		UiKit.text(self, UiKit.black, "Champion", Vector2(feet.x, y), 28, Color(UiKit.GOLD, k_in), HORIZONTAL_ALIGNMENT_CENTER, 9)


func _badge(name: String, bottom: Vector2, zoom: int) -> float:
	var t := UiKit.art(name, zoom)
	if t == null:
		UiKit.diamond(self, bottom - Vector2(0, 14), 12.0, UiKit.GOLD)
		return 32.0
	draw_texture(t, (bottom - Vector2(t.get_width() * 0.5, t.get_height())).round())
	return t.get_height() + 6.0


func _king(k_in: float) -> void:
	if k_in <= 0.0:
		return
	var r: Dictionary = campaign.report
	var s := "Le roi : %s sur %s (%d %%)" % [UiKit.plural(int(r.king_kills), "tué", "tués"), UiKit.grouped(int(r.kills)), roundi(100.0 * r.king_kills / maxf(r.kills, 1.0))]
	var at := Rect2(560, 914, 800, 100)
	draw_style_box(UiKit.skin("panel_light"), at)
	UiKit.text(self, UiKit.black, UiKit.fr(s), Vector2(960, 952), 28, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 0)
	UiKit.gauge(self, "bar_fury", Rect2(590, 968, 740, 28), float(r.king_kills) / maxf(r.kills, 1.0) * k_in, "fill_fury_full", UiKit.GOLD)
