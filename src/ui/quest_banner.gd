## Bandeau « Exploit réussi » : au-dessus de tous les écrans de la partie, un exploit à la fois.
class_name QuestBanner
extends Control

const SHOWN := 4.5

var data: GameData
## Hauteur du bandeau : plus bas au camp, où le haut de l'écran est occupé.
var top := 100.0

var _queue: Array[Dictionary] = []
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func push(q: Dictionary) -> void:
	_queue.append(q)


func clear() -> void:
	_queue.clear()
	_t = 0.0
	queue_redraw()


func advance(dt: float) -> void:
	if _queue.is_empty():
		return
	_t += dt
	if _t > SHOWN:
		_t = 0.0
		_queue.remove_at(0)
	queue_redraw()


func _draw() -> void:
	if _queue.is_empty():
		return
	var q := _queue[0]
	var slide := 1.0 - clampf(_t / 0.25, 0.0, 1.0) + clampf((_t - SHOWN + 0.3) / 0.3, 0.0, 1.0)
	var r := Rect2(1416 + slide * slide * 520.0, top, 480, 96)
	var reward := UiKit.reward(data, q)
	UiKit.plaque(self, r, UiKit.GOLD, Color(UiKit.STONE_UP, 0.97))
	UiKit.image(self, UiKit.icon(reward[2]), Rect2(r.position + Vector2(16, 16), Vector2(64, 64)))
	UiKit.text(self, UiKit.bold, "Exploit réussi", r.position + Vector2(96, 28), 18, UiKit.GOLD, HORIZONTAL_ALIGNMENT_LEFT, 0)
	UiKit.text(self, UiKit.black, q.name, r.position + Vector2(96, 56), 24, UiKit.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 0)
	UiKit.text(self, UiKit.bold, "Débloqué : %s" % reward[1], r.position + Vector2(96, 82), 19, UiKit.DIM, HORIZONTAL_ALIGNMENT_LEFT, 0)
