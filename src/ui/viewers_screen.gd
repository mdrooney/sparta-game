## Spectateurs : chaîne Twitch, consigne à lire à l'antenne, liste à coller, inscrits, affichage des noms.
## Aucun nom de spectateur n'est enregistré ; seule la chaîne l'est, dans les préférences.
class_name ViewersScreen
extends Control

signal closed
## Affichage des noms changé : à appliquer.
signal changed
## Bouton ou F9 : masquer ou montrer tous les noms.
signal mask

const ROWS := 12
const MODES := {"near": "Proches du roi et champions", "all": "Tous", "none": "Aucun"}

var viewers: Viewers
var chat: TwitchChat
var prefs: Prefs
var input: PlayerInput
var page := 0

var _box: Control
var _channel: LineEdit
var _link: Button
var _state: Label
var _list: TextEdit
var _result: Label
var _mode: Button
var _mask: Button
var _count: Label
var _rows: Array[Dictionary] = []     ## {box, name, what, button, login}
var _prev: Button
var _next: Button
var _page: Label
var _back: Button
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme
	hide()


func open() -> void:
	page = 0
	_rows.clear()
	if _box:
		_box.free()
	_box = ColorRect.new()
	(_box as ColorRect).color = UiKit.STONE
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_box)
	UiKit.band(_box, "SPECTATEURS", 960, 16)
	_back = UiKit.button(_box, "Retour", Rect2(1620, 30, 259, 60), closed.emit, 26)
	_build_chat(UiKit.panel(_box, Rect2(40, 126, 900, 404)))
	_build_list(UiKit.panel(_box, Rect2(40, 546, 900, 302)))
	_build_names(UiKit.panel(_box, Rect2(40, 864, 900, 192)))
	_build_roster(UiKit.panel(_box, Rect2(964, 126, 916, 930)))
	show()
	refresh()
	if input.using_pad:
		focus_first()


func _build_chat(p: Control) -> void:
	UiKit.label(p, "Chat Twitch", Rect2(32, 24, 400, 40), 30, UiKit.CREAM, UiKit.black)
	UiKit.label(p, "Lecture seule, sans compte ni mot de passe.", Rect2(400, 32, 468, 30), 20, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_RIGHT)
	_channel = LineEdit.new()
	_channel.position = Vector2(32, 78)
	_channel.size = Vector2(560, 58)
	_channel.placeholder_text = "Nom de la chaîne"
	_channel.max_length = 80
	_channel.text = prefs.channel
	_channel.text_submitted.connect(func(_s: String) -> void: _connect_chat())
	p.add_child(_channel)
	_link = UiKit.button(p, "", Rect2(608, 78, 260, 58), _toggle_chat, 24)
	_state = UiKit.label(p, "", Rect2(32, 146, 836, 32), 22, UiKit.DIM)
	var order := UiKit.panel(p, Rect2(32, 190, 836, 182), "panel_light")
	UiKit.label(order, "À dire à l'antenne", Rect2(0, 20, 836, 30), 20, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER)
	UiKit.label(order, "« Écrivez !300 dans le chat »", Rect2(0, 48, 836, 64), 46, UiKit.GOLD, UiKit.black, HORIZONTAL_ALIGNMENT_CENTER)
	UiKit.label(order, "Chacun reçoit un homme. S'il meurt, on réécrit !300. Pour partir : !quit", Rect2(0, 122, 836, 34), 21, UiKit.CREAM, null, HORIZONTAL_ALIGNMENT_CENTER)


func _build_list(p: Control) -> void:
	UiKit.label(p, "Ou une liste de noms", Rect2(32, 22, 500, 40), 28, UiKit.CREAM, UiKit.black)
	UiKit.label(p, "Réengagés d'eux-mêmes à chaque vague.", Rect2(440, 30, 428, 30), 20, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_RIGHT)
	_list = TextEdit.new()
	_list.position = Vector2(32, 70)
	_list.size = Vector2(836, 130)
	_list.placeholder_text = "Collez ici : un nom par ligne, ou séparés par des virgules"
	_list.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	p.add_child(_list)
	UiKit.button(p, "Inscrire la liste", Rect2(32, 214, 300, 58), _enlist, 24)
	_result = UiKit.label(p, "", Rect2(352, 226, 516, 34), 22, UiKit.GOOD)


func _build_names(p: Control) -> void:
	UiKit.label(p, "Noms au-dessus des hommes", Rect2(32, 30, 400, 36), 24, UiKit.CREAM, UiKit.black)
	_mode = UiKit.button(p, "", Rect2(448, 22, 420, 56), _cycle, 22)
	UiKit.label(p, "Tout masquer, aussi avec F9", Rect2(32, 112, 400, 36), 24, UiKit.CREAM, UiKit.black)
	_mask = UiKit.button(p, "", Rect2(448, 104, 420, 56), mask.emit, 22)


