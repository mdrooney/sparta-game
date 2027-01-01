## Le camp entre deux vagues : bilan, soins, améliorations, constructions à placer, vague suivante.
## Le terrain reste visible entre les deux bandeaux.
class_name CampScreen
extends Control

signal start_wave
## Achat réussi : "heal", "repair", "upgrade".
signal bought(kind: String)
signal built
signal denied(reason: String)
signal audience

const TOP := 14.0
const TOP_H := 282.0
const UP_H := 174.0             ## améliorations ; le build tient dessous
const LOW := 940.0
const LOW_H := 128.0
const PAD_SPEED := 16.0

var campaign: Campaign
var world: WorldView
var input: PlayerInput
var placing := ""
## Point visé pendant une pose, en unités du terrain.
var spot := Vector2.ZERO
var spent := false
var advice := false             ## premier camp : une ligne d'explication

var _box: Control
var _live := {}                 ## nom → contrôle mis à jour
var _refresh_t := 0.0
var _confirm: PanelContainer
var _toast := ""
var _toast_t := 0.0
var _overlay: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiKit.theme
	hide()


func open(c: Campaign) -> void:
	campaign = c
	placing = ""
	spent = false
	_toast_t = 0.0
	if _box:
		_box.free()
	_live.clear()
	_box = Control.new()
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_build_report()
	_build_upgrades()
	BuildStrip.summary(_box, c, Rect2(428, TOP + UP_H + 6.0, 850, TOP_H - UP_H - 6.0))
	UiKit.button(_box, "Spectateurs", Rect2(1288, TOP + UP_H + 6.0, 204, TOP_H - UP_H - 6.0), audience.emit, 22)
	_build_preview()
	_build_low()
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	_box.add_child(_overlay)
	_build_confirm()
	show()
	refresh()
	if input.using_pad:
		focus_first()


func close() -> void:
	cancel()
	hide()


func focus_first() -> void:
	if _confirm.visible:
		(_live.confirm_no as Button).grab_focus()
	elif placing == "":
		(_live.go as Button).grab_focus()


# ------------------------------------------------------------------ Construction de l'écran

func _build_report() -> void:
	var r := campaign.report
	var p := UiKit.panel(_box, Rect2(16, TOP, 400, TOP_H), "panel_light")
	UiKit.label(p, "VAGUE %d REPOUSSÉE" % campaign.wave, Rect2(18, 12, 370, 34), 26, UiKit.GOLD, UiKit.black)
	_live.count = UiKit.label(p, "", Rect2(18, 44, 190, 80), 66, UiKit.CREAM, UiKit.digits)
	UiKit.label(p, "debout sur %d" % int(campaign.data.bal.ally.count), Rect2(170, 88, 220, 28), 22, UiKit.DIM)
	var losses := int(r.get("losses", 0))
	UiKit.label(p, "Aucune perte" if losses == 0 else UiKit.plural(losses, "homme tombé", "hommes tombés"), Rect2(18, 128, 370, 26), 21, UiKit.GOOD if losses == 0 else UiKit.ALERT)
	UiKit.label(p, "%s   +%d bois" % [UiKit.plural(int(r.get("kills", 0)), "ennemi tué", "ennemis tués"), int(r.get("wood", 0))], Rect2(18, 156, 370, 26), 21, UiKit.CREAM)
	var x := 18.0
	for id: String in ["bronze", "corpses", "wood"]:
		UiKit.picture(p, UiKit.icon(id), Rect2(x, 198, 32, 32))
		_live[id] = UiKit.label(p, "", Rect2(x + 38, 196, 90, 34), 27, UiKit.CREAM, UiKit.digits)
		UiKit.label(p, {"bronze": "Bronze", "corpses": "Corps", "wood": "Bois"}[id], Rect2(x, 234, 110, 24), 18, UiKit.DIM)
		x += 126.0


