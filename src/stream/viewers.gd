## Spectateurs incarnés : un nom, un homme. En mémoire seulement : aucun nom n'est enregistré ni journalisé.
## Lit la simulation sans la modifier et tire au sort avec son propre générateur : la partie se déroule à l'identique.
class_name Viewers
extends RefCounted

## Hommes attribués en pleine partie (pas au début) : noms affichables.
signal enlisted(names: PackedStringArray)

enum Result { ENLISTED, WAITING, ALREADY, FULL, BANNED, INVALID }

const MAX_WAITING := 500
const MAX_NAME := 25
const MAX_LIST := 40000           ## caractères lus dans une liste collée
const MAX_MARKS := 2              ## accents superposés sur une même lettre

## Masque tous les noms : `name_of` ne renvoie plus rien.
var hidden := false

var _sim: BattleSim
var _rng := RandomNumberGenerator.new()
## login -> {name, man, auto}, par ordre d'inscription. `man` : son homme vivant, sinon -1.
## `auto` : nom entré par le joueur ; il ne peut pas réécrire « !300 », il est donc réengagé après chaque mort.
var _people := {}
var _queue: Array[String] = []
## Par homme. Un mort garde son nom (annonces, podium, stèle) : il ne sera jamais réattribué.
var _logins := PackedStringArray()
var _names := PackedStringArray()
var _fallen := {}                 ## tombés pendant cette vague : pas de nouvel homme avant la suivante
var _banned := {}
var _lot := PackedInt32Array()    ## hommes libres tirés au sort, le prochain à la fin ; vide : plus de place


func _init(seed_ := -1) -> void:
	_logins.resize(BattleSim.FOE)
	_names.resize(BattleSim.FOE)
	if seed_ >= 0:
		_rng.seed = seed_
	else:
		_rng.randomize()


## Nouvelle partie : tous les inscrits, morts compris, sont réaffectés dans l'ordre d'inscription.
func bind(sim: BattleSim) -> void:
	_sim = sim
	_logins.fill("")
	_names.fill("")
	_fallen.clear()
	_queue.clear()
	for login: String in _people:
		_people[login].man = -1
		_queue.append(login)
	_draw_lots()
	assign_waiting(true)
	while _queue.size() > MAX_WAITING:
		_people.erase(_queue.pop_back())


## Plus de partie en cours : chacun attend la suivante.
func release() -> void:
	_sim = null
	_lot.clear()
	_logins.fill("")
	_names.fill("")
	_fallen.clear()
	_queue.clear()
	for login: String in _people:
		_people[login].man = -1
		_queue.append(login)


## Message du chat : `!300` inscrit, `!quit` retire. Le reste est ignoré.
func on_message(login: String, display: String, text: String) -> void:
	if not text.left(8).contains("!"): # presque tout le chat
		return
	var t := _clean(text.left(64), 64).to_lower()
	if not t.begins_with("!"):
		return
	match t.substr(1).strip_edges().get_slice(" ", 0):
		"300":
			request(login, display)
		"quit":
			leave(login)


func request(login: String, display: String, auto := false) -> Result:
	login = _key(login)
	var shown := clean_name(display)
	if shown == "":
		shown = login
	if login == "":
		return Result.INVALID
	if _banned.has(login):
		return Result.BANNED
	if _people.has(login) and (_people[login].man >= 0 or login in _queue):
		return Result.ALREADY
	if _queue.size() >= MAX_WAITING:
		return Result.FULL
	_people[login] = {"name": shown, "man": -1, "auto": auto or _people.get(login, {}).get("auto", false)}
	_queue.append(login)
	assign_waiting()
	return Result.ENLISTED if _people[login].man >= 0 else Result.WAITING


## Le spectateur s'en va : son nom disparaît partout et son homme redevient libre.
func leave(login: String) -> void:
	login = _key(login)
	if not _people.erase(login):
		return
	_queue.erase(login)
	for i in BattleSim.FOE:
		if _logins[i] == login:
			_logins[i] = ""
			_names[i] = ""
	_draw_lots()
	assign_waiting()