func _build_roster(p: Control) -> void:
	UiKit.label(p, "Inscrits", Rect2(32, 24, 300, 40), 30, UiKit.CREAM, UiKit.black)
	_count = UiKit.label(p, "", Rect2(300, 32, 584, 30), 22, UiKit.GOLD, null, HORIZONTAL_ALIGNMENT_RIGHT)
	for k in ROWS:
		var row := UiKit.panel(p, Rect2(32, 78 + k * 62, 852, 58), "panel_light")
		var r := {"box": row, "login": ""}
		r.name = UiKit.label(row, "", Rect2(20, 12, 410, 34), 23, UiKit.CREAM, UiKit.names)
		(r.name as Label).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		r.what = UiKit.label(row, "", Rect2(430, 15, 240, 30), 19, UiKit.DIM)
		r.button = UiKit.button(row, "Retirer", Rect2(690, 7, 146, 44), _remove.bind(k), 20)
		_rows.append(r)
	_prev = UiKit.button(p, "Précédents", Rect2(32, 840, 200, 56), _turn.bind(-1), 22)
	_page = UiKit.label(p, "", Rect2(240, 854, 120, 30), 22, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER)
	_next = UiKit.button(p, "Suivants", Rect2(368, 840, 200, 56), _turn.bind(1), 22)
	UiKit.button(p, "Oublier tous les noms", Rect2(584, 840, 300, 56), _forget, 21)


# ------------------------------------------------------------------ État

func advance(dt: float) -> void:
	if not visible:
		return
	_t -= dt
	if _t <= 0.0:
		refresh()


func refresh() -> void:
	_t = 0.3
	var on := chat.state != TwitchChat.State.OFF
	_link.text = "Déconnecter" if on else "Connecter"
	_state.text = {TwitchChat.State.ON: "● ", TwitchChat.State.CONNECTING: "… ", TwitchChat.State.RETRY: "! ", TwitchChat.State.OFF: "○ "}[chat.state] + chat.text()
	_state.add_theme_color_override("font_color", UiKit.GOOD if chat.state == TwitchChat.State.ON else UiKit.ALERT if chat.state == TwitchChat.State.RETRY else UiKit.DIM)
	_mode.text = MODES[prefs.names]
	_mask.text = "Noms masqués : montrer" if viewers.hidden else "Masquer tous les noms"
	var all := viewers.roster()
	var pages := maxi(ceili(all.size() / float(ROWS)), 1)
	page = clampi(page, 0, pages - 1)
	_count.text = "Personne pour l'instant" if all.is_empty() else "%d au combat, %d en attente" % [viewers.count(), viewers.waiting()]
	_page.text = "%d / %d" % [page + 1, pages]
	_prev.disabled = page == 0
	_next.disabled = page >= pages - 1
	for k in ROWS:
		var r := _rows[k]
		var at := page * ROWS + k
		r.box.visible = at < all.size()
		if at >= all.size():
			r.login = ""
			continue
		var e := all[at]
		r.login = e.login
		r.name.text = "Nom masqué" if viewers.hidden else e.name
		r.what.text = "Au combat" if e.man >= 0 else "En attente" if e.waiting else "Tombé, à réinscrire"
		r.what.add_theme_color_override("font_color", UiKit.GOOD if e.man >= 0 else UiKit.DIM)


# ------------------------------------------------------------------ Actions

func _toggle_chat() -> void:
	if chat.state != TwitchChat.State.OFF:
		chat.close()
		refresh()
	else:
		_connect_chat()


func _connect_chat() -> void:
	if chat.connect_to(_channel.text):
		_channel.text = chat.channel
		prefs.store("channel", chat.channel)
	refresh()


func _enlist() -> void:
	var n := viewers.add_list(_list.text)
	_result.text = "%s" % UiKit.plural(n, "nom inscrit", "noms inscrits") if n > 0 else "Aucun nouveau nom dans la liste"
	_result.add_theme_color_override("font_color", UiKit.GOOD if n > 0 else UiKit.ALERT)
	if n > 0:
		_list.text = ""
	refresh()


func _cycle() -> void:
	prefs.store("names", Prefs.NAMES[(Prefs.NAMES.find(prefs.names) + 1) % Prefs.NAMES.size()])
	changed.emit()
	refresh()


func _remove(k: int) -> void:
	if _rows[k].login != "":
		viewers.remove(_rows[k].login)
		refresh()
		if input.using_pad and not _rows[k].box.visible:
			_back.grab_focus()


func _turn(by: int) -> void:
	page += by
	refresh()
	if input.using_pad and (_prev if by < 0 else _next).disabled:
		_back.grab_focus()


func _forget() -> void:
	viewers.clear()
	refresh()


func focus_first() -> void:
	_back.grab_focus()
