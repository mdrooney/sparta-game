## Joueur automatique pour l'équilibrage. style : "idle" (ne fait rien), "average", "good".
class_name Bot
extends RefCounted

var style := "average"
var input := BattleInput.new()
var _rng := RandomNumberGenerator.new()
var _think := 0


func _init(style_: String, seed_: int) -> void:
	style = style_
	_rng.seed = seed_ + 991


func act(c: Campaign) -> BattleInput:
	var s := c.sim
	input.clear_edges()
	input.attack = false
	input.block = false
	input.move = Vector2.ZERO
	if style == "idle" or s.king_down > 0.0:
		return input
	var k := s.king
	var good := style == "good"
	var p := Vector2(s.x[k], s.y[k])
	var e := s.nearest(p.x, p.y, 8.0, true)
	var weapon: Dictionary = c.data.content.weapons[s.weapon]
	# Le roi se tient sur la ligne et recule quand il est blessé.
	var low := s.hp[k] < s.max_hp[k] * (0.45 if good else 0.25)
	var post := Vector2(s.line_x + (-3.0 if low else 0.6), clampf(p.y, 6.0, 18.0))
	for d in s.drops:
		if not low and absf(d.x - s.line_x) < (9.0 if good else 5.0):
			post = Vector2(d.x, d.y)
	if e >= 0:
		input.aim = Vector2(s.x[e], s.y[e]) - p
		input.attack = input.aim.length() < float(weapon.reach) + 0.6
	var to := post - p
	input.move = to.limit_length(1.0) if to.length() > 0.4 else Vector2.ZERO
	# Parer ce qui est annoncé sur soi ; le bot moyen réagit une fois sur trois.
	for g in s.telegraphs:
		if g.t < 0.2 and g.t > 0.16 and g.shape == "circle" and p.distance_to(Vector2(g.x, g.y)) < float(g.r):
			if good or _rng.randf() < 0.35:
				_think = 9
				if g.src >= 0:
					input.aim = Vector2(s.x[g.src], s.y[g.src]) - p
	if _think > 0:
		_think -= 1
		input.block = true
		input.attack = false
		return input
	if s.tick % (15 if good else 45) != 0 or not s.active:
		return input
	var archers := 0
	var close := 0
	for i in range(BattleSim.FOE, s.foes_hi):
		if s.alive[i]:
			if s.x[i] < s.line_x + 6.0:
				close += 1
			if s.type[i] == 1:
				archers += 1
	if s.fury >= 100.0 and close > 15:
		input.warcry = true
	if s.foes > 40 and s.volleys > 0:
		input.javelins = true
	var want := "phalanx"
	if archers >= 8 and close < 5:
		want = "tortoise"
	elif archers > 0 and archers == s.foes:
		want = "assault"
	elif good and s.warcry_time > 2.0:
		want = "assault"
	if want != s.posture:
		if s.posture == "assault":
			input.line_here = true
		input.posture = want
	if good and close > 20 and s.corpses >= 60 and s.builds.size() < 3:
		input.wall = true
	return input


## Décisions entre les vagues.
func camp(c: Campaign) -> void:
	if c.phase == Campaign.Phase.BOON:
		c.take_boon(c.offer[_rng.randi_range(0, c.offer.size() - 1)])
	if c.phase != Campaign.Phase.CAMP:
		return
	if style != "idle":
		c.heal_all()
		c.repair_all()
		for _k in 12:
			var ids: Array = c.levels.keys()
			var best := ""
			for id: String in ids:
				if not c.upgrade_maxed(id) and (best == "" or c.upgrade_cost(id) < c.upgrade_cost(best)):
					best = id
			if best == "" or not c.buy_upgrade(best):
				break
		var x := c.sim.line_x + 5.0
		for y: float in [4.0, 20.0]:
			c.build("wall", x, y)
		for y: float in [12.0, 4.0, 20.0]:
			c.build("stakes", x + (0.0 if y == 12.0 else 3.0), y)
	c.start_wave()