func _build_upgrades() -> void:
	var ids: Array = campaign.data.bal.upgrades.keys()
	var w := (1064.0 - 10.0 * (ids.size() - 1)) / ids.size()
	for i in ids.size():
		var id: String = ids[i]
		var u: Dictionary = campaign.data.bal.upgrades[id]
		var b := UiKit.button(_box, "", Rect2(428 + i * (w + 10.0), TOP, w, UP_H), _upgrade.bind(id))
		_live["up_" + id] = b
		UiKit.picture(b, UiKit.icon(id), Rect2(12, 12, 64, 64))
		UiKit.label(b, u.name, Rect2(82, 14, w - 86, 28), UiKit.fit_size(UiKit.black, u.name, w - 94.0, 21), UiKit.CREAM, UiKit.black)
		_live["lv_" + id] = UiKit.label(b, "", Rect2(82, 42, w - 86, 26), 19, UiKit.GOLD)
		UiKit.label(b, UiKit.fr(u.desc), Rect2(16, 80, w - 26, 76), 17, UiKit.CREAM, null, HORIZONTAL_ALIGNMENT_LEFT, true)
		var coin := UiKit.picture(b, UiKit.icon("bronze"), Rect2(w - 108, UP_H - 46, 32, 32))
		_live["coin_" + id] = coin
		_live["cost_" + id] = UiKit.label(b, "", Rect2(w - 74, UP_H - 48, 62, 36), 24, UiKit.CREAM, UiKit.digits)


func _build_preview() -> void:
	var comp := campaign.preview()
	var next := campaign.wave + 1
	var boss := campaign.sim.is_boss_wave(next)
	var p := UiKit.panel(_box, Rect2(1504, TOP, 400, TOP_H), "panel_light")
	UiKit.label(p, "VAGUE %d%s" % [next, " : BOSS" if boss else ""], Rect2(18, 12, 370, 34), 26, UiKit.ALERT if boss else UiKit.GOLD, UiKit.black)
	var tip := ""
	var i := 0
	for id: String in comp:
		var at := Vector2(12 + (i % 2) * 190, 50 + (i / 2) * 42)
		var pic := UiKit.picture(p, UiKit.portrait(id), Rect2(at.x, at.y, 38, 40))
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		UiKit.label(p, "%d" % int(comp[id]), Rect2(at.x + 42, at.y - 1, 60, 22), 18, UiKit.CREAM, UiKit.digits)
		var name_ := UiKit.enemy(id, int(comp[id]))
		UiKit.label(p, name_, Rect2(at.x + 42, at.y + 18, 150, 22), 16, UiKit.DIM)
		if int(campaign.data.bal.enemies[id].from) == next or campaign.data.bal.enemies[id].get("ai", "") == "boss":
			tip = "%s : %s." % [UiKit.enemy(id), UiKit.ENEMIES[id][2]]
		i += 1
	if tip == "":
		var total := 0
		for id: String in comp:
			total += int(comp[id])
		tip = "%s en marche." % UiKit.plural(total, "ennemi", "ennemis")
	UiKit.label(p, tip, Rect2(14, TOP_H - 56, 376, 48), 18, UiKit.CREAM, null, HORIZONTAL_ALIGNMENT_LEFT, true)


