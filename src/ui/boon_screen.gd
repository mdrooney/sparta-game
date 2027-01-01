## Choix après une vague : faveurs (rareté, dieu, serment) ou pouvoir du roi. Relancer, bannir, passer.
## Les cartes se dévoilent une à une ; un verrou court évite de prendre la première par accident.
class_name BoonScreen
extends Control

signal taken(id: String, slot: int)
signal skipped
signal rerolled
signal banished
signal denied(reason: String)
## Une carte vient de se retourner : rareté de 0 à 3.
signal revealed(rarity: int)

const LOCK := 0.6
const STAGGER := 0.14
const FLIP := 0.24
## Durée de l'éclat, par rareté.
const SHINE: Array[float] = [0.0, 0.25, 0.4, 0.6]
const CARD_Y := 122.0
const INFO_Y := 660.0
const ROW_Y := 776.0
## Zones de la carte, en pixels source ; celles du manifest passent devant.
const ZONES := {"canvas": [238, 276], "card": [14, 24, 210, 240], "icon": [87, 49, 64, 64], "title": [32, 122, 174, 20], "text": [38, 150, 162, 58], "foot": [30, 212, 178, 18],
		"rarity": [71, 236, 96, 14], "god": [33, 41, 32, 32], "key": [186, 43, 18, 18]}

var campaign: Campaign
var input: PlayerInput
var age := 0.0
## Sans éclat lumineux (réglage « flashs réduits »).
var calm := false
## Vrai pendant le menu pause : rien ne se choisit.
var frozen := false
## Mode bannir : la carte choisie est bannie au lieu d'être prise.
var banning := false
## Nouveau pouvoir choisi alors que les deux cases sont prises : on demande laquelle céder.
var swapping := ""

var _real := 0.0
var _cards: Array[Button] = []
var _infos: Array[Control] = []
var _rarity: Array[int] = []
var _seen := 0
var _reroll: Button
var _ban: Button
var _skip: Button
var _why := ""
var _why_t := 0.0
var _help: Label
var _box: Control
var _fx: Control
var _swap: Control
var _swap_first: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.035, 0.025, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	hide()


func is_power() -> bool:
	return campaign.offer_kind == "power"


func open(c: Campaign) -> void:
	campaign = c
	age = 0.0
	_real = 0.0
	_seen = 0
	_why_t = 0.0
	banning = false
	_build()
	show()
	advance(0.0)
	if input.using_pad:
		focus_first()


func _build() -> void:
	var c := campaign
	if _box: # encore en train d'émettre le clic qui rouvre l'écran : libéré à la fin de l'image
		_box.hide()
		_box.queue_free()
	_swap = null
	swapping = ""
	_cards.clear()
	_infos.clear()
	_rarity.clear()
	_box = Control.new()
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	UiKit.band(_box, "UN POUVOIR POUR LE ROI" if is_power() else "UNE FAVEUR DES DIEUX", 960, 10)
	var losses := int(c.report.get("losses", 0))
	var sub := "Vague %d repoussée. %s debout, %s." % [c.wave, UiKit.grouped(c.sim.allies), UiKit.plural(losses, "tombé", "tombés") if losses > 0 else "aucune perte"]
	if c.picks_left > 1:
		sub += " Ensuite : %s." % ("encore une faveur" if c.picks_left == 2 else "encore %d faveurs" % (c.picks_left - 1))
	sub += "   Bronze : %s" % UiKit.grouped(int(c.bronze))
	UiKit.label(_box, sub, Rect2(0, 100, 1920, 34), 24, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER)
	var n := c.offer.size()
	var step := 490.0 if n < 4 else 460.0
	_fx = Control.new()
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.draw.connect(_draw_fx)
	_box.add_child(_fx) # derrière les cartes
	for i in n:
		_card(c.offer[i], i, Vector2(960.0 + (i - (n - 1) * 0.5) * step, CARD_Y))
	_controls()
	BuildStrip.panel(_box, c, Rect2(152, 868, 1616, 204))


