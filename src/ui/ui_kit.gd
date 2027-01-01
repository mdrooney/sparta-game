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

## Par rareté (0 à 3) : la couleur double toujours le nom et le nombre de gemmes.
const RARITY_COLORS: Array[Color] = [Color("a08358"), Color("9fd0e6"), Color("b98af0"), Color("fff3b8")]
const RARITY_IDS: Array[String] = ["common", "rare", "epic", "divine"]
const GOD_COLORS := {"ares": Color("d0503c"), "athena": Color("8fb4c8"), "zeus": Color("f6d47d"), "hephaestus": Color("ff8a3c"), "hades": Color("a678dd"), "hermes": Color("9fd08a")}
## Ce que gagne chaque niveau d'un pouvoir, en clair.
const POWER_GAIN := {"royal_guard": "plus large et plus longue", "banner": "plus large et plus long", "whirlwind": "plus fort et plus long"}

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
## Noms des spectateurs : Inter, puis les polices du système pour les autres alphabets.
static var names: Font
static var theme: Theme
## Spectateurs de la partie ; null hors du jeu.
static var viewers: Viewers
static var _portraits := {}
static var _manifest := {}
static var _art := {}
static var _skins := {}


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
	var other := SystemFont.new()
	other.font_names = ["Noto Sans", "Noto Sans CJK JP", "Noto Sans Arabic", "Noto Sans Hebrew", "Noto Sans Thai", "Noto Sans Devanagari", "Segoe UI", "Yu Gothic UI",
			"Malgun Gothic", "Microsoft YaHei UI", "Nirmala UI", "Leelawadee UI", "Arial Unicode MS", "Hiragino Sans", "Apple SD Gothic Neo", "WenQuanYi Zen Hei", "FreeSans"]
	other.font_weight = 700
	var n := FontVariation.new()
	n.base_font = bold
	n.fallbacks = [other]
	names = n
	if FileAccess.file_exists("res://assets/manifest.json"):
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/manifest.json"))
		if raw is Dictionary:
			_manifest = raw
	theme = Theme.new()
	theme.default_font = bold
	theme.default_font_size = 24
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		theme.set_stylebox(state, "Button", skin("button_" + state))
	theme.set_stylebox("hover_pressed", "Button", skin("button_pressed"))
	for t: String in ["LineEdit", "TextEdit"]:
		theme.set_stylebox("normal", t, box(STONE, EDGE, 2, 12))
		theme.set_stylebox("focus", t, box(Color(0, 0, 0, 0), CREAM, 3, 12))
		theme.set_color("font_color", t, CREAM)
		theme.set_color("font_placeholder_color", t, Color(DIM, 0.7))
		theme.set_color("caret_color", t, GOLD)
		theme.set_font("font", t, names)
	var focus := skin("focus")
	for t: String in ["Button", "HSlider"]:
		theme.set_stylebox("focus", t, focus)
		for c: Array in [["font_color", CREAM], ["font_hover_color", Color.WHITE], ["font_pressed_color", GOLD], ["font_focus_color", CREAM],
				["font_hover_pressed_color", GOLD], ["font_disabled_color", Color(DIM, 0.6)]]:
			theme.set_color(c[0], t, c[1])
	theme.set_color("font_color", "Label", CREAM)
	var around := skin("panel").duplicate() as StyleBox
	around.set_content_margin_all(36)
	theme.set_stylebox("panel", "PanelContainer", around)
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


## À la fermeture : les ressources statiques seraient signalées comme fuites.
static func release() -> void:
	bold = null
	black = null
	digits = null
	names = null
	theme = null
	viewers = null
	_art.clear()
	_skins.clear()
	_portraits.clear()


