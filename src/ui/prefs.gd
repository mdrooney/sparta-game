## Préférences de la machine : fenêtre, affichage des noms et des chiffres, chaîne Twitch. path = "" : rien n'est écrit.
## Aucun nom de spectateur n'y entre jamais.
class_name Prefs
extends RefCounted

const SECTION := {"fullscreen": "window", "numbers": "display", "names": "stream", "channel": "stream"}
const NAMES: Array[String] = ["near", "all", "none"]

var path := ""
var fullscreen := true
var numbers := true             ## dégâts des gros coups du roi
var names := "near"             ## noms au-dessus des hommes : "near", "all" ou "none"
var channel := ""


static func load_from(path_: String) -> Prefs:
	var p := Prefs.new()
	p.path = path_
	var f := ConfigFile.new()
	if path_ != "" and f.load(path_) == OK:
		for key: String in SECTION:
			var v: Variant = f.get_value(SECTION[key], key, p.get(key))
			if typeof(v) == typeof(p.get(key)):
				p.set(key, v)
	if not NAMES.has(p.names):
		p.names = "near"
	p.channel = TwitchChat.channel_name(p.channel)
	return p


func store(key: String, value: Variant) -> void:
	set(key, value)
	if path == "":
		return
	var f := ConfigFile.new()
	for k: String in SECTION:
		f.set_value(SECTION[k], k, get(k))
	f.save(path)
