## Interface de bataille : compte des vivants, ordres, roi, annonces. Lit la simulation, ne calcule aucune règle.
class_name BattleHud
extends Control

const ORDER := Vector2(104, 108)
const ORDER_Y := 964.0
const KING := Rect2(16, ORDER_Y, 432, 108)
const POWER := Vector2(92, 92)
const BUILD := Rect2(1452, ORDER_Y, 452, 108)
const JOURNAL_LINES := 5

var data: GameData
var campaign: Campaign
var sim: BattleSim
var input: PlayerInput
var hints: Hints
var clock := 0.0
var debug_text := ""
var invincible := false

var _pulse := 0.0              ## 1 à chaque mort, puis retombe
var _lost := 0                 ## morts regroupés dans le « −3 » affiché
var _lost_t := 0.0
var _pending: Array[String] = []
var _joined := PackedStringArray()     ## spectateurs engagés, à annoncer ensemble
var _pending_t := 0.0
var _journal: Array[Dictionary] = []    ## {text, t}
var _notices: Array[Dictionary] = []    ## file d'annonces {text, sub, color, t, total}
var _denied := ""
var _denied_t := 0.0
var _press := {}                        ## ordre → éclat du dernier appui
var _was_ready := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func bind(c: Campaign) -> void:
	campaign = c
	sim = c.sim
	data = c.data
	_pulse = 0.0
	_lost = 0
	_lost_t = 0.0
	_pending.clear()
	_joined.clear()
	_journal.clear()
	_notices.clear()
	_denied_t = 0.0
	_press.clear()
	_was_ready.clear()
	invincible = false


func order_rect(i: int) -> Rect2:
	return Rect2(Vector2(458.0 + i * (ORDER.x + 5.0) + (12.0 if i >= 3 else 0.0), ORDER_Y), ORDER)


func power_rect(i: int) -> Rect2:
	return Rect2(Vector2(1246.0 + i * (POWER.x + 10.0), ORDER_Y + 10.0), POWER)


## Ordre sous le point donné, ou "".
func order_at(p: Vector2) -> String:
	for i in UiKit.ORDERS.size():
		if order_rect(i).has_point(p):
			return UiKit.ORDERS[i].id
	for i in 2:
		if power_rect(i).has_point(p) and i < sim.powers.size():
			return "power%d" % (i + 1)
	return ""


func on_events(events: Array) -> void:
	for e: Array in events:
		match int(e[0]):
			BattleSim.Ev.DEATH:
				if int(e[2]) < 0:
					_pulse = 1.0
					_lost = _lost + 1 if _lost_t > 0.0 else 1
					_lost_t = 1.2
					if e[6]:
						notice("LE ROI EST TOMBÉ", "%s. Un survivant court vers le casque." % UiKit.man(data, e[1]) if sim.allies > 0 else UiKit.man(data, e[1]), UiKit.ALERT, 2.0, true)
					else:
						_pending.append(UiKit.man(data, e[1]))
						if UiKit.is_viewer(e[1]): # un spectateur a droit à sa propre ligne
							_pending.pop_back()
							_log("%s est tombé, %s" % [UiKit.man(data, e[1]), UiKit.plural(sim.kills[e[1]], "ennemi tué", "ennemis tués")], UiKit.GOLD)
			BattleSim.Ev.NEW_KING:
				notice("LE CASQUE PASSE À %s" % UiKit.man(data, e[1]).to_upper(), "La Fureur retombe à zéro.", UiKit.GOLD, 2.6, true)
			BattleSim.Ev.SPAWN_BOSS:
				var id := sim.enemy_ids[e[2]]
				notice(UiKit.enemy(id).to_upper(), "Réponse : %s." % UiKit.ENEMIES[id][2], UiKit.ALERT, 3.0)
			BattleSim.Ev.PICKUP:
				notice(UiKit.DROPS[e[3]][0].to_upper(), _sentence(UiKit.DROPS[e[3]][1]), UiKit.GOLD, 1.6)
			BattleSim.Ev.DENIED:
				deny(reason(e[1]))
			BattleSim.Ev.RANK_UP:
				if int(e[2]) >= 3:
					_log("%s gagne son troisième galon" % UiKit.man(data, e[1]), UiKit.GOLD)
			BattleSim.Ev.POWER:
				for i in sim.powers.size():
					if sim.powers[i].id == e[1]:
						_press["power%d" % (i + 1)] = 1.0
			BattleSim.Ev.POSTURE:
				_press[e[1]] = 1.0
			BattleSim.Ev.LINE:
				_press.line = 1.0
			BattleSim.Ev.JAVELINS:
				_press.javelins = 1.0
			BattleSim.Ev.WALL_START:
				_press.wall = 1.0
			BattleSim.Ev.WARCRY:
				_press.warcry = 1.0