func _zone(rarity: int, key: String) -> Rect2:
	var z: Array = UiKit.spec("card_" + UiKit.RARITY_IDS[rarity]).get(key, ZONES[key])
	return Rect2(z[0], z[1], z[2], z[3]) if z.size() > 3 else Rect2(0, 0, z[0], z[1])


func _card(id: String, i: int, top: Vector2) -> void:
	var rarity := campaign.offer_rarity[i] if i < campaign.offer_rarity.size() else 0
	_rarity.append(rarity)
	var canvas := _zone(rarity, "canvas").size * 2.0
	var body := _zone(rarity, "card")
	var origin := (top - Vector2(canvas.x * 0.5, 0)).round()
	var card := UiKit.button(_box, "", Rect2(origin + body.position * 2.0, body.size * 2.0), _pick.bind(i))
	for state: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		card.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	card.add_theme_stylebox_override("focus", UiKit.skin("card_focus"))
	card.pivot_offset = body.size
	_cards.append(card)
	var art := UiKit.art("card_" + UiKit.RARITY_IDS[rarity])
	if art:
		UiKit.picture(card, art, Rect2(-body.position * 2.0, canvas))
	else:
		var flat := UiKit.panel(card, Rect2(Vector2.ZERO, body.size * 2.0))
		flat.add_theme_stylebox_override("panel", UiKit.box(UiKit.STONE, UiKit.RARITY_COLORS[rarity], 3 + rarity * 2))
		flat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var at := func(key: String) -> Rect2:
		var z := _zone(rarity, key)
		return Rect2((z.position - body.position) * 2.0, z.size * 2.0)
	UiKit.picture(card, UiKit.icon(id), at.call("icon"))
	var table: Dictionary = campaign.data.content.powers if is_power() else campaign.data.content.boons
	var title: Rect2 = at.call("title")
	_middle(UiKit.label(card, table[id].name, title, UiKit.fit_size(UiKit.black, table[id].name, title.size.x, 32), UiKit.CREAM, UiKit.black, HORIZONTAL_ALIGNMENT_CENTER))
	var words := UiKit.fr(String(table[id].desc) if is_power() else campaign.boon_text(id, rarity))
	UiKit.label(card, words, at.call("text"), 23 if words.length() < 76 else 21, UiKit.CREAM, null, HORIZONTAL_ALIGNMENT_CENTER, true)
	_middle(UiKit.label(card, String(campaign.data.content.rarities[rarity].name).to_upper(), at.call("rarity"), 20, UiKit.RARITY_COLORS[rarity], UiKit.black, HORIZONTAL_ALIGNMENT_CENTER))
	var oath := _reached(id, rarity)
	_middle(UiKit.label(card, _foot(id, rarity), at.call("foot"), 21, UiKit.GOLD if not oath.is_empty() or is_power() else UiKit.DIM, UiKit.black, HORIZONTAL_ALIGNMENT_CENTER))
	var top_marks := Control.new()
	top_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var key: Rect2 = at.call("key")
	var god: Rect2 = at.call("god")
	top_marks.draw.connect(func() -> void:
		UiKit.keycap(top_marks, key.position, str(i + 1), 22)
		if not is_power() and campaign.data.content.boons.has(id):
			UiKit.medal(top_marks, campaign.data, campaign.data.content.boons[id].god, god.get_center(), 64.0))
	card.add_child(top_marks)
	var info := UiKit.panel(_box, Rect2(top.x - 214, INFO_Y, 428, 106), "panel_light")
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_infos.append(info)
	_info(info, id, oath)


static func _middle(l: Label) -> void:
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _points(id: String, rarity: int) -> Vector2i:
	var have := int(campaign.points.get(campaign.data.content.boons[id].god, 0))
	return Vector2i(have, have + int(campaign.data.content.rarities[rarity].points))


## Serment que la carte ferait atteindre ; {} si aucun.
func _reached(id: String, rarity: int) -> Dictionary:
	if is_power():
		return {}
	var p := _points(id, rarity)
	for o: Dictionary in campaign.data.content.gods[campaign.data.content.boons[id].god].oaths:
		if p.x < int(o.at) and p.y >= int(o.at):
			return o
	return {}


