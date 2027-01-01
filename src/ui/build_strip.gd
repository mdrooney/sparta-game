## Le « build » d'un coup d'œil : les six dieux, toujours à la même place, leurs points, le prochain serment, les serments tenus.
class_name BuildStrip
extends Control

const GODS: Array[String] = ["ares", "athena", "zeus", "hephaestus", "hades", "hermes"]

var campaign: Campaign
var large := false


static func make(parent: Node, c: Campaign, r: Rect2) -> BuildStrip:
	var b := BuildStrip.new()
	b.campaign = c
	b.position = r.position
	b.size = r.size
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(b)
	return b


## Grand panneau « Serments » : médaillons de 128, points, état.
static func panel(parent: Node, c: Campaign, r: Rect2) -> BuildStrip:
	var p := UiKit.panel(parent, r)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b := make(p, c, Rect2(Vector2(24, 0), r.size - Vector2(36, 0)))
	b.large = true
	return b


func _draw() -> void:
	if large:
		_paint_large()
	else:
		paint(self, campaign, Rect2(Vector2.ZERO, size))


func _paint_large() -> void:
	UiKit.text(self, UiKit.black, "SERMENTS", Vector2(size.x * 0.5 - 6.0, 36), 24, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 0)
	var step := size.x / GODS.size()
	for k in GODS.size():
		var god := GODS[k]
		var have := int(campaign.points.get(god, 0))
		var goal := UiKit.oath_goal(campaign.data, god, have)
		var held := 0
		for o: Dictionary in campaign.data.content.gods[god].oaths:
			held += 1 if have >= int(o.at) else 0
		var x := k * step
		UiKit.medal(self, campaign.data, god, Vector2(x + 66, 116), 128.0, Color.WHITE, held == 0)
		UiKit.text(self, UiKit.black, campaign.data.content.gods[god].name, Vector2(x + 138, 88), 20, UiKit.CREAM if have > 0 else UiKit.DIM, HORIZONTAL_ALIGNMENT_LEFT, 0)
		UiKit.text(self, UiKit.digits, "%d / %d" % [have, goal] if goal > 0 else str(have), Vector2(x + 138, 120), 22, UiKit.GOLD if have > 0 else UiKit.DIM, HORIZONTAL_ALIGNMENT_LEFT, 0)
		for p in 3:
			UiKit.diamond(self, Vector2(x + 146 + p * 20, 142), 7.0, UiKit.GOLD if p < held else UiKit.EDGE, p < held)


## Ce que la bulle d'aide dit du dieu survolé.
func _get_tooltip(at: Vector2) -> String:
	var god := GODS[clampi(int(at.x / (size.x / GODS.size())), 0, GODS.size() - 1)]
	return describe(campaign, god)


static func describe(c: Campaign, god: String) -> String:
	var g: Dictionary = c.data.content.gods[god]
	var have := int(c.points.get(god, 0))
	var out := "%s, %s : %s" % [g.name, String(g.style).to_lower(), UiKit.plural(have, "point", "points")]
	for o: Dictionary in g.oaths:
		out += "\n%s %d points : %s" % ["✓" if have >= int(o.at) else "–", int(o.at), o.desc]
	return out


## Six médaillons dans le rectangle ; la hauteur fixe leur taille.
static func paint(ci: CanvasItem, c: Campaign, r: Rect2) -> void:
	var step := r.size.x / GODS.size()
	var side := minf(64.0, r.size.y - 26.0)
	for k in GODS.size():
		var god := GODS[k]
		var have := int(c.points.get(god, 0))
		var goal := UiKit.oath_goal(c.data, god, have)
		var x := r.position.x + (k + 0.5) * step
		UiKit.medal(ci, c.data, god, Vector2(x, r.position.y + side * 0.5), side, Color.WHITE if have > 0 else Color(0.5, 0.47, 0.44, 0.75))
		var held := 0
		for o: Dictionary in c.data.content.gods[god].oaths:
			held += 1 if have >= int(o.at) else 0
		for p in 3: # un losange par serment : plein s'il est tenu
			if have > 0:
				UiKit.diamond(ci, Vector2(x + side * 0.5 + 4.0, r.position.y + side - 8.0 - p * 15.0), 6.0, UiKit.GOLD, p < held)
		UiKit.text(ci, UiKit.digits, "%d/%d" % [have, goal] if goal > 0 else str(have), Vector2(x, r.position.y + side + 22.0), 20, UiKit.CREAM if have > 0 else Color(UiKit.DIM, 0.7), HORIZONTAL_ALIGNMENT_CENTER, 4)


## Bande complète pour la pause, le camp et la fin : serments, puis les pouvoirs du roi.
static func summary(parent: Node, c: Campaign, r: Rect2) -> Panel:
	var p := UiKit.panel(parent, r, "panel_light")
	var w := r.size.x - 20.0
	var powers := minf(w * 0.42, 420.0)
	make(p, c, Rect2(10, (r.size.y - 92.0) * 0.5 + 2.0, w - powers, 90))
	for k in 2:
		var x := w - powers + 14.0 + k * powers * 0.5
		var y := (r.size.y - 64.0) * 0.5
		if k >= c.sim.powers.size():
			UiKit.label(p, "Pouvoir à venir", Rect2(x, y, powers * 0.5 - 8.0, 64), 17, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			continue
		var d := c.sim.powers[k]
		var name_: String = c.data.content.powers[d.id].name
		UiKit.picture(p, UiKit.icon(d.id), Rect2(x, y, 64, 64))
		# Un nom long passe sur deux lignes, appuyé sur le niveau.
		UiKit.label(p, name_, Rect2(x + 70, y - 8, powers * 0.5 - 76.0, 46), 17, UiKit.CREAM, UiKit.black, HORIZONTAL_ALIGNMENT_LEFT, true).vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		UiKit.label(p, "Niveau %d" % d.level, Rect2(x + 70, y + 38, powers * 0.5 - 76.0, 26), 18, UiKit.GOLD)
	return p


## Toutes les faveurs prises, avec leur nombre ; le cumul dans la bulle d'aide.
static func boon_icons(parent: Node, c: Campaign, at: Vector2, per_row: int, step := Vector2(50, 36)) -> void:
	var k := 0
	for id: String in c.boons:
		var pic := UiKit.picture(parent, UiKit.icon(id), Rect2(at + Vector2(k % per_row, k / per_row) * step, Vector2(32, 32)))
		pic.mouse_filter = Control.MOUSE_FILTER_STOP
		pic.tooltip_text = "%s : %s" % [c.data.content.boons[id].name, UiKit.fr(c.boon_total_text(id)) if c.boon_totals.has(id) else c.data.content.boons[id].name]
		if c.boons[id] > 1:
			var l := UiKit.label(parent, "×%d" % c.boons[id], Rect2(pic.position + Vector2(18, 14), Vector2(32, 22)), 16, UiKit.GOLD, UiKit.black)
			l.add_theme_constant_override("outline_size", 5)
			l.add_theme_color_override("font_outline_color", UiKit.INK)
		k += 1
