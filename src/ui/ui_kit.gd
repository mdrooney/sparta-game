## Charte de l'interface : pierre sombre, filets de bronze, texte crème. Couleurs, thème, dessin, textes communs.
class_name UiKit
extends RefCounted

const CREAM := Color("f3e9d2")
const DIM := Color("bfb193")
const BRONZE := Color("b98a3e")
const GOLD := Color("e6c27a")
const CARMINE := Color("c23a2b")
const ALERT := Color("ff9b7a")
const GOOD := Color("b7d08a")
const STONE := Color("17110d")
const STONE_UP := Color("2a2019")
const STONE_HI := Color("3b2d21")
const EDGE := Color("6b5026")
const INK := Color(0.055, 0.04, 0.03, 0.92)

const ORDERS: Array[Dictionary] = [
	{"id": "phalanx", "name": "Phalange", "tip": "Bloque de face, deux rangs frappent. Lente, craint les zones."},
	{"id": "assault", "name": "Assaut", "tip": "Dégâts ×1,5, chacun poursuit. Bloque peu, la ligne se disloque."},
	{"id": "tortoise", "name": "Tortue", "tip": "Arrête presque toutes les flèches. Ne frappe pas."},
	{"id": "line", "name": "Ligne ici", "tip": "La première ligne se reforme devant le roi."},
	{"id": "javelins", "name": "Javelots", "tip": "Salve de toute la troupe. Volées rendues à chaque vague."},
	{"id": "wall", "name": "Mur", "tip": "Un mur de cadavres se dresse devant le roi."},
	{"id": "warcry", "name": "Alala !", "tip": "Fureur pleine : ennemis étourdis, dégâts ×1,6."},
]
## Ennemis : singulier, pluriel, réponse (DESIGN.md §4).
const ENEMIES := {
	"levy": ["Levée", "Levées", "tenir en phalange"],
	"archer": ["Archer", "Archers", "tortue, puis assaut ou javelots"],
	"hound": ["Chien de guerre", "Chiens de guerre", "le roi derrière la ligne"],
	"mask": ["Masque", "Masques", "javelots et cri de guerre"],
	"alchemist": ["Alchimiste", "Alchimistes", "déplacer la ligne hors du cercle"],
	"brute": ["Brute", "Brutes", "parade du roi, pieux"],
	"minotaur": ["Minotaure", "Minotaures", "mur, pieux ou parade"],
	"elephant": ["Éléphant de guerre", "Éléphants de guerre", "pieux contre la charge, parade"],
	"cyclops": ["Cyclope", "Cyclopes", "sortir du cercle, parade au sol"],
	"godking": ["Roi-dieu", "Rois-dieux", "s'écarter de la foudre, parade"],
}
const DROPS := {
	"wine": ["Vin", "les hommes proches sont soignés"],
	"rage": ["Rage d'Arès", "dégâts doublés"],
	"aegis": ["Égide", "la troupe est invulnérable"],
	"zeus": ["Foudre", "douze ennemis frappés"],
	"bundle": ["Faisceau", "une volée de javelots de plus"],
}
const EPITHETS: Array[String] = ["le Jeune", "le Roux", "le Borgne", "le Muet", "le Grand", "le Hardi", "le Balafré", "le Potier", "le Pieux", "le Sombre", "le Veuf", "le Rapide"]
const ROMAN: Array[String] = ["", " II", " III", " IV", " V", " VI", " VII", " VIII", " IX", " X"]

static var bold: Font
static var black: Font
static var digits: Font
static var theme: Theme
static var _portraits := {}
static var _manifest := {}