func _foot(id: String, rarity: int) -> String:
	if not is_power():
		var p := _points(id, rarity)
		return "%s %d → %d%s" % [campaign.data.content.gods[campaign.data.content.boons[id].god].name, p.x, p.y, " : serment !" if not _reached(id, rarity).is_empty() else ""]
	var gain := int(campaign.data.content.rarities[rarity].levels)
	var level := campaign.power_level(id)
	if level > 0:
		return "Niveau %d → %d" % [level, level + gain]
	return "%s, niveau %d" % ["Échange" if campaign.sim.powers.size() >= 2 else "Nouveau", gain]


## Sous la carte : ce que le serment changerait, ce qui est déjà acquis ; pour un pouvoir, sa recharge et ses niveaux.
func _info(p: Control, id: String, oath: Dictionary) -> void:
	var c := campaign
	var head := ""
	var body := ""
	var color := UiKit.DIM
	if is_power():
		var d: Dictionary = c.data.content.powers[id]
		var gain: String = "+%d %% de dégâts" % roundi(float(c.data.bal.king.power_level) * 100.0) if d.has("damage") else ""
		if UiKit.POWER_GAIN.has(id):
			gain = UiKit.POWER_GAIN[id] if gain == "" else gain + ", " + UiKit.POWER_GAIN[id]
		head = "Recharge : %d s" % int(d.cooldown)
		body = "Par niveau : %s." % gain
		if c.power_level(id) == 0 and c.sim.powers.size() >= 2:
			body = "Cède une de vos deux cases, mais garde la moitié de ses niveaux."
		elif c.power_level(id) == 0:
			head += "   Touche : %s" % input.label("power%d" % (c.sim.powers.size() + 1))
	elif not oath.is_empty():
		head = "Serment %s" % UiKit.of(c.data.content.gods[c.data.content.boons[id].god].name)
		body = oath.desc
		color = UiKit.GOLD
		if int(c.boons.get(id, 0)) > 0:
			head += "   (déjà prise ×%d)" % c.boons[id]
	elif int(c.boons.get(id, 0)) > 0:
		head = "Déjà acquis (×%d)" % c.boons[id]
		body = c.boon_total_text(id)
	else:
		head = "Nouvelle faveur"
		body = "%s, %s." % [c.data.content.gods[c.data.content.boons[id].god].name, String(c.data.content.gods[c.data.content.boons[id].god].style).to_lower()]
	UiKit.label(p, head, Rect2(20, 10, 392, 28), 20, color, UiKit.black)
	UiKit.label(p, UiKit.fr(body), Rect2(20, 38, 392, 62), 19, UiKit.CREAM, null, HORIZONTAL_ALIGNMENT_LEFT, true)


func _controls() -> void:
	var c := campaign
	var cost := c.reroll_cost()
	_ban = null
	var row: Array = [["Relancer : %d bronze" % cost, "reroll", _on_reroll, c.bronze >= cost]]
	if not is_power():
		row.append(["Bannir : reste %d" % c.banishes, "banish", _toggle_ban, c.banishes > 0])
	row.append(["Passer : +%d bronze" % int(c.data.bal.camp.skip_bronze), "bronze", _on_skip, true])
	for k in row.size():
		var b := UiKit.button(_box, "", Rect2(960.0 + (k - (row.size() - 1) * 0.5) * 416.0 - 198.0, ROW_Y, 396, 60), row[k][2])
		UiKit.picture(b, UiKit.icon(row[k][1]), Rect2(30, 14, 32, 32))
		_middle(UiKit.label(b, row[k][0], Rect2(74, 0, 312, 60), 23, UiKit.CREAM if row[k][3] else UiKit.DIM, UiKit.black))
		match row[k][1]:
			"reroll":
				_reroll = b
			"banish":
				_ban = b
			_:
				_skip = b
	_help = UiKit.label(_box, "", Rect2(0, 838, 1920, 30), 20, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER)


# ------------------------------------------------------------------ Temps

