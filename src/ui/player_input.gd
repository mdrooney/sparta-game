## Traduit clavier, souris et manette en BattleInput. Retient les appuis jusqu'au pas suivant.
class_name PlayerInput
extends Node

signal device_changed

const STICK_DEAD := 0.2
const AIM_DEAD := 0.3
## Hauteur du torse du roi au-dessus de ses pieds, en pixels d'écran : on vise depuis là.
const CHEST := Vector2(0, -34)

## Touches physiques : la même position sur un clavier azerty ou qwerty.
const KEYS := {
	"up": [KEY_W, KEY_UP], "down": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
	"dash": [KEY_SPACE], "phalanx": [KEY_1, KEY_KP_1], "assault": [KEY_2, KEY_KP_2], "tortoise": [KEY_3, KEY_KP_3],
	"line": [KEY_E], "javelins": [KEY_R], "wall": [KEY_F], "warcry": [KEY_Q],
	"heavy": [KEY_SHIFT], "power1": [KEY_C], "power2": [KEY_V], "names": [KEY_F9],
	"pause": [KEY_ESCAPE], "debug": [KEY_F1], "fullscreen": [KEY_F11],
}
const MOUSE := {"attack": MOUSE_BUTTON_LEFT, "block": MOUSE_BUTTON_RIGHT, "power1": MOUSE_BUTTON_XBUTTON1, "power2": MOUSE_BUTTON_XBUTTON2}
const PAD := {
	"attack": [JOY_BUTTON_X], "block": [JOY_BUTTON_B], "dash": [JOY_BUTTON_A], "warcry": [JOY_BUTTON_Y],
	"phalanx": [JOY_BUTTON_DPAD_LEFT], "assault": [JOY_BUTTON_DPAD_UP], "tortoise": [JOY_BUTTON_DPAD_RIGHT],
	"line": [JOY_BUTTON_DPAD_DOWN], "javelins": [JOY_BUTTON_LEFT_SHOULDER], "wall": [JOY_BUTTON_RIGHT_SHOULDER],
	"power1": [JOY_BUTTON_LEFT_STICK], "power2": [JOY_BUTTON_RIGHT_STICK],
	"pause": [JOY_BUTTON_START],
	"ui_accept": [JOY_BUTTON_A], "ui_cancel": [JOY_BUTTON_B],
	"ui_left": [JOY_BUTTON_DPAD_LEFT], "ui_right": [JOY_BUTTON_DPAD_RIGHT], "ui_up": [JOY_BUTTON_DPAD_UP], "ui_down": [JOY_BUTTON_DPAD_DOWN],
}
const AXES := {
	"heavy": [[JOY_AXIS_TRIGGER_RIGHT, 1.0]], "block": [[JOY_AXIS_TRIGGER_LEFT, 1.0]],
	"move_l": [[JOY_AXIS_LEFT_X, -1.0]], "move_r": [[JOY_AXIS_LEFT_X, 1.0]], "move_u": [[JOY_AXIS_LEFT_Y, -1.0]], "move_d": [[JOY_AXIS_LEFT_Y, 1.0]],
	"aim_l": [[JOY_AXIS_RIGHT_X, -1.0]], "aim_r": [[JOY_AXIS_RIGHT_X, 1.0]], "aim_u": [[JOY_AXIS_RIGHT_Y, -1.0]], "aim_d": [[JOY_AXIS_RIGHT_Y, 1.0]],
	"ui_left": [[JOY_AXIS_LEFT_X, -1.0]], "ui_right": [[JOY_AXIS_LEFT_X, 1.0]], "ui_up": [[JOY_AXIS_LEFT_Y, -1.0]], "ui_down": [[JOY_AXIS_LEFT_Y, 1.0]],
}
## Actions retenues jusqu'au pas suivant.
const TAPS: Array[String] = ["dash", "phalanx", "assault", "tortoise", "line", "javelins", "wall", "warcry", "power1", "power2"]
const POSTURES: Array[String] = ["phalanx", "assault", "tortoise"]
const PAD_LABELS := {
	"move": "Stick gauche", "aim": "Stick droit", "attack": "X", "heavy": "RT", "power1": "L3", "power2": "R3", "block": "LT", "dash": "A", "phalanx": "←", "assault": "↑", "tortoise": "→",
	"line": "↓", "javelins": "LB", "wall": "RB", "warcry": "Y", "pause": "Start", "accept": "A", "cancel": "B",
}

var using_pad := false
## Dernière manette utilisée.
var pad_device := 0
var frame := BattleInput.new()
## Dernière position de la souris, dans le repère 1920 × 1080.
var cursor := Vector2(960, 540)
## Vrai si le point est sur un élément cliquable de l'interface de bataille : le clic n'y frappe pas.
var over_ui: Callable

var _attack_blocked := false
static var _key_names := {}


