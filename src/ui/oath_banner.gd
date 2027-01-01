## Serment atteint : une grande annonce qui ne bloque rien, une à la fois, au-dessus des écrans de la partie.
class_name OathBanner
extends Control

const SHOWN := 3.2

var data: GameData
## Hauteur : sur le panneau des serments pendant un choix, au milieu du terrain au camp.
var top := 866.0
var _queue: Array[Dictionary] = []
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func push(o: Dictionary) -> void:
	_queue.append(o)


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
		_queue.pop_front()
	queue_redraw()


func _draw() -> void:
	if _queue.is_empty():
		return
	var g: Dictionary = data.content.gods[_queue[0].god]
	var o: Dictionary = g.oaths[_queue[0].tier]
	var a := minf(1.0, _t / 0.18) * minf(1.0, (SHOWN - _t) / 0.35)
	var r := Rect2(430, top + 24.0 * pow(1.0 - minf(_t / 0.25, 1.0), 2.0), 1060, 208)
	draw_set_transform(Vector2.ZERO)
	modulate.a = a
	draw_style_box(UiKit.skin("panel"), r)
	draw_rect(r.grow(-9), UiKit.GOD_COLORS[_queue[0].god], false, 3.0)
	UiKit.medal(self, data, _queue[0].god, r.position + Vector2(112, 104), 128.0)
	UiKit.text(self, UiKit.bold, "%s SERMENT" % ["PREMIER", "DEUXIÈME", "GRAND"][_queue[0].tier], r.position + Vector2(210, 52), 24, UiKit.DIM, HORIZONTAL_ALIGNMENT_LEFT, 0)
	UiKit.text(self, UiKit.black, UiKit.of(g.name).to_upper(), r.position + Vector2(208, 108), 54, UiKit.GOLD, HORIZONTAL_ALIGNMENT_LEFT, 0)
	var s := UiKit.fr(o.desc)
	UiKit.text(self, UiKit.bold, s, r.position + Vector2(210, 156), UiKit.fit_size(UiKit.bold, s, 800.0, 28), UiKit.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 0)
	for k in 3:
		UiKit.diamond(self, r.position + Vector2(960 + k * 30, 46), 11.0, UiKit.GOLD, k <= int(_queue[0].tier))