func _shown_at(i: int) -> float:
	return 0.05 + i * STAGGER


## Fin du dévoilement, éclat de la dernière carte compris.
func _reveal_end() -> float:
	var end := 0.0
	for i in _rarity.size():
		end = maxf(end, _shown_at(i) + FLIP + SHINE[_rarity[i]] * 0.5)
	return end


func locked() -> bool:
	return _real < LOCK or age < _reveal_end()


func advance(dt: float) -> void:
	if not visible:
		return
	age += dt
	_real += dt
	for i in _cards.size():
		var k := clampf((age - _shown_at(i)) / FLIP, 0.0, 1.0)
		var soft := 1.0 - pow(1.0 - k, 3.0)
		var card := _cards[i]
		_infos[i].modulate.a = soft
		# La carte se retourne : sa largeur s'ouvre, puis elle rebondit à peine.
		card.scale = Vector2(maxf(0.02, soft), 1.0) * (1.0 + 0.05 * sin(k * PI)) if k < 1.0 else Vector2.ONE
		var tone := Color(0.74, 0.72, 0.70) if locked() else Color.WHITE
		if banning:
			tone = Color(1.0, 0.62, 0.55)
		elif not locked() and (card.is_hovered() or card.has_focus()):
			tone = Color(1.14, 1.12, 1.08)
		tone.a = 1.0 if k > 0.0 else 0.0 # invisible, mais pas cachée : elle garde le focus de la manette
		card.modulate = tone
		if k > 0.0 and i >= _seen:
			_seen = i + 1
			revealed.emit(_rarity[i])
	_fx.queue_redraw()
	_why_t -= dt
	var help := ""
	if _why_t > 0.0:
		help = _why
	elif locked():
		help = ""
	elif banning:
		help = "Choisissez la faveur à bannir pour toute la partie. %s : annuler" % ("B" if input.using_pad else "Clic droit")
	elif input.using_pad:
		help = "Croix ou stick pour choisir, A pour prendre"
	else:
		help = "Clic, ou touches 1 à %d.   R : relancer%s" % [_cards.size(), ".   X : bannir" if _ban else ""]
	_help.text = help
	_help.add_theme_color_override("font_color", UiKit.ALERT if _why_t > 0.0 or banning else UiKit.DIM)


## Éclats derrière et autour des cartes, à la mesure de leur rareté.
func _draw_fx() -> void:
	for i in _cards.size():
		var r := _rarity[i]
		var t := age - _shown_at(i)
		var c := _cards[i].position + _cards[i].size * 0.5
		if t > FLIP * 0.5 and (_cards[i].is_hovered() or banning) and not locked():
			_fx.draw_style_box(UiKit.skin("card_focus"), Rect2(_cards[i].position, _cards[i].size).grow(2.0))
		if r == 0 or t < 0.0:
			continue
		var color := UiKit.RARITY_COLORS[r]
		if r == 3: # rayons qui restent
			for k in 14:
				var a := k / 14.0 * TAU + age * 0.12
				var far := 380.0 * minf(t / 0.3, 1.0)
				_fx.draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(a - 0.07), sin(a - 0.07)) * far, c + Vector2(cos(a + 0.07), sin(a + 0.07)) * far]), Color(color, 0.16))
		var k_ := t / (FLIP + SHINE[r])
		if k_ >= 1.0:
			continue
		var wide := 1.0 - pow(1.0 - k_, 2.0)
		if not calm:
			for ring in 6: # halo en couches : pas de bord net
				_fx.draw_rect(Rect2(c - _cards[i].size * 0.5, _cards[i].size).grow(8.0 + (8.0 + 7.0 * wide) * ring), Color(color, 0.11 * (1.0 - k_)))
		for k in [0, 8, 16, 26][r]: # losanges projetés
			var a: float = k * 2.399 + i
			var far := (150.0 + 60.0 * fposmod(k * 0.618, 1.0)) + 150.0 * wide
			UiKit.diamond(_fx, c + Vector2(cos(a) * far, sin(a) * far * 1.15), 9.0 * (1.0 - k_) + 2.0, Color(color, 1.0 - k_))