func _build_low() -> void:
	var x := 16.0
	for s: Array in [["heal", "Soigner", _heal], ["repair", "Réparer", _repair]]:
		var b := UiKit.button(_box, "", Rect2(x, LOW, 236, LOW_H), s[2])
		_live[s[0]] = b
		UiKit.label(b, s[1], Rect2(16, 10, 210, 32), 26, UiKit.CREAM, UiKit.black)
		_live[s[0] + "_what"] = UiKit.label(b, "", Rect2(16, 44, 214, 26), 18, UiKit.DIM)
		_live[s[0] + "_coin"] = UiKit.picture(b, UiKit.icon("bronze"), Rect2(14, 82, 32, 32))
		_live[s[0] + "_cost"] = UiKit.label(b, "", Rect2(52, 80, 180, 36), 24, UiKit.CREAM, UiKit.digits)
		x += 246.0
	x += 8.0
	for id: String in campaign.data.bal.builds:
		var d: Dictionary = campaign.data.bal.builds[id]
		var open_ := campaign.build_unlocked(id)
		var b := UiKit.button(_box, "", Rect2(x, LOW, 330, LOW_H), _begin.bind(id))
		_live["build_" + id] = b
		var pic := UiKit.picture(b, UiKit.icon(id), Rect2(12, 12, 56, 56))
		UiKit.label(b, d.name, Rect2(78, 10, 250, 30), 23, UiKit.CREAM if open_ else UiKit.DIM, UiKit.black)
		if open_:
			UiKit.label(b, UiKit.fr(d.desc), Rect2(78, 38, 244, 50), 17, UiKit.CREAM, null, HORIZONTAL_ALIGNMENT_LEFT, true)
			var cx := 78.0
			for c: String in ["corpses", "wood", "bronze"]:
				if float(d[c]) > 0.0:
					UiKit.picture(b, UiKit.icon(c), Rect2(cx, 94, 28, 28))
					_live["bc_%s_%s" % [id, c]] = UiKit.label(b, str(int(d[c])), Rect2(cx + 32, 92, 60, 30), 22, UiKit.CREAM, UiKit.digits)
					cx += 84.0
		else:
			pic.modulate = Color(0.4, 0.38, 0.35)
			var q := campaign.profile.quest_for("build", id)
			UiKit.label(b, "Verrouillé. %s" % q.desc, Rect2(78, 42, 244, 74), 18, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_LEFT, true)
		x += 340.0
	var go := UiKit.button(_box, "", Rect2(1548, LOW, 356, LOW_H), _go)
	UiKit.primary(go)
	UiKit.label(go, "AUX BOUCLIERS !", Rect2(0, 26, 356, 44), 33, UiKit.CREAM, UiKit.black, HORIZONTAL_ALIGNMENT_CENTER)
	UiKit.label(go, "Lancer la vague %d" % (campaign.wave + 1), Rect2(0, 74, 356, 30), 21, UiKit.CREAM, null, HORIZONTAL_ALIGNMENT_CENTER)
	_live.go = go


func _build_confirm() -> void:
	_confirm = PanelContainer.new()
	_box.add_child(_confirm)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 20)
	_confirm.add_child(v)
	var l := Label.new()
	l.text = "Rien n'a été dépensé, et vous pourriez encore\nsoigner, améliorer ou bâtir. Lancer quand même ?"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	_live.confirm_no = UiKit.button(h, "Rester au camp", Rect2(0, 0, 260, 56), close_confirm, 24)
	_live.confirm_yes = UiKit.button(h, "Aux boucliers", Rect2(0, 0, 260, 56), func() -> void: start_wave.emit(), 24)
	_confirm.hide()
	_confirm.resized.connect(func() -> void: _confirm.position = (Vector2(1920, 1080) - _confirm.size) * 0.5)


# ------------------------------------------------------------------ Mise à jour

func refresh() -> void:
	var c := campaign
	_live.count.text = str(c.sim.allies)
	_live.bronze.text = UiKit.grouped(int(c.bronze))
	_live.corpses.text = UiKit.grouped(int(c.sim.corpses))
	_live.wood.text = UiKit.grouped(int(c.wood))
	_care("heal", c.heal_cost(), "blessés à soigner", "Personne n'est blessé")
	_care("repair", c.repair_cost(), "boucliers abîmés", "Boucliers intacts")
	for id: String in c.data.bal.upgrades:
		var maxed := c.upgrade_maxed(id)
		var ok := not maxed and c.bronze >= c.upgrade_cost(id)
		_live["lv_" + id].text = "Niveau %d%s" % [c.levels[id], " (max)" if maxed else ""]
		_live["coin_" + id].visible = not maxed
		_live["cost_" + id].text = UiKit.grouped(c.upgrade_cost(id)) if not maxed else ""
		_paint(_live["cost_" + id], ok)
		_live["up_" + id].self_modulate = Color.WHITE if ok else Color(0.72, 0.7, 0.68)
	for id: String in c.data.bal.builds:
		var ok := c.can_build(id)
		_live["build_" + id].self_modulate = Color.WHITE if ok else Color(0.72, 0.7, 0.68)
		if c.build_unlocked(id):
			var d: Dictionary = c.data.bal.builds[id]
			for r: Array in [["corpses", c.sim.corpses], ["wood", c.wood], ["bronze", c.bronze]]:
				if float(d[r[0]]) > 0.0:
					_paint(_live["bc_%s_%s" % [id, r[0]]], r[1] >= float(d[r[0]]))


