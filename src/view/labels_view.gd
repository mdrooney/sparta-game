## Textes posés sur le défilé : noms des hommes, dégâts des gros coups du roi, riposte prête, promotions.
## Les noms ne se chevauchent pas : champion, roi, vétérans, proches du roi, puis les autres, tant qu'il y a de la place.
class_name LabelsView
extends Control

const Ev := BattleSim.Ev
const MAX_TAGS := 44
const SORT_EVERY := 0.2
const NEAR := 6.0                 ## autour du roi, en unités
## Grille d'occupation de l'écran, en pixels.
const CELL_W := 16
const CELL_H := 12
const COLS := 120
const ROWS := 90
const TOP := 100.0
const BOTTOM := 930.0
const NUMBER_LIFE := 0.95
const GROUP := 0.30               ## des coups aussi proches s'ajoutent dans le même chiffre

var world: WorldView
var campaign: Campaign
var mode := "near"                ## "near", "all" ou "none"
var numbers := true
var blend := 1.0
## Hommes dont le nom est affiché, par priorité.
var tags: Array[int] = []

var _sim: BattleSim
var _clock := 0.0
var _sort_t := 0.0
var _lines := {}                  ## homme → {text, line, size}
var _grid := PackedByteArray()
var _numbers: Array[Dictionary] = []   ## {at, sum, hits, t, last, kind}
var _rises: Array[Dictionary] = []     ## {man, text, t}
var _kind := ""
var _kind_until := 0.0


func _init() -> void:
	_grid.resize(COLS * ROWS)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func bind(c: Campaign, w: WorldView) -> void:
	campaign = c
	world = w
	_sim = c.sim
	tags.clear()
	_lines.clear()
	_numbers.clear()
	_rises.clear()
	_kind = ""
	_sort_t = 0.0


func on_events(events: Array) -> void:
	var sum := 0.0
	var hits := 0
	for e: Array in events:
		match e[0]:
			Ev.SWING:
				_kind = e[4] if e[4] in ["finish", "riposte", "heavy"] else ""
				_kind_until = _sim.time + 0.3
			Ev.POWER:
				if e[1] in ["shield_bash", "spear_throw", "whirlwind"]:
					_kind = "power"
					_kind_until = _sim.time + (0.1 if e[1] != "whirlwind" else _sim.king_spin + 0.2)
			Ev.BLAST:
				if e[4] == "leap":
					_kind = "power"
					_kind_until = _sim.time + 0.1
			Ev.HIT:
				if e[4]:
					sum += e[2]
					hits += 1
			Ev.RANK_UP:
				if int(e[2]) >= 3:
					_rises.append({"man": e[1], "text": "Troisième galon", "t": 1.6})
	if hits > 0 and numbers and _kind != "" and _sim.time <= _kind_until:
		_count(sum, hits)


func _count(sum: float, hits: int) -> void:
	if not _numbers.is_empty() and _numbers[-1].kind == _kind and _clock - float(_numbers[-1].last) < GROUP:
		_numbers[-1].sum += sum
		_numbers[-1].hits += hits
		_numbers[-1].last = _clock
		_numbers[-1].t = NUMBER_LIFE
		return
	if _numbers.size() >= 4:
		_numbers.pop_front()
	var at := Vector2(_sim.x[_sim.king], _sim.y[_sim.king]) + _sim.king_aim * 1.6
	_numbers.append({"at": at, "sum": sum, "hits": hits, "t": NUMBER_LIFE, "last": _clock, "kind": _kind})


func advance(dt: float) -> void:
	_clock += dt
	_sort_t -= dt
	if _sort_t <= 0.0:
		_sort_t = SORT_EVERY
		_choose()
	for list: Array in [_numbers, _rises]:
		for i in range(list.size() - 1, -1, -1):
			list[i].t -= dt
			if list[i].t <= 0.0:
				list.remove_at(i)
	queue_redraw()


func _feet(i: int) -> Vector2:
	return world.world_to_screen(Vector2(lerpf(_sim.px[i], _sim.x[i], blend), lerpf(_sim.py[i], _sim.y[i], blend)))


## Hauteur du texte au-dessus des pieds, insignes compris.
func _lift(i: int) -> float:
	if i == _sim.king:
		return 132.0
	var up := 86.0
	if _sim.laurels[i] > 0:
		up += 34.0 if i == world.champion() else 24.0
	if _sim.galons[i] > 0 and (_sim.laurels[i] > 0 or absf(_sim.x[i] - _sim.x[_sim.king]) < 4.0):
		up += 8.0 + 8.0 * _sim.galons[i]
	return up


func _name_of(i: int) -> String:
	if UiKit.is_viewer(i):
		return UiKit.viewers.name_of(i)
	return UiKit.soldier(campaign.data, i) if i == world.champion() else ""


func _rank(i: int, near: float) -> float:
	if i == world.champion():
		return 5.0
	if i == _sim.king:
		return 4.0
	if _sim.galons[i] >= 3:
		return 3.0
	if near < NEAR:
		return 2.0 - near / NEAR
	return 0.5 if mode == "all" else -1.0