# ------------------------------------------------------------------ Choix

func focus_first() -> void:
	if _swap:
		_swap_first.grab_focus()
	elif not _cards.is_empty():
		_cards[0].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or frozen:
		return
	if (swapping != "" or banning) and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("block")):
		get_viewport().set_input_as_handled()
		_cancel()
		return
	if not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.physical_keycode
	for i in 4:
		if key == KEY_1 + i or key == KEY_KP_1 + i:
			get_viewport().set_input_as_handled()
			if swapping != "":
				_swap_with(i)
			else:
				_pick(i)
			return
	if swapping == "" and key == KEY_R:
		get_viewport().set_input_as_handled()
		_on_reroll()
	elif swapping == "" and key == KEY_X and _ban:
		get_viewport().set_input_as_handled()
		_toggle_ban()


func _cancel() -> void:
	banning = false
	swapping = ""
	if _swap:
		_swap.hide()
		_swap.queue_free()
		_swap = null
	if input.using_pad:
		focus_first()


## Un clic pendant le dévoilement l'achève, sans rien prendre.
func _hurry() -> bool:
	if not locked():
		return false
	if _real > 0.2:
		age = maxf(age, _reveal_end())
	return true


func _pick(i: int) -> void:
	if not visible or frozen or swapping != "" or i >= campaign.offer.size() or _hurry():
		return
	var id := campaign.offer[i]
	if banning:
		if campaign.banish(id):
			banished.emit()
			open(campaign)
		else:
			_deny("Aucune autre faveur à proposer")
	elif is_power() and campaign.power_level(id) == 0 and campaign.sim.powers.size() >= 2:
		_ask_slot(id)
	else:
		taken.emit(id, 0)


func _ask_slot(id: String) -> void:
	swapping = id
	_swap = ColorRect.new()
	(_swap as ColorRect).color = Color(0.04, 0.03, 0.02, 0.82)
	_swap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box.add_child(_swap)
	var p := UiKit.panel(_swap, Rect2(540, 300, 840, 430))
	UiKit.label(p, "%s : quelle case céder ?" % campaign.data.content.powers[id].name, Rect2(20, 34, 800, 50), 34, UiKit.CREAM, UiKit.black, HORIZONTAL_ALIGNMENT_CENTER)
	for k in 2:
		var old := campaign.sim.powers[k]
		var b := UiKit.button(p, "", Rect2(50 + k * 380, 106, 360, 196), _swap_with.bind(k))
		UiKit.picture(b, UiKit.icon(old.id), Rect2(148, 20, 64, 64))
		UiKit.label(b, campaign.data.content.powers[old.id].name, Rect2(10, 94, 340, 36), 26, UiKit.CREAM, UiKit.black, HORIZONTAL_ALIGNMENT_CENTER)
		UiKit.label(b, "Niveau %d, touche %s" % [old.level, input.label("power%d" % (k + 1))], Rect2(10, 132, 340, 30), 21, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER)
		if k == 0:
			_swap_first = b
	UiKit.button(p, "Revenir aux cartes", Rect2(260, 334, 320, 60), _cancel, 24)
	if input.using_pad:
		focus_first()


func _swap_with(slot: int) -> void:
	if swapping == "" or slot > 1 or frozen:
		return
	var id := swapping
	swapping = ""
	taken.emit(id, slot)


func _deny(why: String) -> void:
	_why = why
	_why_t = 2.0
	denied.emit(why)


func _on_reroll() -> void:
	if frozen or _hurry():
		return
	var why := UiKit.missing(campaign.reroll_cost(), campaign.bronze, "bronze")
	if why != "":
		_deny(why)
	elif campaign.reroll():
		rerolled.emit()
		open(campaign)


func _toggle_ban() -> void:
	if frozen or _hurry():
		return
	if campaign.banishes <= 0:
		_deny("Plus de bannissement pour cette partie")
		return
	banning = not banning
	if banning and input.using_pad:
		focus_first()


func _on_skip() -> void:
	if not frozen and not _hurry():
		skipped.emit()