## Le joueur retire un nom : refusé jusqu'à la fermeture du jeu.
func remove(login: String) -> void:
	login = _key(login)
	if login != "":
		_banned[login] = true
		leave(login)


## Liste collée (virgule, point-virgule ou retour à la ligne). Renvoie le nombre de noms acceptés.
func add_list(text: String) -> int:
	var added := 0
	for part in text.left(MAX_LIST).replace(";", "\n").replace(",", "\n").replace("\r", "\n").split("\n", false):
		var shown := clean_name(part.strip_edges().trim_prefix("@"))
		var got := request(shown, shown, true)
		if got == Result.FULL:
			break
		if got == Result.ENLISTED or got == Result.WAITING:
			added += 1
	return added


## Donne un homme libre à chaque nom en attente, tant qu'il en reste.
func assign_waiting(quiet := false) -> void:
	if _lot.is_empty():
		return
	var fresh := PackedStringArray()
	var still: Array[String] = []
	for login in _queue:
		var i := -1 if _fallen.has(login) else _pick()
		if i < 0:
			still.append(login)
			continue
		_people[login].man = i
		_logins[i] = login
		_names[i] = _people[login].name
		fresh.append(_names[i])
	_queue = still
	if not quiet and not fresh.is_empty():
		enlisted.emit(fresh)


## Tire l'ordre de sortie des hommes libres : poids 1 / (rang + 1)², les premiers rangs sortent plus souvent.
func _draw_lots() -> void:
	_lot.clear()
	if _sim == null:
		return
	var keys: Array[Vector2] = []
	for i in BattleSim.FOE:
		if _is_free(i):
			keys.append(Vector2(-log(1.0 - _rng.randf() * 0.999999) * pow(_sim.rank[i] + 1.0, 2.0), i))
	keys.sort()
	for k in range(keys.size() - 1, -1, -1):
		_lot.append(int(keys[k].y))


func _is_free(i: int) -> bool:
	return _sim.alive[i] and i != _sim.king and _logins[i] == ""


## Prochain homme du tirage encore libre, sinon -1.
func _pick() -> int:
	while not _lot.is_empty():
		var i := _lot[-1]
		_lot.resize(_lot.size() - 1)
		if _is_free(i):
			return i
	return -1


## À appeler pour chaque Ev.DEATH ; les indices ennemis sont ignorés.
func on_death(i: int) -> void:
	if i < 0 or i >= BattleSim.FOE or _logins[i] == "":
		return
	var login := _logins[i]
	if _people[login].man == i:
		_people[login].man = -1
		_fallen[login] = true


## Fin de vague : ceux qui se sont réengagés reçoivent un nouvel homme. Les noms de la liste se réengagent seuls.
func on_wave_end() -> void:
	for login: String in _fallen:
		if _people.has(login) and _people[login].auto and not login in _queue and _queue.size() < MAX_WAITING:
			_queue.append(login)
	_fallen.clear()
	_draw_lots()
	assign_waiting()


## Nom porté par l'homme i, même mort ; "" si aucun ou si les noms sont masqués. Texte brut : pas de BBCode.
func name_of(i: int) -> String:
	return "" if hidden or i < 0 or i >= BattleSim.FOE else _names[i]


## Homme vivant de ce spectateur, sinon -1.
func index_of(login: String) -> int:
	var p: Dictionary = _people.get(_key(login), {})
	return p.get("man", -1)


## Spectateurs qui ont un homme vivant.
func count() -> int:
	var n := 0
	for login: String in _people:
		if _people[login].man >= 0:
			n += 1
	return n


## Spectateurs dans la file d'attente.
func waiting() -> int:
	return _queue.size()


## Pour l'écran de gestion : {login, name, man, waiting}, par ordre d'inscription.
func roster() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for login: String in _people:
		out.append({"login": login, "name": _people[login].name, "man": _people[login].man, "waiting": login in _queue})
	return out


