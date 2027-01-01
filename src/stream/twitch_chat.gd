## Lecture anonyme du chat d'une chaîne Twitch (IRC sur WebSocket) : ni compte, ni jeton, aucun message envoyé au chat.
## Appeler `poll(dt)` à chaque image, même en pause. Rien n'est journalisé ni enregistré.
class_name TwitchChat
extends RefCounted

signal message(login: String, display_name: String, text: String)
signal state_changed

enum State { OFF, CONNECTING, ON, RETRY }

const PER_POLL := 50              ## messages traités au plus par image
const TIMEOUT := 12.0             ## du début de la connexion à l'entrée dans la chaîne
const RETRY_MIN := 1.0
const RETRY_MAX := 60.0
const HEARTBEAT := 30.0           ## détecte une liaison morte sans attendre le PING de Twitch (5 min)
const BUFFER := 1 << 21           ## une rafale de 2 000 messages avec leurs étiquettes tient dedans
const MAX_PACKET := 1 << 16
const MAX_LINE := 1 << 14         ## étiquettes IRCv3 (8 Ko) et message, avec de la marge

## Remplaçables par les tests.
var url := "wss://irc-ws.chat.twitch.tv:443"
var timeout := TIMEOUT
var retry_min := RETRY_MIN
var heartbeat := HEARTBEAT

var state := State.OFF
var channel := ""

var _ws: WebSocketPeer
var _rng := RandomNumberGenerator.new()
var _greeted := false             ## identification envoyée
var _welcomed := false            ## identification acceptée
var _clock := 0.0                 ## CONNECTING : temps écoulé ; RETRY : temps restant
var _tries := 0
var _why := ""
var _lines: Array[PackedByteArray] = []
var _next := 0
var _tail := PackedByteArray()


func _init() -> void:
	_rng.randomize()


## Nom de chaîne tiré de la saisie (« Nom », « @nom », « https://twitch.tv/nom?x »), ou "" s'il est invalide.
static func channel_name(raw: String) -> String:
	var s := raw.strip_edges().to_lower()
	var site := RegEx.create_from_string("^(https?://)?([a-z]+\\.)?twitch\\.tv/(popout/)?")
	s = site.sub(s, "")
	s = s.get_slice("?", 0).get_slice("#", 0) if not s.begins_with("#") else s.substr(1)
	s = s.trim_prefix("@")
	if s != raw.strip_edges().to_lower(): # une adresse peut continuer après le nom
		s = s.get_slice("/", 0)
	return s if RegEx.create_from_string("^[a-z0-9][a-z0-9_]{1,24}$").search(s) else ""


## Renvoie false si le nom est invalide (voir `text()`).
func connect_to(channel_: String) -> bool:
	_drop()
	_tries = 0
	_why = ""
	channel = channel_name(channel_)
	if channel == "":
		_why = "Nom de chaîne invalide : lettres, chiffres et « _ » seulement."
		_set_state(State.OFF)
		return false
	_open()
	return true


func close() -> void:
	_drop()
	_why = ""
	_set_state(State.OFF)


## État en clair, pour l'interface.
func text() -> String:
	match state:
		State.CONNECTING:
			return "Connexion au chat de %s…" % channel
		State.ON:
			return "Chat de %s connecté." % channel
		State.RETRY:
			return "%s Nouvel essai dans %d s." % [_why, maxi(ceili(_clock), 1)]
	return _why if _why != "" else "Chat déconnecté."


func poll(dt: float) -> void:
	if state == State.OFF:
		return
	if state == State.RETRY:
		_clock -= dt
		if _clock <= 0.0:
			_open()
		return
	_ws.poll()
	if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN and not _greeted:
		_greeted = true
		# « commands » est nécessaire pour recevoir NOTICE et RECONNECT.
		_send("CAP REQ :twitch.tv/tags twitch.tv/commands")
		_send("NICK justinfan%d" % _rng.randi_range(10000, 999999))
		_send("JOIN #" + channel)
	var ws := _ws
	for _i in PER_POLL:
		if not _fill():
			break
		var line := _lines[_next]
		_next += 1
		_handle(line.get_string_from_utf8())
		if _ws != ws: # un message reçu, ou celui qui l'écoute, a fermé ou relancé la connexion
			return
	if _ws.get_ready_state() == WebSocketPeer.STATE_CLOSED and not _fill():
		_retry("Connexion au chat perdue." if state == State.ON else "Twitch est injoignable.")
	elif state == State.CONNECTING:
		_clock += dt
		if _clock > timeout:
			_retry("Chaîne « %s » introuvable." % channel if _welcomed else "Twitch ne répond pas.")


