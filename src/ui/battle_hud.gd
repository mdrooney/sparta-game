## Interface de bataille : compte des vivants, ordres, roi, annonces. Lit la simulation, ne calcule aucune règle.
class_name BattleHud
extends Control

const ORDER := Vector2(116, 106)
const ORDER_Y := 966.0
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
	_journal.clear()
	_notices.clear()
	_denied_t = 0.0
	_press.clear()
	_was_ready.clear()
	invincible = false


func order_rect(i: int) -> Rect2:
	var x := 520.0 + i * (ORDER.x + 7.0) + (24.0 if i >= 3 else 0.0)
	return Rect2(Vector2(x, ORDER_Y), ORDER)


## Ordre sous le point donné, ou "".
func order_at(p: Vector2) -> String:
	for i in UiKit.ORDERS.size():
		if order_rect(i).has_point(p):
			return UiKit.ORDERS[i].id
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
						notice("LE ROI EST TOMBÉ", "%s. Un survivant court vers le casque." % UiKit.soldier(data, e[1]) if sim.allies > 0 else UiKit.soldier(data, e[1]), UiKit.ALERT, 2.0, true)
					else:
						_pending.append(UiKit.soldier(data, e[1]))
			BattleSim.Ev.NEW_KING:
				notice("LE CASQUE PASSE À %s" % UiKit.soldier(data, e[1]).to_upper(), "La Fureur retombe à zéro.", UiKit.GOLD, 2.6, true)
			BattleSim.Ev.SPAWN_BOSS:
				var id := sim.enemy_ids[e[2]]
				notice(UiKit.enemy(id).to_upper(), "Réponse : %s." % UiKit.ENEMIES[id][2], UiKit.ALERT, 3.0)
			BattleSim.Ev.PICKUP:
				notice(UiKit.DROPS[e[3]][0].to_upper(), _sentence(UiKit.DROPS[e[3]][1]), UiKit.GOLD, 1.6)
			BattleSim.Ev.DENIED:
				deny(reason(e[1]))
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
	return "Le roi est à terre : pas d'ordre avant deux secondes"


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
		_journal.append({"text": line, "t": 6.0})
		if _journal.size() > JOURNAL_LINES:
			_journal.remove_at(0)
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
	_draw_orders()
	_draw_boons()
	_draw_journal()
	_draw_notice()
	if hints:
		hints.draw(self)
	if _denied_t > 0.0:
		var a := minf(1.0, _denied_t / 0.3)
		var w := UiKit.bold.get_string_size(_denied, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		draw_rect(Rect2(960 - w * 0.5 - 22, 922, w + 44, 36), Color(UiKit.STONE, 0.94 * a))
		draw_rect(Rect2(960 - w * 0.5 - 22, 922, 6, 36), Color(UiKit.ALERT, a))
		UiKit.text(self, UiKit.bold, _denied, Vector2(960, 949), 24, Color(UiKit.ALERT, a), HORIZONTAL_ALIGNMENT_CENTER, 0)
	if debug_text != "":
		UiKit.text(self, UiKit.bold, debug_text, Vector2(24, 912), 20, UiKit.GOOD)


func _draw_wave() -> void:
	UiKit.plaque(self, Rect2(24, 8, 400, 80))
	UiKit.text(self, UiKit.black, "VAGUE %d" % sim.wave, Vector2(44, 46), 34, UiKit.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 0)
	var left := sim.enemies_left()
	UiKit.text(self, UiKit.digits, UiKit.grouped(left), Vector2(404, 46), 30, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, 0)
	UiKit.text(self, UiKit.bold, "Ennemis restants", Vector2(44, 74), 18, UiKit.DIM, HORIZONTAL_ALIGNMENT_LEFT, 0)
	UiKit.bar(self, Rect2(214, 62, 190, 10), float(left) / maxi(sim.wave_total, 1), Color("7f86b5"))


## Le compte des vivants : l'élément le plus fort de l'écran.
func _draw_count() -> void:
	var last := sim.allies < sim.rows.size() * 2
	UiKit.plaque(self, Rect2(700, 4, 520, 90), UiKit.CARMINE if _pulse > 0.0 or last else UiKit.BRONZE, Color(UiKit.STONE, 0.96))
	UiKit.text(self, UiKit.bold, "DEBOUT" if not last else "DERNIER", Vector2(720, 46), 20, UiKit.DIM if not last else UiKit.ALERT, HORIZONTAL_ALIGNMENT_LEFT, 0)
	UiKit.text(self, UiKit.bold, "" if not last else "CARRÉ", Vector2(720, 70), 20, UiKit.ALERT, HORIZONTAL_ALIGNMENT_LEFT, 0)
	var k := 1.0 + 0.16 * _pulse * _pulse
	draw_set_transform(Vector2(936, 50), 0.0, Vector2(k, k))
	UiKit.text(self, UiKit.digits, str(sim.allies), Vector2(0, 31), 88, UiKit.CREAM.lerp(Color("ff6a4d"), _pulse), HORIZONTAL_ALIGNMENT_CENTER, 10)
	draw_set_transform(Vector2.ZERO)
	UiKit.text(self, UiKit.digits, "/ %d" % int(data.bal.ally.count), Vector2(1040, 80), 38, UiKit.DIM, HORIZONTAL_ALIGNMENT_LEFT, 0)
	if _lost_t > 0.0:
		UiKit.text(self, UiKit.digits, "−%d" % _lost, Vector2(1200, 40), 30, Color(UiKit.ALERT, minf(1.0, _lost_t / 0.4)), HORIZONTAL_ALIGNMENT_RIGHT, 0)


func _draw_stock() -> void:
	UiKit.plaque(self, Rect2(1496, 8, 400, 80))
	var x := 1512.0
	for s: Array in [["bronze", campaign.bronze, "Bronze"], ["corpses", sim.corpses, "Corps"], ["wood", campaign.wood, "Bois"]]:
		UiKit.image(self, UiKit.icon(s[0]), Rect2(x, 16, 32, 32))
		UiKit.text(self, UiKit.digits, UiKit.grouped(int(s[1])), Vector2(x + 38, 43), 28, UiKit.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 0)
		UiKit.text(self, UiKit.bold, s[2], Vector2(x, 74), 18, UiKit.DIM, HORIZONTAL_ALIGNMENT_LEFT, 0)
		x += 150.0 if s[0] == "bronze" else 118.0


func _draw_bosses() -> void:
	var y := 106.0
	for b in sim.bosses.slice(0, 2):
		var id := sim.enemy_ids[sim.type[b]]
		var r := Rect2(620, y + 28, 680, 18)
		UiKit.text(self, UiKit.black, UiKit.enemy(id), Vector2(620, y + 20), 24)
		UiKit.text(self, UiKit.digits, "%d %%" % ceili(100.0 * sim.hp[b] / sim.max_hp[b]), Vector2(1300, y + 20), 22, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
		UiKit.bar(self, r, sim.hp[b] / sim.max_hp[b], Color("8d7bd0"))
		if sim.stun[b] > 0.0:
			UiKit.text(self, UiKit.black, "ÉTOURDI", Vector2(960, y + 20), 22, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		y += 56.0


func _draw_king() -> void:
	UiKit.plaque(self, Rect2(24, ORDER_Y, 472, ORDER.y))
	var down := sim.king_down > 0.0 or not sim.alive[sim.king]
	if down:
		UiKit.text(self, UiKit.black, "LE CASQUE EST À TERRE", Vector2(44, 1000), 24, UiKit.ALERT, HORIZONTAL_ALIGNMENT_LEFT, 0)
		UiKit.bar(self, Rect2(46, 1024, 428, 18), 1.0 - sim.king_down / float(data.bal.king.succession), UiKit.GOLD)
		return
	var hp := sim.hp[sim.king]
	var top := sim.max_hp[sim.king]
	UiKit.text(self, UiKit.bold, "%s, roi" % UiKit.soldier(data, sim.king), Vector2(44, 994), 22, UiKit.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 0)
	UiKit.text(self, UiKit.digits, "%d / %d" % [ceili(hp), int(top)], Vector2(476, 994), 22, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, 0)
	var low := hp < top * 0.3
	UiKit.bar(self, Rect2(46, 1004, 428, 20), hp / top, UiKit.CARMINE if not low or int(clock * 5.0) % 2 == 0 else UiKit.ALERT)
	var full := sim.fury >= float(data.bal.warcry.fury_max)
	UiKit.text(self, UiKit.bold, "Fureur" if not full else "Fureur pleine", Vector2(44, 1058), 20, UiKit.DIM if not full else UiKit.GOLD, HORIZONTAL_ALIGNMENT_LEFT, 0)
	UiKit.bar(self, Rect2(196, 1043, 278, 14), sim.fury / float(data.bal.warcry.fury_max), UiKit.BRONZE if not full else UiKit.GOLD.lerp(Color.WHITE, 0.25 + 0.25 * sin(clock * 6.0)))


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
		var glow: float = _press.get(id, 0.0)
		draw_rect(r, UiKit.STONE_HI if active or hover == id else UiKit.STONE_UP)
		if i >= 4 and fill < 1.0:
			var h := roundf(r.size.y * clampf(fill, 0.0, 1.0))
			draw_rect(r, Color(UiKit.STONE, 0.95))
			draw_rect(Rect2(r.position.x, r.end.y - h, r.size.x, h), Color(UiKit.STONE_HI, 0.9))
		var special := id == "warcry" and ready
		draw_rect(r.grow(-1), UiKit.GOLD if active or special or hover == id else UiKit.EDGE, false, 2.0)
		if active:
			# La posture tenue : cadre épais et languette, pas seulement une couleur.
			draw_rect(r.grow(-2), UiKit.GOLD, false, 4.0)
			draw_colored_polygon(PackedVector2Array([Vector2(r.get_center().x - 12, r.position.y - 1), Vector2(r.get_center().x + 12, r.position.y - 1), Vector2(r.get_center().x, r.position.y + 11)]), UiKit.GOLD)
		if glow > 0.0:
			draw_rect(r, Color(UiKit.GOLD, 0.45 * glow))
		var tint := Color.WHITE if ready else Color(0.6, 0.56, 0.5)
		UiKit.image(self, UiKit.icon(id), Rect2(r.get_center().x - 24, r.position.y + (16 if i < 4 else 6), 48, 48), tint)
		UiKit.text(self, UiKit.black, o.name, Vector2(r.get_center().x, r.position.y + (90 if i < 4 else 74)), 19, UiKit.CREAM if ready else UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER, 4)
		if i >= 4:
			UiKit.text(self, UiKit.bold, note, Vector2(r.get_center().x, r.position.y + 96), 18, UiKit.GOLD if ready else UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER, 4)
		UiKit.keycap(self, r.position + Vector2(5, 5), input.label(id), 16)
	if hover != "" and _denied_t <= 0.0:
		for o: Dictionary in UiKit.ORDERS:
			if o.id == hover:
				var w := UiKit.bold.get_string_size(o.tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
				UiKit.plaque(self, Rect2(960 - w * 0.5 - 20, 920, w + 40, 38))
				UiKit.text(self, UiKit.bold, o.tip, Vector2(960, 947), 22, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 0)


## Effets en cours (avec durée) puis faveurs acquises.
func _draw_boons() -> void:
	UiKit.plaque(self, Rect2(1424, ORDER_Y, 472, ORDER.y))
	var x := 1438.0
	for e: Array in [["warcry", sim.warcry_time], ["rage", sim.rage_time], ["aegis", 0.0 if invincible else sim.aegis_time]]:
		if e[1] > 0.0:
			draw_rect(Rect2(x, 974, 100, 42), UiKit.STONE_HI)
			draw_rect(Rect2(x, 974, 100, 42), UiKit.GOLD, false, 2.0)
			UiKit.image(self, UiKit.icon(e[0]), Rect2(x + 6, 979, 32, 32))
			UiKit.text(self, UiKit.digits, "%d s" % ceili(e[1]), Vector2(x + 44, 1003), 22, UiKit.GOLD, HORIZONTAL_ALIGNMENT_LEFT, 0)
			x += 108.0
	if x < 1440.0:
		UiKit.text(self, UiKit.bold, "Faveurs" if not campaign.boons.is_empty() else "Aucune faveur pour l'instant", Vector2(1440, 1002), 20, UiKit.DIM, HORIZONTAL_ALIGNMENT_LEFT, 0)
	x = 1438.0
	var ids: Array = campaign.boons.keys()
	var step := minf(46.0, 446.0 / maxi(ids.size(), 1))
	var side := minf(32.0, step - 2.0) # plus de neuf faveurs : icônes plus petites, jamais superposées
	for id: String in ids:
		UiKit.image(self, UiKit.icon(id), Rect2(x, 1042 - side * 0.5, side, side))
		if campaign.boons[id] > 1:
			UiKit.text(self, UiKit.black, "×%d" % campaign.boons[id], Vector2(x + minf(40.0, step), 1066), 16, UiKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 5)
		x += step


func _draw_journal() -> void:
	var y := 122.0
	for j in _journal:
		UiKit.text(self, UiKit.bold, j.text, Vector2(28, y), 20, Color(UiKit.CREAM, 0.9 * clampf(j.t, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_LEFT, 6)
		y += 27.0


func _draw_notice() -> void:
	if _notices.is_empty():
		return
	var n: Dictionary = _notices[0]
	var a := minf(minf(1.0, n.t / 0.3), (n.total - n.t) / 0.12 + 0.2)
	var y := 172.0
	var w := maxf(UiKit.black.get_string_size(n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 50).x, UiKit.bold.get_string_size(n.sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x) + 120.0
	var h := 108.0 if n.sub != "" else 74.0
	var clear := Color(UiKit.STONE, 0.0)
	var dark := Color(UiKit.STONE, 0.88 * a)
	for side in [-1.0, 1.0]:
		draw_polygon(PackedVector2Array([Vector2(960, y), Vector2(960 + side * w * 0.5, y), Vector2(960 + side * w * 0.5, y + h), Vector2(960, y + h)]), PackedColorArray([dark, clear, clear, dark]))
	UiKit.text(self, UiKit.black, n.text, Vector2(960, y + 54), 50, Color(n.color, a), HORIZONTAL_ALIGNMENT_CENTER, 10)
	UiKit.text(self, UiKit.bold, n.sub, Vector2(960, y + 90), 24, Color(UiKit.CREAM, a), HORIZONTAL_ALIGNMENT_CENTER, 8)

