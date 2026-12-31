## Barres de vie : boss, brutes, minotaures, et le roi (largeur négative : or, sous ses pieds).
class_name BarsView
extends Node2D

var bars: Array[Vector4] = []


func _draw() -> void:
	for b in bars:
		var king := b.w < 0.0
		var w := absf(b.w)
		var at := Vector2(roundf(b.x - w * 0.5), roundf(maxf(b.y, 96.0)))
		draw_rect(Rect2(at - Vector2(2, 2), Vector2(w + 4, 10)), Color(0.05, 0.03, 0.03, 0.85))
		draw_rect(Rect2(at, Vector2(w, 6)), Color("#3a2416"))
		var part := clampf(b.z, 0.0, 1.0)
		var c := Color("#e8b04a") if king else Color("#d9cfa8")
		if king and part < 0.35:
			c = Color("#e2502f")
		draw_rect(Rect2(at, Vector2(ceilf(w * part), 6)), c)
		draw_rect(Rect2(at, Vector2(ceilf(w * part), 2)), c.lightened(0.35))