static func box(bg: Color, border: Color, width := 2, margin := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_content_margin_all(margin)
	s.anti_aliasing = false
	return s


# ------------------------------------------------------------------ Habillage (section « ui » du manifest)

static func spec(name: String) -> Dictionary:
	return _manifest.get("ui", {}).get(name, {})


## Image de l'interface agrandie en pixels nets ; null si elle manque.
static func art(name: String, zoom := 2) -> Texture2D:
	var key := "%s@%d" % [name, zoom]
	if not _art.has(key):
		var file: String = spec(name).get("file", "")
		_art[key] = null
		if file != "" and ResourceLoader.exists("res://assets/" + file):
			var img := SpriteAtlas.load_image(file)
			img.resize(img.get_width() * zoom, img.get_height() * zoom, Image.INTERPOLATE_NEAREST)
			_art[key] = ImageTexture.create_from_image(img)
	return _art[key]


## Cadre extensible. Sans image : une boîte unie de même usage.
static func skin(name: String) -> StyleBox:
	if not _skins.has(name):
		var t := art(name)
		if t == null or not spec(name).has("margins"):
			_skins[name] = _plain(name)
		else:
			var s := StyleBoxTexture.new()
			s.texture = t
			s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
			s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
			var pad: Array = spec(name).get("padding", spec(name).margins)
			for side in 4:
				s.set_texture_margin(side, float(spec(name).margins[side]) * 2.0)
				s.set_content_margin(side, float(pad[side]) * 2.0)
			s.set_expand_margin_all(float(spec(name).get("expand", 0)) * 2.0)
			_skins[name] = s
	return _skins[name]


static func _plain(name: String) -> StyleBox:
	match name:
		"button_hover", "order_hover", "panel_light":
			return box(STONE_HI, GOLD if name != "panel_light" else EDGE, 2)
		"button_pressed", "order_active", "power_ready":
			return box(STONE_UP, GOLD, 4)
		"button_disabled", "order_wait", "power_empty":
			return box(STONE, Color(EDGE, 0.5), 2)
		"button_primary_normal":
			return box(Color("6e1a17"), GOLD, 3)
		"button_primary_hover", "button_primary_pressed":
			return box(Color("8f2420"), CREAM, 3)
		"focus", "card_focus":
			var f := box(Color(0, 0, 0, 0), CREAM, 3)
			f.set_expand_margin_all(4)
			return f
		"keycap":
			return box(CREAM, Color("a8966f"), 2)
		"panel", "title_band":
			return box(Color(STONE, 0.96), BRONZE, 2)
		"bar_life", "bar_fury", "bar_boss":
			return box(INK, EDGE, 2)
	return box(STONE_UP, EDGE, 2)


static func primary(b: Button) -> Button:
	for state: String in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, skin("button_primary_" + state))
	return b


## Bandeau de titre, centré en x.
static func band(parent: Node, s: String, x: float, y: float, size := 44, color := CREAM) -> Label:
	var w := ceilf((black.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 130.0) / 16.0) * 16.0
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", skin("title_band"))
	p.position = Vector2(roundf(x - w * 0.5), y)
	p.size = Vector2(w, 88)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	var l := label(p, s, Rect2(0, 0, w, 88), size, color, black, HORIZONTAL_ALIGNMENT_CENTER)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


## Jauge : cadre « bar_* » et remplissage répété. La hauteur du cadre est celle de l'image.
static func gauge(ci: CanvasItem, frame: String, r: Rect2, k: float, fill: String, plain: Color) -> void:
	ci.draw_style_box(skin(frame), r)
	var inner: Array = spec(frame).get("inner", [2, 2, 2, 2])
	var at := Rect2(r.position + Vector2(inner[0], inner[1]) * 2.0, r.size - Vector2(float(inner[0]) + float(inner[2]), float(inner[1]) + float(inner[3])) * 2.0)
	at.size.x = roundf(at.size.x * clampf(k, 0.0, 1.0) * 0.5) * 2.0
	if at.size.x <= 0.0:
		return
	var t := art(fill)
	if t:
		ci.draw_texture_rect(t, at, true)
	else:
		ci.draw_rect(at, plain)
	ci.draw_rect(Rect2(at.end.x - 2, at.position.y, 2, at.size.y), Color(1, 1, 1, 0.55))


## Médaillon d'un dieu, centré : 128 ou 64 pixels. `off` : brisé, aucun serment tenu. Sans image : un disque et son initiale.
static func medal(ci: CanvasItem, data: GameData, god: String, c: Vector2, side: float, tint := Color.WHITE, off := false) -> void:
	var t := art("medal_%s%s" % [god, "_small" if side <= 64.0 else "_off" if off else ""])
	if t:
		ci.draw_texture(t, (c - t.get_size() * 0.5).round(), tint)
		return
	ci.draw_circle(c, side * 0.5, Color(STONE * tint, tint.a))
	ci.draw_arc(c, side * 0.5 - 2.0, 0.0, TAU, 24, Color(GOD_COLORS[god] * tint, tint.a), 3.0)
	var size := int(side * 0.42)
	text(ci, black, String(data.content.gods[god].name).left(2), c + Vector2(0, size * 0.36), size, Color(GOD_COLORS[god] * tint, tint.a), HORIZONTAL_ALIGNMENT_CENTER, 0)


