## Aide au premier lancement : sept bulles, une à la fois, au moment où l'action sert.
class_name Hints
extends RefCounted

const LAST_WAVE := 3
const ORDER: Array[String] = ["move", "parry", "tortoise", "heavy", "power", "wall", "warcry"]

var input: PlayerInput
var sim: BattleSim
var active := false
var current := ""
var shown := {}

var _age := 0.0
var _gap := 0.0
var _done := false
var _king_hit := false
var _walked := 0.0
var _struck := false


func start(s: BattleSim, on: bool) -> void:
	sim = s
	active = on
	current = ""
	shown.clear()
	_gap = 0.8
	_king_hit = false
	_walked = 0.0
	_struck = false


## Vrai quand l'aide est terminée : à enregistrer.
func finished() -> bool:
	return active and (shown.size() == ORDER.size() and current == "" or sim.wave > LAST_WAVE)


func on_events(events: Array) -> void:
	if not active:
		return
	for e: Array in events:
		match int(e[0]):
			BattleSim.Ev.HIT:
				_king_hit = _king_hit or (e[1] == sim.king and sim.king_down <= 0.0)
			BattleSim.Ev.SWING:
				_struck = true
				_done = _done or current == "heavy" and e[4] == "heavy"
			BattleSim.Ev.POWER:
				_done = _done or current == "power"
			BattleSim.Ev.PARRY, BattleSim.Ev.BLOCK:
				if current == "parry" and e[1] == sim.king:
					_done = true
			BattleSim.Ev.WALL_START:
				_done = _done or current == "wall"
			BattleSim.Ev.WARCRY:
				_done = _done or current == "warcry"


func advance(dt: float) -> void:
	if not active or not sim.active:
		return
	if current == "":
		_gap -= dt
		if _gap <= 0.0:
			for id in ORDER:
				if not shown.has(id) and _wanted(id):
					current = id
					shown[id] = true
					_age = 0.0
					_done = false
					break
		return
	_age += dt
	_walked += input.frame.move.length() * dt
	if current == "move":
		_done = _walked > 0.6 and _struck
	elif current == "tortoise":
		_done = sim.posture == "tortoise"
	if (_done and _age > 1.5) or _age > 14.0:
		current = ""
		_gap = 1.2


func _wanted(id: String) -> bool:
	match id:
		"move":
			return true
		"parry":
			return _king_hit
		"tortoise":
			var a := sim.enemy_ids.find("archer")
			for i in range(BattleSim.FOE, sim.foes_hi):
				if sim.alive[i] and sim.type[i] == a and sim.x[i] < 58.0:
					return true
			return false
		"heavy":
			return sim.wave_time > 12.0 and sim.foes > 12
		"power":
			return not sim.powers.is_empty() and sim.powers[0].cool <= 0.0 and sim.foes > 10
		"wall":
			return sim.corpses >= float(sim.bal.builds.wall.corpses) and sim.foes > 10
		"warcry":
			return sim.fury >= float(sim.bal.warcry.fury_max)
	return false


## [touches, texte]
func content() -> Array:
	match current:
		"move":
			return [[input.label("move"), input.label("attack")], "Marcher, et maintenir pour frapper. Près du roi, on frappe plus fort."]
		"parry":
			return [[input.label("block")], "Lever le bouclier juste avant le coup : parade, aucun dégât."]
		"tortoise":
			return [[input.label("tortoise"), input.label("phalanx")], "Des archers ! En tortue sous les flèches, puis retour en phalange."]
		"heavy":
			return [[input.label("heavy")], "Maintenir, puis relâcher quand le cercle est plein : frappe chargée."]
		"power":
			return [[input.label("power1")], "%s : votre pouvoir est prêt." % sim.data.content.powers[sim.powers[0].id].name]
		"wall":
			return [[input.label("wall")], "%d corps : assez pour dresser un mur devant le roi." % int(sim.bal.builds.wall.corpses)]
		"warcry":
			return [[input.label("warcry")], "Fureur pleine : un cri étourdit tout ce qui est proche."]
	return []


func draw(ci: CanvasItem) -> void:
	if not active or current == "":
		return
	var c := content()
	var a := minf(1.0, _age / 0.2)
	var w := UiKit.bold.get_string_size(c[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 40.0
	for k: String in c[0]:
		w += maxf(UiKit.black.get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 14, 32) + 10
	var r := Rect2(960 - w * 0.5, 102 + (1.0 - a) * -10.0, w, 52)
	UiKit.plaque(ci, r, UiKit.GOLD if not _done else UiKit.GOOD, Color(UiKit.STONE_UP, 0.97))
	var x := r.position.x + 18.0
	for k: String in c[0]:
		x += UiKit.keycap(ci, Vector2(x, r.position.y + 11), k, 22) + 10.0
	UiKit.text(ci, UiKit.bold, c[1], Vector2(x + 4, r.position.y + 35), 24, UiKit.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 0)
	if _done:
		# Trait barré : fait, lisible sans la couleur.
		ci.draw_rect(Rect2(x + 4, r.position.y + 26, r.end.x - x - 24, 3), UiKit.GOOD)