static func _sentence(s: String) -> String:
	return s.left(1).to_upper() + s.substr(1) + "."


## Pourquoi la simulation vient de refuser un ordre.
func reason(order: String) -> String:
	match order:
		"javelins":
			if sim.volleys <= 0:
				return "Plus de volée pour cette vague"
			if sim.javelin_cool > 0.0:
				return "Javelots : encore %d s" % ceili(sim.javelin_cool)
			return "Aucun ennemi à portée de javelot"
		"wall":
			var need := int(data.bal.builds.wall.corpses)
			if not sim.active:
				return "Un mur se dresse pendant une vague"
			if sim.corpses < need:
				return "Il faut %d corps, vous en avez %d" % [need, int(sim.corpses)]
			for b in sim.builds:
				if b.building > 0.0:
					return "Un mur est déjà en chantier"
			return "%d murs au maximum" % int(data.bal.builds.wall.max)
		"warcry":
			return "Fureur à %d / %d : tuez pour la remplir" % [int(sim.fury), int(data.bal.warcry.fury_max)]
		"power1", "power2":
			var i := int(order.right(1)) - 1
			if i >= sim.powers.size():
				return "Aucun pouvoir dans cette case : il se choisit après une vague"
			var p := sim.powers[i]
			if p.cool > 0.0:
				return "%s : encore %d s" % [data.content.powers[p.id].name, ceili(p.cool)]
			return "Le roi est étourdi" if sim.stun[sim.king] > 0.0 else "Le roi est en plein bond"
	return "Le roi est à terre : pas d'ordre avant deux secondes"


func _log(text: String, color := UiKit.CREAM) -> void:
	_journal.append({"text": text, "t": 6.0, "color": color})
	if _journal.size() > JOURNAL_LINES:
		_journal.remove_at(0)


## Noms masqués : rien de ce qui est déjà affiché ne doit rester.
func forget_names() -> void:
	_journal.clear()
	_notices.clear()
	_pending.clear()
	_joined.clear()


## Des spectateurs viennent de recevoir un homme.
func joined(names: PackedStringArray) -> void:
	_joined.append_array(names)


func deny(text: String) -> void:
	_denied = text
	_denied_t = 1.8


func notice(text: String, sub := "", color := UiKit.CREAM, seconds := 2.0, urgent := false) -> void:
	var n := {"text": text, "sub": sub, "color": color, "t": seconds, "total": seconds}
	if urgent:
		_notices.clear()
	_notices.append(n)
	if _notices.size() > 3:
		_notices.remove_at(1)


func advance(dt: float) -> void:
	clock += dt
	_pulse = maxf(_pulse - dt * 3.0, 0.0)
	_lost_t -= dt
	_denied_t -= dt
	for k: String in _press:
		_press[k] = maxf(_press[k] - dt * 3.0, 0.0)
	_pending_t -= dt
	if not _pending.is_empty() and _pending_t <= 0.0:
		_pending_t = 0.6
		var n := _pending.size()
		var line := "%s est tombé" % _pending[0]
		if n == 2:
			line = "%s et %s sont tombés" % _pending
		elif n > 2:
			line = "%s et %d autres sont tombés" % [_pending[0], n - 1]
		_pending.clear()
		_log(line)
	if not _joined.is_empty() and _pending_t <= 0.0:
		_pending_t = 0.6
		var n := _joined.size()
		_log("%s rejoint les trois cents" % _joined[0] if n == 1 else "%s et %d autres rejoignent les trois cents" % [_joined[0], n - 1] if n > 2 else "%s et %s rejoignent les trois cents" % [_joined[0], _joined[1]], UiKit.GOOD)
		_joined.clear()
	for j in _journal:
		j.t -= dt
	while not _journal.is_empty() and _journal[0].t <= 0.0:
		_journal.remove_at(0)
	if not _notices.is_empty():
		_notices[0].t -= dt
		if _notices[0].t <= 0.0:
			_notices.remove_at(0)
	queue_redraw()


# ------------------------------------------------------------------ Dessin

