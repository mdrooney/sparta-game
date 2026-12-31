## Progression entre les parties : exploits, totaux, records, réglages. path = "" : rien n'est écrit (tests, bot).
class_name Profile
extends RefCounted

var path := ""
var data: GameData
var totals := {}
var done := {}                    ## identifiant d'exploit → true
var best_score := 0
var best_wave := 0
var runs := 0
var settings := {"music": 0.6, "sfx": 0.8, "reduced_flash": false, "shake": true, "weapon": "spear", "tutorial_seen": false}
## Résultat du dernier enregistrement.
var last_was_record := false


static func load_from(data_: GameData, path_: String) -> Profile:
	var p := Profile.new()
	p.data = data_
	p.path = path_
	if path_ == "" or not FileAccess.file_exists(path_):
		return p
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path_))
	if not raw is Dictionary:
		# Illisible : on repart de zéro, mais l'ancien fichier reste récupérable.
		DirAccess.copy_absolute(ProjectSettings.globalize_path(path_), ProjectSettings.globalize_path(path_ + ".bak"))
		return p
	# Chaque champ est validé : un fichier abîmé ne casse pas le jeu.
	if raw.get("totals") is Dictionary:
		for k: String in raw.totals:
			if raw.totals[k] is float or raw.totals[k] is int:
				p.totals[k] = float(raw.totals[k])
	if raw.get("done") is Dictionary:
		for q: Dictionary in data_.content.quests:
			if raw.done.has(q.id):
				p.done[q.id] = true
	p.best_score = _int(raw.get("best_score"))
	p.best_wave = _int(raw.get("best_wave"))
	p.runs = _int(raw.get("runs"))
	if raw.get("settings") is Dictionary:
		for k: String in p.settings:
			var v: Variant = raw.settings.get(k)
			if typeof(v) == typeof(p.settings[k]):
				p.settings[k] = v
	if not p.is_unlocked("weapon", p.settings.weapon):
		p.settings.weapon = "spear"
	return p


static func _int(v: Variant) -> int:
	return maxi(int(v), 0) if (v is float or v is int) else 0


func save() -> void:
	if path == "":
		return
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Progression non enregistrée : " + tmp)
		return
	f.store_string(JSON.stringify({"version": 1, "totals": totals, "done": done, "best_score": best_score, "best_wave": best_wave,
			"runs": runs, "settings": settings}, "\t"))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))


## kind : "weapon", "boon", "build".
func is_unlocked(kind: String, id: String) -> bool:
	var table: Dictionary = data.bal.builds if kind == "build" else data.content[kind + "s"]
	if not table.has(id):
		return false
	var q := quest_for(kind, id)
	return q.is_empty() or done.has(q.id)


## Exploit qui débloque un élément ; vide s'il est disponible dès le départ.
func quest_for(kind: String, id: String) -> Dictionary:
	for q: Dictionary in data.content.quests:
		if q.unlock[0] == kind and q.unlock[1] == id:
			return q
	return {}


func record(run: Campaign) -> void:
	runs += 1
	var s := run.score()
	last_was_record = s > best_score
	best_score = maxi(best_score, s)
	best_wave = maxi(best_wave, int(run.sim.stats.get("waves", 0.0)))
	save()
