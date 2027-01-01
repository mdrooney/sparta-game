## Réglages : volumes, flashs réduits, secousses, chiffres de dégâts, plein écran. Appliqués aussitôt ; profil ou préférences de la machine.
class_name SettingsPanel
extends Control

signal changed
signal fullscreen(on: bool)
signal closed

var profile: Profile
var prefs: Prefs

var _box: Control
var _first: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme
	hide()


func open(p: Profile, full: bool) -> void:
	profile = p
	if _box:
		_box.free()
	_box = ColorRect.new()
	(_box as ColorRect).color = Color(0.05, 0.035, 0.025, 0.8)
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_box)
	var panel := UiKit.panel(_box, Rect2(560, 180, 800, 720))
	UiKit.label(panel, "RÉGLAGES", Rect2(0, 30, 800, 60), 44, UiKit.CREAM, UiKit.black, HORIZONTAL_ALIGNMENT_CENTER)
	_first = _slider(panel, "Musique", "music", 120)
	_slider(panel, "Bruitages", "sfx", 194)
	_toggle(panel, "Flashs réduits", "Atténue les éclats lumineux", profile.settings.reduced_flash, 280, func(on: bool) -> void: _store("reduced_flash", on))
	_toggle(panel, "Secousses de l'écran", "Lors des chocs et des charges", profile.settings.shake, 360, func(on: bool) -> void: _store("shake", on))
	_toggle(panel, "Chiffres de dégâts", "Pour les gros coups du roi", prefs.numbers, 440, func(on: bool) -> void:
		prefs.store("numbers", on)
		changed.emit())
	_toggle(panel, "Plein écran", "Aussi avec F11", full, 520, func(on: bool) -> void: fullscreen.emit(on))
	UiKit.button(panel, "Retour", Rect2(270, 622, 260, 60), closed.emit, 26)
	show()
	_first.grab_focus()


func _slider(parent: Control, text: String, key: String, y: float) -> HSlider:
	UiKit.label(parent, text, Rect2(60, y, 260, 40), 26)
	var value := UiKit.label(parent, "", Rect2(650, y, 90, 40), 24, UiKit.GOLD, UiKit.digits, HORIZONTAL_ALIGNMENT_RIGHT)
	var s := HSlider.new()
	s.position = Vector2(320, y + 2)
	s.size = Vector2(320, 36)
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = profile.settings[key]
	parent.add_child(s)
	var show_value := func(v: float) -> void: value.text = "%d %%" % roundi(v * 100.0)
	show_value.call(s.value)
	s.value_changed.connect(func(v: float) -> void:
		show_value.call(v)
		_store(key, v))
	return s


func _toggle(parent: Control, text: String, sub: String, on: bool, y: float, action: Callable) -> void:
	UiKit.label(parent, text, Rect2(60, y, 440, 36), 26)
	UiKit.label(parent, sub, Rect2(60, y + 34, 440, 28), 18, UiKit.DIM)
	var b := UiKit.button(parent, "Oui" if on else "Non", Rect2(600, y + 4, 140, 52), Callable(self, "_nothing"), 24)
	b.toggle_mode = true
	b.button_pressed = on
	b.toggled.connect(func(v: bool) -> void:
		b.text = "Oui" if v else "Non"
		action.call(v))


func _nothing() -> void:
	pass


func _store(key: String, value: Variant) -> void:
	profile.settings[key] = value
	profile.save()
	changed.emit()


func focus_first() -> void:
	_first.grab_focus()