## La disposition du clavier a pu changer pendant l'absence du joueur.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_key_names.clear()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for action: String in KEYS:
		for k: Key in KEYS[action]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			_bind(action, e)
	for action: String in MOUSE:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE[action]
		_bind(action, e)
	for action: String in PAD:
		for b: JoyButton in PAD[action]:
			var e := InputEventJoypadButton.new()
			e.button_index = b
			_bind(action, e)
	for action: String in AXES:
		for a: Array in AXES[action]:
			var e := InputEventJoypadMotion.new()
			e.axis = a[0]
			e.axis_value = a[1]
			_bind(action, e)


func _bind(action: String, e: InputEvent) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.4)
	e.device = -1
	if not InputMap.action_has_event(action, e):
		InputMap.action_add_event(action, e)


func _input(event: InputEvent) -> void:
	var pad := using_pad
	if event is InputEventMouse:
		cursor = event.position
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		pad = true
		pad_device = event.device
	elif event is InputEventKey or event is InputEventMouseButton or (event is InputEventMouseMotion and event.relative.length() > 2.0):
		pad = false
	if pad != using_pad:
		using_pad = pad
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if pad else Input.MOUSE_MODE_VISIBLE
		device_changed.emit()
	if event is InputEventMouseButton and event.is_action_pressed("attack"):
		_attack_blocked = over_ui.is_valid() and over_ui.call(cursor)
	for id in TAPS:
		if event.is_action_pressed(id):
			press(id)


## Un ordre ou une action, au clavier, à la manette ou au clic sur la barre d'ordres.
func press(id: String) -> void:
	match id:
		"dash":
			frame.dash = true
		"line":
			frame.line_here = true
		"javelins":
			frame.javelins = true
		"wall":
			frame.wall = true
		"warcry":
			frame.warcry = true
		"power1":
			frame.power1 = true
		"power2":
			frame.power2 = true
		_:
			if POSTURES.has(id):
				frame.posture = id


static func stick(name_: String, dead := STICK_DEAD) -> Vector2:
	return Input.get_vector(name_ + "_l", name_ + "_r", name_ + "_u", name_ + "_d", dead)


## Entrée d'un pas de bataille. to_ground convertit une direction d'écran en direction au sol.
func sample(sim: BattleSim, world: WorldView) -> BattleInput:
	var dir := Vector2(Input.get_axis("left", "right"), Input.get_axis("up", "down")).limit_length(1.0)
	var left := stick("move")
	if left != Vector2.ZERO:
		dir = left
	frame.move = dir
	frame.attack = Input.is_action_pressed("attack") and not (_attack_blocked and not using_pad)
	frame.block = Input.is_action_pressed("block")
	frame.heavy = Input.is_action_pressed("heavy")
	var at := Vector2(sim.x[sim.king], sim.y[sim.king])
	if using_pad:
		var right := stick("aim", AIM_DEAD)
		if right != Vector2.ZERO:
			frame.aim = right
		else:
			# Sans stick droit : l'ennemi le plus proche, sinon la direction de marche.
			var e := sim.nearest(at.x, at.y, 8.0, true) if sim.foes > 0 else -1
			if e >= 0:
				frame.aim = Vector2(sim.x[e], sim.y[e]) - at
			elif dir != Vector2.ZERO:
				frame.aim = dir
	else:
		var from := world.world_to_screen(at) + CHEST
		if cursor.distance_to(from) > 4.0:
			frame.aim = world.screen_to_world(cursor) - world.screen_to_world(from)
	return frame


## Au camp : le roi marche avec ZQSD ou le stick droit ; les flèches et le stick gauche servent aux menus.
func camp_move() -> Vector2:
	var keys := Vector2(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).limit_length(1.0)
	return keys if keys != Vector2.ZERO else stick("aim", AIM_DEAD)


func reset() -> void:
	frame.clear_edges()
	frame.move = Vector2.ZERO
	frame.attack = false
	frame.block = false
	frame.heavy = false


## Vibration courte, à la manette seulement.
func rumble(weak: float, strong: float, seconds: float) -> void:
	if using_pad:
		Input.start_joy_vibration(pad_device, weak, strong, seconds)


## Nom de la touche tel qu'imprimé sur le clavier du joueur (ZQSD ou WASD).
## Gardé en mémoire : l'interface le demande à chaque image, et le système est lent à répondre.
static func key_name(physical: Key) -> String:
	if not _key_names.has(physical):
		var k := physical
		if DisplayServer.get_name() != "headless":
			k = DisplayServer.keyboard_get_label_from_physical(physical)
		_key_names[physical] = OS.get_keycode_string(k if k != KEY_NONE else physical)
	return _key_names[physical]


func label(action: String) -> String:
	if using_pad:
		return PAD_LABELS.get(action, "")
	match action:
		"move":
			return key_name(KEY_W) + key_name(KEY_A) + key_name(KEY_S) + key_name(KEY_D)
		"aim":
			return "Souris"
		"attack":
			return "Clic gauche"
		"block":
			return "Clic droit"
		"heavy":
			return "Maj"
		"dash":
			return "Espace"
		"pause", "cancel":
			return "Échap"
		"accept":
			return "Entrée"
		"phalanx":
			return "1"
		"assault":
			return "2"
		"tortoise":
			return "3"
	return key_name(KEYS[action][0])