# ------------------------------------------------------------------ Connexion

func _open() -> void:
	_drop()
	_clock = 0.0
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = BUFFER
	_ws.heartbeat_interval = heartbeat
	_set_state(State.CONNECTING)
	if _ws and _ws.connect_to_url(url) != OK:
		_retry("Twitch est injoignable.")


func _drop() -> void:
	if _ws:
		_ws.close()
		_ws = null
	_greeted = false
	_welcomed = false
	_lines.clear()
	_next = 0
	_tail.clear()


func _retry(why: String) -> void:
	_drop()
	_why = why
	_clock = minf(retry_min * pow(2.0, mini(_tries, 10)), RETRY_MAX) * _rng.randf_range(0.8, 1.0)
	_tries += 1
	_set_state(State.RETRY)


func _set_state(s: State) -> void:
	state = s
	state_changed.emit()


func _send(line: String) -> void:
	_ws.send_text(line + "\r\n")


# ------------------------------------------------------------------ Lecture

## Vrai s'il reste une ligne à lire. Une trame peut porter plusieurs lignes, une ligne s'étaler sur plusieurs trames.
func _fill() -> bool:
	while _next >= _lines.size():
		_lines.clear()
		_next = 0
		if _ws.get_available_packet_count() == 0:
			return false
		var packet := _ws.get_packet()
		if packet.size() > MAX_PACKET:
			_tail.clear()
			continue
		_tail.append_array(packet)
		var from := 0
		var to := _tail.find(10)
		while to >= 0:
			if to > from and to - from <= MAX_LINE:
				_lines.append(_tail.slice(from, to))
			from = to + 1
			to = _tail.find(10, from)
		_tail = _tail.slice(from)
		if _tail.size() > MAX_LINE:
			_tail.clear()
	return true


## Ligne IRC : [@étiquettes] [:auteur] COMMANDE paramètres [:texte]
func _handle(line: String) -> void:
	line = line.trim_suffix("\r")
	var tags := ""
	var from := ""
	if line.begins_with("@"):
		tags = line.get_slice(" ", 0).substr(1)
		line = line.substr(tags.length() + 1).strip_edges(true, false)
	if line.begins_with(":"):
		from = line.get_slice(" ", 0).substr(1)
		line = line.substr(from.length() + 1).strip_edges(true, false)
	var cut := line.find(" :")
	var head := line if cut < 0 else line.left(cut)
	var body := "" if cut < 0 else line.substr(cut + 2)
	match head.get_slice(" ", 0):
		"PRIVMSG":
			var login := from.get_slice("!", 0).to_lower()
			if login != "" and from.contains("!"):
				var shown := tag(tags, "display-name").strip_edges()
				message.emit(login, shown if shown != "" else login, body)
		"PING":
			_send("PONG :" + (body if cut >= 0 else head.get_slice(" ", 1)))
		"001":
			_welcomed = true
		"366": # fin de la liste des présents : on est dans la chaîne
			if state == State.CONNECTING:
				_tries = 0
				_set_state(State.ON)
		"RECONNECT":
			_retry("Twitch redémarre son serveur.")
		"NOTICE":
			_notice(tag(tags, "msg-id"))


func _notice(id: String) -> void:
	if id in ["msg_channel_suspended", "msg_banned", "tos_ban"]:
		_drop()
		_why = "La chaîne « %s » n'est pas accessible." % channel
		_set_state(State.OFF)
	elif not _welcomed: # identification refusée
		_retry("Twitch a refusé la connexion.")


## Valeur d'une étiquette IRCv3, déséchappée ; "" si elle manque.
static func tag(tags: String, key: String) -> String:
	for pair in tags.split(";"):
		if not pair.begins_with(key + "="):
			continue
		var raw := pair.substr(key.length() + 1)
		if not raw.contains("\\"):
			return raw
		var out := ""
		var i := 0
		while i < raw.length():
			var c := raw[i]
			if c == "\\":
				i += 1
				if i >= raw.length():
					break
				c = {":": ";", "s": " ", "r": "\r", "n": "\n"}.get(raw[i], raw[i])
			out += c
			i += 1
		return out
	return ""