## Oublie tous les noms. Les noms retirés par le joueur restent refusés.
func clear() -> void:
	_people.clear()
	_queue.clear()
	_fallen.clear()
	_logins.fill("")
	_names.fill("")
	_draw_lots()


# ------------------------------------------------------------------ Noms

static func _key(login: String) -> String:
	return clean_name(login).to_lower()


## Nom affichable : sans caractère invisible ou de contrôle, crochets neutralisés, 25 caractères au plus.
static func clean_name(raw: String) -> String:
	return _clean(raw, MAX_NAME)


static func _clean(raw: String, most: int) -> String:
	var out := ""
	var marks := 0
	for k in mini(raw.length(), 256):
		var c := raw.unicode_at(k)
		if c > 0x20 and c < 0x7F: # ASCII visible : le cas courant, sans passer les tables en revue
			marks = 0
			out += "(" if c == 0x5B else ")" if c == 0x5D else raw[k]
		elif _is_space(c):
			if out != "" and not out.ends_with(" "):
				out += " "
			marks = MAX_MARKS # pas d'accent sur une espace
		elif _is_mark(c):
			if out != "" and marks < MAX_MARKS:
				marks += 1
				out += String.chr(c)
		elif not _is_hidden(c):
			marks = 0
			out += String.chr(c)
		if out.length() >= most:
			break
	return out.strip_edges()


static func _is_space(c: int) -> bool:
	return c == 0x20 or c >= 0x09 and c <= 0x0D or c == 0xA0 or c == 0x1680 or c >= 0x2000 and c <= 0x200A \
			or c == 0x2028 or c == 0x2029 or c == 0x202F or c == 0x205F or c == 0x3000


## Signes qui s'empilent sur la lettre précédente (latin, cyrillique, hébreu, arabe, indien, thaï, lao…).
static func _is_mark(c: int) -> bool:
	if c < 0x0300:
		return false
	return c <= 0x036F and c != 0x034F or c >= 0x0483 and c <= 0x0489 or c >= 0x0591 and c <= 0x05C7 \
			or c >= 0x0610 and c <= 0x061A or c >= 0x064B and c <= 0x065F or c == 0x0670 or c >= 0x06D6 and c <= 0x06ED \
			or c >= 0x0900 and c <= 0x0DFF and (c & 0x7F in [0x00, 0x01, 0x02, 0x3C] or c & 0x7F >= 0x3E and c & 0x7F <= 0x4D) \
			or c == 0x0E31 or c >= 0x0E34 and c <= 0x0E3A or c >= 0x0E47 and c <= 0x0E4E \
			or c == 0x0EB1 or c >= 0x0EB4 and c <= 0x0EBC or c >= 0x0EC8 and c <= 0x0ECE or c >= 0x0F71 and c <= 0x0F84 \
			or c >= 0x1AB0 and c <= 0x1AFF or c >= 0x1DC0 and c <= 0x1DFF or c >= 0x20D0 and c <= 0x20FF \
			or c >= 0x302A and c <= 0x302F or c >= 0x3099 and c <= 0x309A or c >= 0xFE20 and c <= 0xFE2F


## Contrôle, invisibles, sens d'écriture forcé, sélecteurs, usage privé, étiquettes et demi-codets.
static func _is_hidden(c: int) -> bool:
	return c < 0x20 or c >= 0x7F and c <= 0x9F or c == 0xAD or c == 0x034F or c == 0x061C or c == 0x115F or c == 0x1160 \
			or c >= 0x17B4 and c <= 0x17B5 or c >= 0x180B and c <= 0x180F or c >= 0x200B and c <= 0x200F \
			or c >= 0x202A and c <= 0x202E or c >= 0x2060 and c <= 0x206F or c == 0x2800 or c == 0x3164 \
			or c >= 0xD800 and c <= 0xF8FF or c >= 0xFE00 and c <= 0xFE0F or c == 0xFEFF or c == 0xFFA0 \
			or c >= 0xFFF0 and c <= 0xFFFB or c & 0xFFFE == 0xFFFE or c >= 0xE0000