func _care(id: String, cost: int, what: String, none: String) -> void:
	var need := cost > 0
	_live[id + "_what"].text = what.left(1).to_upper() + what.substr(1) if need else none
	_live[id + "_coin"].visible = need
	var l: Label = _live[id + "_cost"]
	if not need:
		l.text = ""
	elif campaign.bronze >= cost:
		l.text = UiKit.grouped(cost)
	elif campaign.bronze >= 1.0:
		l.text = "%s (%d %%)" % [UiKit.grouped(cost), int(100.0 * campaign.bronze / cost)]
	else:
		l.text = UiKit.grouped(cost)
	_paint(l, campaign.bronze >= 1.0)
	_live[id].self_modulate = Color.WHITE if need and campaign.bronze >= 1.0 else Color(0.72, 0.7, 0.68)


## Prix inaccessible : en orange ; la raison s'affiche si on insiste.
func _paint(l: Label, ok: bool) -> void:
	l.add_theme_color_override("font_color", UiKit.CREAM if ok else UiKit.ALERT)


func advance(dt: float) -> void:
	if not visible:
		return
	_toast_t -= dt
	_refresh_t -= dt
	if _refresh_t <= 0.0:
		_refresh_t = 0.25
		refresh()
	if placing != "":
		if input.using_pad:
			spot += PlayerInput.stick("move") * PAD_SPEED * dt
			spot.x = clampf(spot.x, 0.0, campaign.data.bal.field.length)
			spot.y = clampf(spot.y, 0.0, campaign.data.bal.field.depth)
		else:
			spot = world.screen_to_world(input.cursor)
		world.set_ghost(placing, _snapped(), campaign.spot_free(placing, spot.x, spot.y))
	_overlay.queue_redraw()


## La construction reste dans le défilé, comme à la pose.
func _snapped() -> Vector2:
	var hh: float = float(campaign.data.bal.builds[placing].h) * 0.5
	return Vector2(spot.x, clampf(spot.y, hh, float(campaign.data.bal.field.depth) - hh))


# ------------------------------------------------------------------ Actions

func _deny(why: String) -> void:
	_toast = why
	_toast_t = 2.0
	denied.emit(why)


func _heal() -> void:
	if campaign.heal_all():
		_done("heal")
	else:
		_deny("Personne n'est blessé" if campaign.heal_cost() <= 0 else "Plus de bronze")


func _repair() -> void:
	if campaign.repair_all():
		_done("repair")
	else:
		_deny("Tous les boucliers sont intacts" if campaign.repair_cost() <= 0 else "Plus de bronze")


func _upgrade(id: String) -> void:
	if campaign.buy_upgrade(id):
		_done("upgrade")
	else:
		_deny("Niveau maximal atteint" if campaign.upgrade_maxed(id) else UiKit.missing(campaign.upgrade_cost(id), campaign.bronze, "bronze"))


func _done(kind: String) -> void:
	cancel()
	spent = true
	_confirm.hide()
	refresh()
	bought.emit(kind)


func why_not(id: String) -> String:
	var d: Dictionary = campaign.data.bal.builds[id]
	if not campaign.build_unlocked(id):
		return "Verrouillé : %s" % campaign.profile.quest_for("build", id).desc
	for r: Array in [["corpses", campaign.sim.corpses, "corps"], ["wood", campaign.wood, "bois"], ["bronze", campaign.bronze, "bronze"]]:
		var w := UiKit.missing(d[r[0]], r[1], r[2])
		if w != "":
			return w
	return "Limite atteinte : %d au maximum" % int(d.max)


func _begin(id: String) -> void:
	if placing == id:
		cancel()
		return
	if not campaign.can_build(id):
		cancel()
		_deny(why_not(id))
		return
	placing = id
	spot = Vector2(campaign.sim.line_x + 6.0, float(campaign.data.bal.field.depth) * 0.5)
	(_live["build_" + id] as Button).release_focus()


func cancel() -> void:
	if placing == "":
		return
	var id := placing
	placing = ""
	world.set_ghost("", Vector2.ZERO, false)
	if input.using_pad:
		(_live["build_" + id] as Button).grab_focus()