func _choose() -> void:
	var before := tags.duplicate()
	tags.clear()
	if mode == "none" or _sim == null:
		return
	var pool: Array[Vector2] = []
	var kx := _sim.x[_sim.king]
	var ky := _sim.y[_sim.king]
	for i in BattleSim.FOE:
		if not _sim.alive[i] or _name_of(i) == "":
			continue
		var r := _rank(i, Vector2(_sim.x[i] - kx, _sim.y[i] - ky).length())
		if r >= 0.0:
			pool.append(Vector2(r + (0.6 if before.has(i) else 0.0), -i)) # ceux déjà affichés le restent : pas de clignotement
	pool.sort()
	_grid.fill(0)
	var guarded := false
	for k in range(pool.size() - 1, -1, -1):
		var i := int(-pool[k].y)
		if not guarded and i != world.champion(): # après le champion, aucun nom ne couvre le roi
			guarded = true
			var body := _feet(_sim.king)
			_claim(Rect2(body.x - 40.0, body.y - 100.0, 96.0, 104.0))
		var w: float = _line(i).size.x + (26.0 if i == world.champion() else 0.0)
		var at := _feet(i)
		if _claim(Rect2(at.x - w * 0.5 - 4.0, at.y - _lift(i) - 22.0, w + 8.0, 24.0)):
			tags.append(i)
			if tags.size() >= MAX_TAGS:
				return


## Réserve un rectangle de l'écran ; faux s'il déborde ou touche un autre texte.
func _claim(r: Rect2) -> bool:
	if r.position.x < 4.0 or r.end.x > 1916.0 or r.position.y < TOP or r.end.y > BOTTOM:
		return false
	var x0 := int(r.position.x) / CELL_W
	var x1 := int(r.end.x) / CELL_W
	var y0 := int(r.position.y) / CELL_H
	var y1 := int(r.end.y) / CELL_H
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if _grid[y * COLS + x]:
				return false
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			_grid[y * COLS + x] = 1
	return true


## Texte mis en forme une seule fois par homme.
func _line(i: int) -> Dictionary:
	var s := _name_of(i)
	var size := 22 if i == world.champion() or i == _sim.king else 18
	var l: Dictionary = _lines.get(i, {})
	if l.is_empty() or l.text != s or l.px != size:
		var t := TextLine.new()
		t.add_string(s, UiKit.names, size)
		l = {"text": s, "line": t, "size": t.get_size(), "px": size}
		_lines[i] = l
	return l


func _draw() -> void:
	if _sim == null or world == null:
		return
	var ci := get_canvas_item()
	for k in range(tags.size() - 1, -1, -1):
		var i := tags[k]
		if not _sim.alive[i]:
			continue
		var l := _line(i)
		if l.text == "":
			continue
		var champion := i == world.champion()
		var at := (_feet(i) - Vector2(l.size.x * 0.5, _lift(i) + 22.0)).round()
		var color := UiKit.GOLD if champion or i == _sim.king else UiKit.CREAM
		var line: TextLine = l.line
		line.draw_outline(ci, at, 7, UiKit.INK)
		line.draw(ci, at, color)
		if champion:
			UiKit.diamond(self, at + Vector2(-10, l.size.y * 0.55), 6.0, UiKit.GOLD)
	for r in _rises:
		if _sim.alive[r.man]:
			var at := _feet(r.man) - Vector2(0, _lift(r.man) + 26.0 + (1.6 - r.t) * 16.0)
			UiKit.text(self, UiKit.bold, r.text, at, 19, Color(UiKit.GOLD, minf(1.0, r.t * 2.0)), HORIZONTAL_ALIGNMENT_CENTER, 7)
	if _sim.king_riposte > 0.0 and _sim.king_down <= 0.0:
		UiKit.text(self, UiKit.black, "RIPOSTE", _feet(_sim.king) - Vector2(0, 136), 24, Color("d3f0ff"), HORIZONTAL_ALIGNMENT_CENTER, 8)
	for n in _numbers:
		var age: float = NUMBER_LIFE - n.t
		var size := clampi(28 + int(sqrt(n.sum) * 0.22), 28, 52)
		var at := world.world_to_screen(n.at) - Vector2(0, 92.0 + 46.0 * (1.0 - pow(1.0 - age / NUMBER_LIFE, 2.0)))
		at.y = maxf(at.y, TOP + 50.0)
		var a := minf(1.0, n.t * 3.0)
		UiKit.text(self, UiKit.digits, UiKit.grouped(int(n.sum)), at, size, Color(Color("fff0b0") if n.kind != "riposte" else Color("d3f0ff"), a), HORIZONTAL_ALIGNMENT_CENTER, 9)
		if n.hits > 1:
			UiKit.text(self, UiKit.bold, "%d touchés" % n.hits, at + Vector2(0, 22), 18, Color(UiKit.CREAM, a), HORIZONTAL_ALIGNMENT_CENTER, 7)