func _draw() -> void:
	if sim == null:
		return
	_draw_wave()
	_draw_count()
	_draw_stock()
	_draw_bosses()
	_draw_king()
	_draw_powers()
	_draw_orders()
	_draw_build()
	_draw_journal()
	_draw_notice()
	if hints:
		hints.draw(self)
	if _denied_t > 0.0:
		var a := minf(1.0, _denied_t / 0.3)
		var w := UiKit.bold.get_string_size(_denied, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		draw_rect(Rect2(960 - w * 0.5 - 22, 914, w + 44, 36), Color(UiKit.STONE, 0.94 * a))
		draw_rect(Rect2(960 - w * 0.5 - 22, 914, 6, 36), Color(UiKit.ALERT, a))
		UiKit.text(self, UiKit.bold, _denied, Vector2(960, 941), 24, Color(UiKit.ALERT, a), HORIZONTAL_ALIGNMENT_CENTER, 0)
	if debug_text != "":
		UiKit.text(self, UiKit.bold, debug_text, Vector2(24, 912), 20, UiKit.GOOD)


func _draw_wave() -> void:
	UiKit.plaque(self, Rect2(16, 8, 412, 84))
	UiKit.text(self, UiKit.black, "VAGUE %d" % sim.wave, Vector2(36, 46), 34, UiKit.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 0)
	var left := sim.enemies_left()
	UiKit.text(self, UiKit.digits, UiKit.grouped(left), Vector2(408, 46), 30, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, 0)
	UiKit.text(self, UiKit.bold, "Ennemis", Vector2(36, 75), 19, UiKit.DIM, HORIZONTAL_ALIGNMENT_LEFT, 0)
	UiKit.gauge(self, "bar_fury", Rect2(132, 54, 280, 28), float(left) / maxi(sim.wave_total, 1), "fill_wave", Color("7f86b5"))


## Le compte des vivants : l'élément le plus fort de l'écran.
func _draw_count() -> void:
	var last := sim.allies < sim.rows.size() * 2
	var r := Rect2(700, 4, 520, 92)
	draw_style_box(UiKit.skin("panel"), r)
	if _pulse > 0.0 or last:
		draw_rect(r.grow(-7), UiKit.CARMINE, false, 3.0)
	UiKit.text(self, UiKit.bold, "DEBOUT" if not last else "DERNIER", Vector2(732, 48), 20, UiKit.DIM if not last else UiKit.ALERT, HORIZONTAL_ALIGNMENT_LEFT, 0)
	UiKit.text(self, UiKit.bold, "" if not last else "CARRÉ", Vector2(732, 72), 20, UiKit.ALERT, HORIZONTAL_ALIGNMENT_LEFT, 0)
	var k := 1.0 + 0.16 * _pulse * _pulse
	draw_set_transform(Vector2(936, 50), 0.0, Vector2(k, k))
	UiKit.text(self, UiKit.digits, str(sim.allies), Vector2(0, 30), 84, UiKit.CREAM.lerp(Color("ff6a4d"), _pulse), HORIZONTAL_ALIGNMENT_CENTER, 10)
	draw_set_transform(Vector2.ZERO)
	UiKit.text(self, UiKit.digits, "/ %d" % int(data.bal.ally.count), Vector2(1036, 78), 36, UiKit.DIM, HORIZONTAL_ALIGNMENT_LEFT, 0)
	if _lost_t > 0.0:
		UiKit.text(self, UiKit.digits, "−%d" % _lost, Vector2(1188, 44), 30, Color(UiKit.ALERT, minf(1.0, _lost_t / 0.4)), HORIZONTAL_ALIGNMENT_RIGHT, 0)


func _draw_stock() -> void:
	UiKit.plaque(self, Rect2(1492, 8, 412, 84))
	var x := 1514.0
	for s: Array in [["bronze", campaign.bronze, "Bronze"], ["corpses", sim.corpses, "Corps"], ["wood", campaign.wood, "Bois"]]:
		UiKit.image(self, UiKit.icon(s[0]), Rect2(x, 18, 32, 32))
		UiKit.text(self, UiKit.digits, UiKit.grouped(int(s[1])), Vector2(x + 38, 45), 27, UiKit.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 0)
		UiKit.text(self, UiKit.bold, s[2], Vector2(x, 76), 18, UiKit.DIM, HORIZONTAL_ALIGNMENT_LEFT, 0)
		x += 146.0 if s[0] == "bronze" else 122.0


func _draw_bosses() -> void:
	var y := 102.0
	for b in sim.bosses.slice(0, 2):
		var id := sim.enemy_ids[sim.type[b]]
		UiKit.text(self, UiKit.black, UiKit.enemy(id), Vector2(620, y + 24), 24)
		UiKit.text(self, UiKit.digits, "%d %%" % ceili(100.0 * sim.hp[b] / sim.max_hp[b]), Vector2(1300, y + 24), 22, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
		UiKit.gauge(self, "bar_boss", Rect2(612, y + 30, 696, 44), sim.hp[b] / sim.max_hp[b], "fill_boss", Color("8d7bd0"))
		if sim.stun[b] > 0.0:
			UiKit.text(self, UiKit.black, "ÉTOURDI", Vector2(960, y + 24), 22, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		y += 78.0


func _draw_king() -> void:
	var at := KING.position
	UiKit.plaque(self, KING)
	if sim.king_down > 0.0 or not sim.alive[sim.king]:
		UiKit.text(self, UiKit.black, "LE CASQUE EST À TERRE", at + Vector2(22, 42), 26, UiKit.ALERT, HORIZONTAL_ALIGNMENT_LEFT, 0)
		UiKit.gauge(self, "bar_life", Rect2(at + Vector2(14, 56), Vector2(404, 36)), 1.0 - sim.king_down / float(data.bal.king.succession), "fill_fury_full", UiKit.GOLD)
		return
	var hp := sim.hp[sim.king]
	var top := sim.max_hp[sim.king]
	var name_ := UiKit.man(data, sim.king)
	UiKit.text(self, UiKit.names, name_ if name_.length() < 20 else name_.left(18) + "…", at + Vector2(20, 29), 21, UiKit.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 0)
	_draw_combo(at + Vector2(410, 21))
	UiKit.gauge(self, "bar_life", Rect2(at + Vector2(12, 36), Vector2(408, 36)), hp / top, "fill_life" if hp > top * 0.3 or int(clock * 5.0) % 2 == 0 else "fill_life_low", UiKit.CARMINE)
	UiKit.text(self, UiKit.digits, "%d / %d" % [mini(ceili(hp), roundi(top)), roundi(top)], at + Vector2(216, 61), 20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 6)
	var full := sim.fury >= float(data.bal.warcry.fury_max)
	UiKit.gauge(self, "bar_fury", Rect2(at + Vector2(12, 72), Vector2(408, 28)), sim.fury / float(data.bal.warcry.fury_max), "fill_fury" if not full else "fill_fury_full", UiKit.BRONZE if not full else UiKit.GOLD)
	if full: # l'or de la jauge mange le texte : on le pose sur la pierre
		draw_rect(Rect2(at + Vector2(128, 77), Vector2(176, 18)), Color(UiKit.STONE, 0.85))
	UiKit.text(self, UiKit.bold, "Fureur" if not full else "Fureur pleine : %s" % input.label("warcry"), at + Vector2(216, 93), 18, UiKit.CREAM if not full else UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6 if not full else 0)


## Enchaînement : deux losanges puis un grand, le coup de grâce. La riposte prend leur place tant qu'elle est prête.
func _draw_combo(right: Vector2) -> void:
	if sim.king_riposte > 0.0:
		UiKit.text(self, UiKit.black, "RIPOSTE PRÊTE", right + Vector2(0, 8), 20, Color("d3f0ff"), HORIZONTAL_ALIGNMENT_RIGHT, 0)
		return
	var ready := sim.king_combo == 2
	UiKit.diamond(self, right + Vector2(-54, 0), 8.0, UiKit.GOLD, sim.king_combo >= 1)
	UiKit.diamond(self, right + Vector2(-34, 0), 8.0, UiKit.GOLD, ready)
	UiKit.diamond(self, right + Vector2(-10, 0), 12.0, UiKit.CREAM.lerp(UiKit.GOLD, 0.5 + 0.5 * sin(clock * 9.0)) if ready else UiKit.EDGE, ready)
	if ready:
		UiKit.text(self, UiKit.bold, "Coup de grâce", right + Vector2(-72, 7), 18, UiKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 0)


func _draw_powers() -> void:
	for i in 2:
		var r := power_rect(i)
		var id := "power%d" % (i + 1)
		if i >= sim.powers.size():
			_frame("power_empty", r)
			UiKit.keycap(self, r.position + Vector2(-4, -6), input.label(id), 17)
			_was_ready.erase(id)
			continue
		var p := sim.powers[i]
		var ready: bool = p.cool <= 0.0
		_frame("power_ready" if ready else "power_slot", r)
		UiKit.image(self, UiKit.icon(p.id), Rect2(r.get_center() - Vector2(32, 32), Vector2(64, 64)), Color.WHITE if ready else Color(0.55, 0.52, 0.48))
		if not ready:
			var done := clampf(1.0 - p.cool / p.total, 0.0, 1.0)
			_sector("power_cooldown", r, done, 1.0, Color(0.03, 0.02, 0.015, 0.62))
			_sector("power_ring", r, 0.0, done, Color(UiKit.GOLD, 0.3))
			UiKit.text(self, UiKit.digits, str(ceili(p.cool)), r.get_center() + Vector2(0, 14), 38, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 9)
		if ready and not _was_ready.get(id, true):
			_press[id] = 1.0
		_was_ready[id] = ready
		var glow: float = _press.get(id, 0.0)
		if glow > 0.0:
			draw_circle(r.get_center(), 40.0, Color(UiKit.GOLD, 0.5 * glow))
		UiKit.keycap(self, r.position + Vector2(-4, -6), input.label(id), 17)
		UiKit.text(self, UiKit.black, "niv. %d" % p.level, r.end + Vector2(0, 2), 18, UiKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 7)


func _frame(name: String, r: Rect2) -> void:
	var t := UiKit.art(name)
	if t:
		draw_texture(t, r.position)
	else:
		draw_style_box(UiKit.skin(name), r)


## Part d'une image ronde, en secteur, de `from` à `to` (tours, depuis le haut, sens des aiguilles d'une montre).
func _sector(name: String, r: Rect2, from: float, to: float, plain: Color) -> void:
	if to - from < 0.01:
		return
	var c := r.get_center()
	var pts := PackedVector2Array([c])
	var uvs := PackedVector2Array([Vector2(0.5, 0.5)])
	var n := maxi(int(30.0 * (to - from)), 2)
	for k in n + 1:
		var d := Vector2(0, -r.size.x * 0.5).rotated(TAU * lerpf(from, to, float(k) / n))
		pts.append(c + d)
		uvs.append(Vector2(0.5, 0.5) + d / r.size)
	var t := UiKit.art(name)
	draw_polygon(pts, PackedColorArray([Color.WHITE if t else plain]), uvs if t else PackedVector2Array(), t)


func _draw_orders() -> void:
	var hover := order_at(input.cursor) if not input.using_pad else ""
	for i in UiKit.ORDERS.size():
		var o: Dictionary = UiKit.ORDERS[i]
		var id: String = o.id
		var r := order_rect(i)
		var active := sim.posture == id
		var ready := true
		var fill := 1.0
		var note := ""
		match id:
			"javelins":
				ready = sim.volleys > 0 and sim.javelin_cool <= 0.0
				fill = 1.0 - sim.javelin_cool / float(data.bal.javelins.cooldown) if sim.volleys > 0 else 0.0
				note = "%d s" % ceili(sim.javelin_cool) if sim.javelin_cool > 0.0 and sim.volleys > 0 else UiKit.plural(sim.volleys, "volée", "volées")
			"wall":
				var need: float = data.bal.builds.wall.corpses
				ready = sim.corpses >= need
				fill = sim.corpses / need
				note = "%d / %d" % [mini(int(sim.corpses), int(need)), int(need)] if not ready else "Prêt"
			"warcry":
				ready = sim.fury >= float(data.bal.warcry.fury_max)
				fill = sim.fury / float(data.bal.warcry.fury_max)
				note = "%d %%" % int(100.0 * fill) if not ready else "Prêt"
				if sim.warcry_time > 0.0:
					note = "%d s" % ceili(sim.warcry_time)
		if ready and not _was_ready.get(id, true):
			_press[id] = 1.0
		_was_ready[id] = ready
		draw_style_box(UiKit.skin("order_active" if active else "order_hover" if hover == id or (id == "warcry" and ready) else "order_normal" if ready else "order_wait"), r)
		if i >= 4 and fill < 1.0:
			var h := roundf((r.size.y - 16.0) * clampf(fill, 0.0, 1.0))
			var area := Rect2(r.position.x + 8, r.end.y - 8 - h, r.size.x - 16, h)
			var t := UiKit.art("order_fill")
			if t:
				draw_texture_rect(t, area, true)
			else:
				draw_rect(area, Color(UiKit.STONE_HI, 0.9))
		if active:
			# La posture tenue : cadre d'or et languette, pas seulement une couleur.
			var t := UiKit.art("order_pointer")
			if t:
				draw_texture(t, Vector2(r.get_center().x - t.get_width() * 0.5, r.position.y - 6))
			else:
				draw_colored_polygon(PackedVector2Array([Vector2(r.get_center().x - 12, r.position.y - 1), Vector2(r.get_center().x + 12, r.position.y - 1), Vector2(r.get_center().x, r.position.y + 11)]), UiKit.GOLD)
		var glow: float = _press.get(id, 0.0)
		if glow > 0.0:
			draw_rect(r.grow(-6), Color(UiKit.GOLD, 0.45 * glow))
		UiKit.image(self, UiKit.icon(id), Rect2(r.get_center().x - 32, r.position.y + (12 if i < 4 else 2), 64, 64), Color.WHITE if ready else Color(0.6, 0.56, 0.5))
		UiKit.text(self, UiKit.black, o.name, Vector2(r.get_center().x, r.position.y + (93 if i < 4 else 78)), 18, UiKit.CREAM if ready else UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER, 7)
		if i >= 4:
			UiKit.text(self, UiKit.bold, note, Vector2(r.get_center().x, r.position.y + 97), 17, UiKit.GOLD if ready else UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER, 4)
		UiKit.keycap(self, r.position + Vector2(4, 3), input.label(id), 16)
	if hover != "" and _denied_t <= 0.0:
		var tip := _tip(hover)
		var w := UiKit.bold.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		UiKit.plaque(self, Rect2(960 - w * 0.5 - 24, 906, w + 48, 44))
		UiKit.text(self, UiKit.bold, tip, Vector2(960, 936), 22, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 0)


func _tip(id: String) -> String:
	if id.begins_with("power"):
		var p := sim.powers[int(id.right(1)) - 1]
		return "%s : %s" % [data.content.powers[p.id].name, UiKit.fr(data.content.powers[p.id].desc)]
	for o: Dictionary in UiKit.ORDERS:
		if o.id == id:
			return o.tip
	return ""


## Le build, et au-dessus les effets en cours avec leur durée.
func _draw_build() -> void:
	UiKit.plaque(self, BUILD)
	BuildStrip.paint(self, campaign, Rect2(BUILD.position + Vector2(10, 8), BUILD.size - Vector2(24, 16)))
	var x := BUILD.end.x
	for e: Array in [["warcry", sim.warcry_time], ["rage", sim.rage_time], ["aegis", 0.0 if invincible else sim.aegis_time], ["banner", sim.banner.get("t", 0.0)]]:
		if e[1] > 0.0:
			x -= 108.0
			var r := Rect2(x, BUILD.position.y - 50, 104, 46)
			UiKit.plaque(self, r)
			UiKit.image(self, UiKit.icon(e[0]), Rect2(r.position + Vector2(8, 7), Vector2(32, 32)))
			UiKit.text(self, UiKit.digits, "%d s" % ceili(e[1]), r.position + Vector2(46, 31), 22, UiKit.GOLD, HORIZONTAL_ALIGNMENT_LEFT, 0)


func _draw_journal() -> void:
	var y := 122.0
	for j in _journal:
		UiKit.text(self, UiKit.names, j.text, Vector2(24, y), 20, Color(j.color, 0.9 * clampf(j.t, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_LEFT, 6)
		y += 27.0


func _draw_notice() -> void:
	if _notices.is_empty():
		return
	var n: Dictionary = _notices[0]
	var a := minf(minf(1.0, n.t / 0.3), (n.total - n.t) / 0.12 + 0.2)
	var y := 176.0 if sim.bosses.is_empty() else 112.0 + 78.0 * mini(sim.bosses.size(), 2)
	var w := maxf(UiKit.black.get_string_size(n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 50).x, UiKit.bold.get_string_size(n.sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x) + 120.0
	var h := 108.0 if n.sub != "" else 74.0
	var clear := Color(UiKit.STONE, 0.0)
	var dark := Color(UiKit.STONE, 0.88 * a)
	for side in [-1.0, 1.0]:
		draw_polygon(PackedVector2Array([Vector2(960, y), Vector2(960 + side * w * 0.5, y), Vector2(960 + side * w * 0.5, y + h), Vector2(960, y + h)]), PackedColorArray([dark, clear, clear, dark]))
	UiKit.text(self, UiKit.black, n.text, Vector2(960, y + 54), 50, Color(n.color, a), HORIZONTAL_ALIGNMENT_CENTER, 10)
	UiKit.text(self, UiKit.bold, n.sub, Vector2(960, y + 90), 24, Color(UiKit.CREAM, a), HORIZONTAL_ALIGNMENT_CENTER, 8)