static func setup() -> void:
	if theme:
		return
	bold = load("res://assets/fonts/Inter-Bold.otf")
	black = load("res://assets/fonts/Inter-Black.otf")
	# Chiffres de même largeur : un compteur ne tremble pas.
	var v := FontVariation.new()
	v.base_font = black
	v.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}
	digits = v
	theme = Theme.new()
	theme.default_font = bold
	theme.default_font_size = 24
	for s: Array in [["normal", STONE_UP, EDGE, 2], ["hover", STONE_HI, GOLD, 2], ["pressed", STONE, GOLD, 3], ["disabled", STONE, Color(EDGE, 0.5), 2]]:
		theme.set_stylebox(s[0], "Button", box(s[1], s[2], s[3]))
		theme.set_stylebox(s[0], "CheckButton", box(s[1], s[2], s[3]))
	var focus := box(Color(0, 0, 0, 0), CREAM, 3)
	focus.set_expand_margin_all(3)
	for t: String in ["Button", "CheckButton", "HSlider"]:
		theme.set_stylebox("focus", t, focus)
		for c: Array in [["font_color", CREAM], ["font_hover_color", Color.WHITE], ["font_pressed_color", GOLD], ["font_focus_color", CREAM],
				["font_hover_pressed_color", GOLD], ["font_disabled_color", Color(DIM, 0.6)]]:
			theme.set_color(c[0], t, c[1])
	theme.set_color("font_color", "Label", CREAM)
	theme.set_stylebox("panel", "PanelContainer", box(Color(STONE, 0.96), BRONZE, 2, 28))
	var rail := box(STONE, EDGE, 2, 0)
	rail.content_margin_top = 8
	rail.content_margin_bottom = 8
	theme.set_stylebox("slider", "HSlider", rail)
	theme.set_stylebox("grabber_area", "HSlider", box(BRONZE, EDGE, 2, 0))
	theme.set_stylebox("grabber_area_highlight", "HSlider", box(GOLD, EDGE, 2, 0))
	theme.set_stylebox("scroll", "VScrollBar", box(STONE, EDGE, 1, 4))
	theme.set_stylebox("grabber", "VScrollBar", box(BRONZE, BRONZE, 0, 4))
	theme.set_stylebox("grabber_highlight", "VScrollBar", box(GOLD, GOLD, 0, 4))
	theme.set_stylebox("grabber_pressed", "VScrollBar", box(GOLD, GOLD, 0, 4))
	if FileAccess.file_exists("res://assets/manifest.json"):
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/manifest.json"))
		if raw is Dictionary:
			_manifest = raw


## À la fermeture : les ressources statiques seraient signalées comme fuites.
static func release() -> void:
	bold = null
	black = null
	digits = null
	theme = null
	_portraits.clear()


static func box(bg: Color, border: Color, width := 2, margin := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_content_margin_all(margin)
	s.anti_aliasing = false
	return s


# ------------------------------------------------------------------ Images

static func icon(id: String) -> Texture2D:
	return Icons.get_icon(id)


## Image de repos d'un personnage, tirée de sa planche.
static func portrait(id: String) -> Texture2D:
	if _portraits.has(id):
		return _portraits[id]
	var out: AtlasTexture = null
	var c: Dictionary = _manifest.get("characters", {}).get(id, {})
	var path: String = "res://assets/" + String(c.get("file", "")).trim_prefix("assets/")
	if c.has("file") and ResourceLoader.exists(path):
		var sheet: Texture2D = load(path)
		var r := Rect2(0, float(c.animations.idle.row) * c.frame_height, c.frame_width, c.frame_height)
		# Recadré sur le dessin : les planches gardent de l'air autour.
		var used := sheet.get_image().get_region(Rect2i(r)).get_used_rect()
		out = AtlasTexture.new()
		out.atlas = sheet
		out.region = Rect2(r.position + Vector2(used.position), used.size)
	_portraits[id] = out
	return out


# ------------------------------------------------------------------ Dessin direct

static func text(ci: CanvasItem, font: Font, s: String, at: Vector2, size: int, color := CREAM, align := HORIZONTAL_ALIGNMENT_LEFT, outline := 6) -> float:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		at.x -= w * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		at.x -= w
	at = at.round()
	if outline > 0:
		ci.draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(INK, INK.a * color.a))
	ci.draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	return w


## Plaque de pierre à filet de bronze, coins marqués.
static func plaque(ci: CanvasItem, r: Rect2, border := EDGE, bg := Color(STONE, 0.93)) -> void:
	ci.draw_rect(r, bg)
	ci.draw_rect(r.grow(-1), border, false, 2.0)
	for c: Vector2 in [r.position, Vector2(r.end.x - 6, r.position.y), Vector2(r.position.x, r.end.y - 6), r.end - Vector2(6, 6)]:
		ci.draw_rect(Rect2(c, Vector2(6, 6)), BRONZE)


static func bar(ci: CanvasItem, r: Rect2, k: float, color: Color) -> void:
	ci.draw_rect(r.grow(3), INK)
	ci.draw_rect(r, Color("3a2c20"))
	var full := Rect2(r.position, Vector2(roundf(r.size.x * clampf(k, 0.0, 1.0)), r.size.y))
	ci.draw_rect(full, color)
	ci.draw_rect(Rect2(full.position, Vector2(full.size.x, maxf(2.0, r.size.y * 0.25))), Color(1, 1, 1, 0.18))