func place() -> void:
	if not input.using_pad:
		spot = world.screen_to_world(input.cursor)
	var at := _snapped()
	if not campaign.build(placing, at.x, at.y):
		_deny("Emplacement impossible : occupé, ou hors du défilé")
		return
	spent = true
	built.emit()
	refresh()
	if not campaign.can_build(placing):
		cancel()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or placing == "":
		return
	if event.is_action_pressed("attack") and event is InputEventMouseButton or event.is_action_pressed("ui_accept") and event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		place()
	elif event.is_action_pressed("block") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancel()


## Reste-t-il quelque chose d'utile à acheter ?
func can_spend() -> bool:
	if campaign.bronze >= 1.0 and (campaign.heal_cost() > 0 or campaign.repair_cost() > 0):
		return true
	for id: String in campaign.data.bal.upgrades:
		if not campaign.upgrade_maxed(id) and campaign.bronze >= campaign.upgrade_cost(id):
			return true
	for id: String in campaign.data.bal.builds:
		if campaign.can_build(id):
			return true
	return false


func _go() -> void:
	cancel()
	if not spent and can_spend():
		_confirm.show()
		(_live.confirm_no as Button).grab_focus()
	else:
		start_wave.emit()


func close_confirm() -> void:
	_confirm.hide()
	if input.using_pad:
		focus_first()


func confirming() -> bool:
	return _confirm != null and _confirm.visible


# ------------------------------------------------------------------ Aperçu de pose

func _draw_overlay() -> void:
	var help := ""
	if placing != "":
		_draw_spot()
		help = "%s : poser     %s : annuler" % ["A" if input.using_pad else "Clic gauche", "B" if input.using_pad else "Clic droit"]
	elif advice:
		help = "Un mort ne revient pas : soignez, améliorez, ou choisissez une construction et cliquez sur le terrain."
	else:
		help = "%s : marcher     %s : la ligne se forme ici" % ["Stick droit" if input.using_pad else input.label("move"), "X" if input.using_pad else input.label("line")]
	var color := UiKit.CREAM
	if _toast_t > 0.0:
		help = _toast
		color = UiKit.ALERT
	var w := UiKit.bold.get_string_size(help, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 44.0
	var r := Rect2(960 - w * 0.5, 896, w, 36)
	_overlay.draw_rect(r, Color(UiKit.STONE, 0.92))
	if _toast_t > 0.0:
		_overlay.draw_rect(Rect2(r.position, Vector2(6, r.size.y)), UiKit.ALERT)
	UiKit.text(_overlay, UiKit.bold, help, Vector2(960, r.position.y + 26), 22, color, HORIZONTAL_ALIGNMENT_CENTER, 0)


## Emprise au sol : coche si libre, hachures et croix sinon. Lisible sans la couleur.
func _draw_spot() -> void:
	var d: Dictionary = campaign.data.bal.builds[placing]
	var at := _snapped()
	var ok := campaign.spot_free(placing, at.x, at.y)
	var half := Vector2(d.w, d.h) * 0.5
	var a := world.world_to_screen(at - half)
	var r := Rect2(a, world.world_to_screen(at + half) - a)
	var color := UiKit.GOOD if ok else Color("ff7a5c")
	if not ok:
		var y := r.position.y - r.size.x
		while y < r.end.y:
			var p := Vector2(r.position.x, y)
			var q := Vector2(r.end.x, y + r.size.x)
			# Rognage des hachures en haut et en bas de l'emprise.
			if p.y < r.position.y:
				p = Vector2(p.x + r.position.y - p.y, r.position.y)
			if q.y > r.end.y:
				q = Vector2(q.x - (q.y - r.end.y), r.end.y)
			_overlay.draw_line(p, q, Color(color, 0.8), 3.0)
			y += 18.0
	_overlay.draw_rect(r, color, false, 4.0)
	var m := Vector2(r.get_center().x, r.position.y - 26)
	_overlay.draw_circle(m, 18.0, UiKit.STONE)
	if ok:
		_overlay.draw_polyline(PackedVector2Array([m + Vector2(-9, 0), m + Vector2(-2, 7), m + Vector2(10, -8)]), color, 5.0)
	else:
		_overlay.draw_line(m + Vector2(-8, -8), m + Vector2(8, 8), color, 5.0)
		_overlay.draw_line(m + Vector2(8, -8), m + Vector2(-8, 8), color, 5.0)
