## Regroupe personnages, décors, icônes et effets dans une seule texture, pour dessiner la foule triée en un appel.
## Tout vient de assets/manifest.json ; seul assets/fx.png a une grille fixe (cases de 48, liste FX).
class_name SpriteAtlas
extends RefCounted

const MANIFEST := "res://assets/manifest.json"
const MAX_SHEETS := 48
const FX_CELL := 48
const FX: Array[String] = ["shadow", "shield_up", "shield_front", "spear_low", "arrow", "javelin", "stuck_arrow", "stuck_javelin", "star",
		"stain1", "stain2", "stain3", "disc", "chevron", "shield_bit", "pot"]

var texture: ImageTexture
var size := Vector2.ZERO
var scale := 2.0
var manifest: Dictionary
## Nom vers numéro de planche dans le shader.
var index := {}
var frames := PackedVector4Array()
var anchors := PackedVector2Array()
## Par planche : {nom d'animation: {row, frames, fps, hit_frame}}.
var animations: Array[Dictionary] = []
## Hauteur du dessin de repos au-dessus de l'ancre, en pixels source (pour poser barres et repères).
var tops := PackedFloat32Array()
var fx := 0
var icons := -1
var icon_columns := 8

## Insignes des vétérans, tirés de la section « ui » : nom vers nombre de chevrons (0 : couronne).
const BADGES := {"rank_1": 1, "rank_2": 2, "rank_3": 3, "laurel_small": 0}

static var _shared: SpriteAtlas


static func shared() -> SpriteAtlas:
	if _shared == null:
		_shared = SpriteAtlas.new()
	return _shared


func _init() -> void:
	manifest = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	scale = manifest.get("display_scale", 2.0)
	var images: Array[Image] = []
	for name: String in manifest.characters:
		var c: Dictionary = manifest.characters[name]
		images.append(load_image(c.file))
		_add(name, Vector2(c.frame_width, c.frame_height), Vector2(c.anchor[0], c.anchor[1]))
		var anims := {}
		for a: String in ["idle", "walk", "attack"]:
			var d: Dictionary = c.animations.get(a, c.animations.idle)
			anims[a] = {"row": int(d.row), "frames": maxi(int(d.frames), 1), "fps": float(d.get("fps", 10)), "hit_frame": int(d.get("hit_frame", int(d.frames) / 2))}
		if c.animations.has("heavy"): # facultative : frappe chargée du roi
			var h: Dictionary = c.animations.heavy
			anims.heavy = {"row": int(h.row), "frames": maxi(int(h.frames), 1), "fps": float(h.get("fps", 12)), "hit_frame": int(h.get("hit_frame", 1))}
		if c.animations.has("death"): # facultative : sinon BodiesView bascule l'image de repos
			anims.death = {"row": int(c.animations.death.row), "frames": maxi(int(c.animations.death.frames), 1), "fps": float(c.animations.death.get("fps", 10))}
		animations[-1] = anims
	for name: String in manifest.props:
		var p: Dictionary = manifest.props[name]
		images.append(load_image(p.file))
		_add(name, Vector2(p.width, p.height), Vector2(p.anchor[0], p.anchor[1]))
	if manifest.has("icons"):
		images.append(load_image(manifest.icons.file))
		icons = frames.size()
		icon_columns = int(manifest.icons.columns)
		_add("_icons", Vector2.ONE * float(manifest.icons.size), Vector2.ONE * float(manifest.icons.size) * 0.5)
	for name: String in BADGES:
		var b: Dictionary = manifest.get("ui", {}).get(name, {})
		if b.has("file") and ResourceLoader.exists("res://assets/" + str(b.file)):
			images.append(load_image(b.file))
			_add(name, Vector2(b.width, b.height), Vector2(b.anchor[0], b.anchor[1]))
		else:
			images.append(_badge(BADGES[name]))
			_add(name, images[-1].get_size(), Vector2(6, images[-1].get_height() - 1))
	fx = frames.size()
	images.append(load_image("fx.png"))
	_add("_fx", Vector2.ONE * FX_CELL, Vector2.ONE * FX_CELL * 0.5)
	assert(frames.size() <= MAX_SHEETS)
	_pack(images)


## Repli : chevrons empilés, ou deux branches pour la couronne.
static func _badge(chevrons: int) -> Image:
	var h := 4 + 4 * maxi(chevrons, 2)
	var img := Image.create_empty(13, h, false, Image.FORMAT_RGBA8)
	for x in 13:
		for k in maxi(chevrons, 1):
			var y := (absi(x - 6) / 2 + 1 + k * 4) if chevrons > 0 else h - 2 - absi(x - 6) * (h - 4) / 6
			for d: int in [-1, 1, 0]:
				if y + d >= 0 and y + d < h:
					img.set_pixel(x, y + d, Color("#e6c27a") if d == 0 else Color("#1a0f08"))
	return img


## Rangement par étagères, des planches les plus hautes aux plus basses.
func _pack(images: Array[Image]) -> void:
	var order := range(images.size())
	order.sort_custom(func(a: int, b: int) -> bool: return images[a].get_height() > images[b].get_height())
	var width := 2048
	for img in images:
		width = maxi(width, img.get_width())
	var at := Vector2i.ZERO
	var shelf := 0
	var spots := {}
	for i: int in order:
		if at.x + images[i].get_width() > width:
			at = Vector2i(0, at.y + shelf)
			shelf = 0
		spots[i] = at
		at.x += images[i].get_width()
		shelf = maxi(shelf, images[i].get_height())
	var sheet := Image.create_empty(width, at.y + shelf, false, Image.FORMAT_RGBA8)
	for i in images.size():
		sheet.blit_rect(images[i], Rect2i(Vector2i.ZERO, images[i].get_size()), spots[i])
		frames[i].x = spots[i].x
		frames[i].y = spots[i].y
		var used := images[i].get_region(Rect2i(0, 0, int(frames[i].z), int(frames[i].w))).get_used_rect()
		if used.has_area():
			tops[i] = anchors[i].y - used.position.y
	size = sheet.get_size()
	texture = ImageTexture.create_from_image(sheet)


static func load_image(file: String) -> Image:
	var tex: Texture2D = load("res://assets/" + file)
	var img := tex.get_image()
	if img == null: # pilote d'affichage factice, en mode sans écran
		img = Image.create_empty(tex.get_width(), tex.get_height(), false, Image.FORMAT_RGBA8)
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


func _add(name: String, frame: Vector2, anchor: Vector2) -> void:
	index[name] = frames.size()
	frames.append(Vector4(0, 0, frame.x, frame.y))
	anchors.append(anchor)
	animations.append({})
	tops.append(anchor.y)


func icon_at(name: String, fallback := "") -> Vector2i:
	var names: Array = manifest.get("icons", {}).get("names", [])
	var at := maxi(names.find(name if names.has(name) else fallback), 0)
	return Vector2i(at % icon_columns, at / icon_columns)