static func keycap(ci: CanvasItem, at: Vector2, s: String, size := 20) -> float:
	var w := maxf(black.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 14, size + 10)
	var r := Rect2(at, Vector2(w, size + 8))
	ci.draw_rect(r, CREAM)
	ci.draw_rect(Rect2(r.position.x, r.end.y - 3, w, 3), Color("a8966f"))
	text(ci, black, s, r.position + Vector2(w * 0.5, size + 1), size, STONE, HORIZONTAL_ALIGNMENT_CENTER, 0)
	return w


static func image(ci: CanvasItem, t: Texture2D, r: Rect2, tint := Color.WHITE) -> void:
	if t:
		ci.draw_texture_rect(t, r, false, tint)


## Dessine une image dans un cadre sans la déformer, posée en bas au centre, à une échelle entière si possible.
static func fit(ci: CanvasItem, t: Texture2D, r: Rect2) -> void:
	if t == null:
		return
	var s := t.get_size()
	var k := minf(r.size.x / s.x, r.size.y / s.y)
	if k >= 1.0:
		k = floorf(k)
	var d := s * k
	ci.draw_texture_rect(t, Rect2((r.position + Vector2((r.size.x - d.x) * 0.5, r.size.y - d.y)).round(), d.round()), false)


# ------------------------------------------------------------------ Contrôles

static func label(parent: Node, s: String, r: Rect2, size := 22, color := CREAM, font: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT, wrap := false) -> Label:
	var l := Label.new()
	l.text = s
	l.position = r.position
	l.size = r.size
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_override("font", font if font else bold)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.add_theme_constant_override("line_spacing", 0)
	parent.add_child(l)
	if wrap:
		l.size = r.size
	return l


static func button(parent: Node, s: String, r: Rect2, action: Callable, size := 26) -> Button:
	var b := Button.new()
	b.text = s
	b.position = r.position
	b.size = r.size
	b.custom_minimum_size = r.size
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(action)
	# Après un clic, le bouton rend le focus : sinon Espace le rappuierait.
	b.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and not e.pressed:
			b.release_focus.call_deferred())
	parent.add_child(b)
	return b


static func picture(parent: Node, t: Texture2D, r: Rect2) -> TextureRect:
	var p := TextureRect.new()
	p.texture = t
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


static func panel(parent: Node, r: Rect2, border := BRONZE, bg := Color(STONE, 0.95)) -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	p.add_theme_stylebox_override("panel", box(bg, border))
	parent.add_child(p)
	return p


# ------------------------------------------------------------------ Textes

## Pas de coupure de ligne avant un signe %.
static func fr(s: String) -> String:
	return s.replace(" %", "\u00a0%")


static func grouped(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += "\u202f"
		out += s[i]
	return ("-" if n < 0 else "") + out


static func clock(seconds: float) -> String:
	return "%d min %02d" % [int(seconds) / 60, int(seconds) % 60]


static func plural(n: int, one: String, many: String) -> String:
	return "%s %s" % [grouped(n), one if n < 2 else many]


## Nom unique de l'homme i parmi les 300.
static func soldier(data: GameData, i: int) -> String:
	var names: Array = data.content.names
	var k := i % names.size()
	var group := i / names.size()
	if group == 0:
		return names[k]
	if group < 3:
		return "%s %s" % [names[k], EPITHETS[(k * 7 + group * 5) % EPITHETS.size()]]
	return names[k] + ROMAN[mini(group, ROMAN.size() - 1)]


static func enemy(id: String, n := 1) -> String:
	var e: Array = ENEMIES.get(id, [id, id, ""])
	return e[0] if n < 2 else e[1]


## Élément débloqué par un exploit : [genre lisible, nom, identifiant d'icône].
static func reward(data: GameData, quest: Dictionary) -> Array[String]:
	var kind: String = quest.unlock[0]
	var id: String = quest.unlock[1]
	var table: Dictionary = data.bal.builds if kind == "build" else data.content[kind + "s"]
	return [{"weapon": "Arme", "boon": "Faveur", "build": "Construction"}[kind], table[id].name, id]


## « Bronze manquant : 12 ». Vide si tout est disponible.
static func missing(cost: float, have: float, what: String) -> String:
	return "" if have >= cost else "Il manque %s de %s" % [grouped(ceili(cost - have)), what]
