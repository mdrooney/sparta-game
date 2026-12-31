## Icônes de l'interface, d'après la section « icons » du manifest. Ne renvoie jamais null.
class_name Icons

static var _cache := {}
static var _manifest := {}


static func get_icon(name: String) -> Texture2D:
	if not _cache.has(name):
		_cache[name] = _find(name)
	return _cache[name]


static func _find(name: String) -> Texture2D:
	if _manifest.is_empty() and FileAccess.file_exists(SpriteAtlas.MANIFEST):
		_manifest = JSON.parse_string(FileAccess.get_file_as_string(SpriteAtlas.MANIFEST))
	var icons: Dictionary = _manifest.get("icons", {})
	var at: int = icons.get("names", []).find(name)
	if at >= 0 and ResourceLoader.exists("res://assets/" + icons.file):
		var size := int(icons.size)
		return _region(icons.file, Rect2((at % int(icons.columns)) * size, (at / int(icons.columns)) * size, size, size))
	# Un personnage : son image de repos, rognée.
	var c: Dictionary = _manifest.get("characters", {}).get(name, {})
	if not c.is_empty() and ResourceLoader.exists("res://assets/" + c.file):
		var frame := Rect2i(0, int(c.animations.idle.row) * int(c.frame_height), int(c.frame_width), int(c.frame_height))
		var img: Image = (load("res://assets/" + c.file) as Texture2D).get_image()
		if img != null:
			if img.is_compressed():
				img.decompress()
			var used := img.get_region(frame).get_used_rect()
			if used.has_area():
				frame = Rect2i(frame.position + used.position, used.size)
		return _region(c.file, frame)
	return _drawn(name)


static func _region(file: String, r: Rect2) -> AtlasTexture:
	var t := AtlasTexture.new()
	t.atlas = load("res://assets/" + file)
	t.region = r
	t.filter_clip = true
	return t


## Repli : losange de bronze, de teinte propre à chaque nom.
static func _drawn(name: String) -> ImageTexture:
	var img := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	var fill := Color.from_hsv(fposmod(hash(name) * 0.001, 1.0), 0.35, 0.62)
	for y in 32:
		for x in 32:
			var d := absf(x - 15.5) + absf(y - 15.5)
			if d < 15.0:
				img.set_pixel(x, y, Color("#2a1d16") if d > 13.5 else (Color("#b98a3e") if d > 10.0 else fill))
	return ImageTexture.create_from_image(img)