static func diamond(ci: CanvasItem, c: Vector2, r: float, color: Color, full := true) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
	ci.draw_colored_polygon(pts, color if full else STONE)
	pts.append(pts[0])
	ci.draw_polyline(pts, color if full else Color(color, 0.8), 2.0)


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


## Plaque de pierre. Une couleur de bord autre que celle de la pierre ajoute un filet.
static func plaque(ci: CanvasItem, r: Rect2, border := EDGE, _bg := STONE) -> void:
	ci.draw_style_box(skin("panel_light"), r)
	if border != EDGE and border != BRONZE:
		ci.draw_rect(r.grow(-5), border, false, 2.0)


static func bar(ci: CanvasItem, r: Rect2, k: float, color: Color) -> void:
	ci.draw_rect(r.grow(3), INK)
	ci.draw_rect(r, Color("3a2c20"))
	var full := Rect2(r.position, Vector2(roundf(r.size.x * clampf(k, 0.0, 1.0)), r.size.y))
	ci.draw_rect(full, color)
	ci.draw_rect(Rect2(full.position, Vector2(full.size.x, maxf(2.0, r.size.y * 0.25))), Color(1, 1, 1, 0.18))


static func keycap(ci: CanvasItem, at: Vector2, s: String, size := 20) -> float:
	var w := maxf(black.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 14, size + 10)
	var r := Rect2(at, Vector2(w, size + 10))
	ci.draw_style_box(skin("keycap"), r)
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


static func panel(parent: Node, r: Rect2, name := "panel") -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	p.add_theme_stylebox_override("panel", skin(name))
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


## Nom affiché de l'homme i : celui du spectateur qui l'incarne, sinon le sien.
static func man(data: GameData, i: int) -> String:
	var n := viewers.name_of(i) if viewers else ""
	return n if n != "" else soldier(data, i)


static func is_viewer(i: int) -> bool:
	return viewers != null and viewers.name_of(i) != ""


## Prochain seuil de serment d'un dieu ; 0 si tous sont atteints.
static func oath_goal(data: GameData, god: String, points: int) -> int:
	for o: Dictionary in data.content.gods[god].oaths:
		if points < int(o.at):
			return int(o.at)
	return 0


static func enemy(id: String, n := 1) -> String:
	var e: Array = ENEMIES.get(id, [id, id, ""])
	return e[0] if n < 2 else e[1]


## Élément débloqué par un exploit : [genre lisible, nom, identifiant d'icône].
static func reward(data: GameData, quest: Dictionary) -> Array[String]:
	var kind: String = quest.unlock[0]
	var id: String = quest.unlock[1]
	var table: Dictionary = data.bal.builds if kind == "build" else data.content[kind + "s"]
	return [{"weapon": "Arme", "boon": "Faveur", "build": "Construction", "power": "Pouvoir"}[kind], table[id].name, id]


## « Bronze manquant : 12 ». Vide si tout est disponible.
static func missing(cost: float, have: float, what: String) -> String:
	return "" if have >= cost else "Il manque %s de %s" % [grouped(ceili(cost - have)), what]


## Plus grande taille, au plus `size`, à laquelle le texte tient dans `width`.
static func fit_size(font: Font, s: String, width: float, size: int, least := 16) -> int:
	while size > least and font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		size -= 1
	return size


## Nom trop long même à la plus petite taille : on le coupe.
static func shorten(font: Font, s: String, width: float, size: int) -> String:
	if font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= width:
		return s
	while s.length() > 1 and font.get_string_size(s + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		s = s.left(-1)
	return s + "…"


## Portrait de l'homme i, dans sa tenue. S'il est roi, avec son arme.
static func likeness(i: int, king := false, weapon := "spear") -> Texture2D:
	if king:
		var t := portrait("king_" + weapon)
		return t if t else portrait("king")
	var t := portrait(CrowdView.look_of(i))
	return t if t else portrait("hoplite")


## « d'Arès », « de Zeus ».
static func of(name_: String) -> String:
	return ("d'" if name_.left(1) in ["A", "É", "H"] else "de ") + name_
