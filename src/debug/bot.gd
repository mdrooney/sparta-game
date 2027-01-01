## Joueur automatique pour l'équilibrage. style : "idle" (ne fait rien), "average", "good".
class_name Bot
extends RefCounted

const HOME := 26.0                 ## où il tient la ligne
var style := "average"
var input := BattleInput.new()
var _rng := RandomNumberGenerator.new()
var _think := 0
var _braced := false


func _init(style_: String, seed_: int) -> void:
	style = style_
	_rng.seed = seed_ + 991


func act(c: Campaign) -> BattleInput:
	var s := c.sim
	input.clear_edges()
	input.attack = false
	input.block = false
	input.heavy = false
	input.move = Vector2.ZERO
	if style == "idle" or s.king_down > 0.0:
		return input
	var k := s.king
	var good := style == "good"
	var p := Vector2(s.x[k], s.y[k])
	var weapon: Dictionary = c.data.content.weapons[s.weapon]
	var e := s.nearest(p.x, p.y, maxf(8.0, weapon.reach), true)
	# Le roi se tient sur la ligne, suit ses hommes à l'assaut et recule quand il est blessé.
	var low := s.hp[k] < s.max_hp[k] * (0.45 if good else 0.25)
	var post := Vector2(s.line_x + (-3.0 if low else 0.6), clampf(p.y, 6.0, 18.0))
	if s.posture == "assault" and not low:
		var prey := e if e >= 0 else _first_foe(s)
		if prey >= 0:
			post = Vector2(minf(s.x[prey] - minf(weapon.reach, 5.0) * 0.7, HOME + 24.0), s.y[prey])
	elif absf(s.line_x - HOME) > 2.0 and _touching(s, 12.0) == 0:
		post.x = HOME + 0.8
		if absf(p.x - post.x) < 0.5 and s.tick % 15 == 0:
			input.line_here = true
	for d in s.drops:
		if not low and absf(d.x - s.line_x) < (9.0 if good else 5.0):
			post = Vector2(d.x, d.y)
	# L'adroit dresse un mur à portée de lance de sa ligne, là où elle est nue.
	if good and s.active and s.posture == "phalanx" and s.corpses >= 60 and _count(s, "wall") < 3 and not low and _touching(s, 6.0) > 20:
		post = Vector2(s.line_x - 1.2, _bare(s))
		input.wall = absf(p.x - post.x) < 0.6 and absf(p.y - post.y) < 1.5 and s.tick % 15 == 0
	if e >= 0:
		input.aim = Vector2(s.x[e], s.y[e]) - p
		var gap := input.aim.length()
		input.attack = gap < float(weapon.reach) + 0.6
		_powers(s, good)
		# Frappe chargée quand la foule est dense : l'adroit l'utilise, le moyen de temps en temps.
		if s.king_charge > 0.0:
			input.heavy = s.king_charge < 0.79
			input.attack = false
		elif s.king_cool <= 0.0 and s.king_combo == 0 and s._foes_in(p.x, p.y, 4.0).size() >= (6 if good else 10) and (good or _rng.randf() < 0.2):
			input.heavy = true
	var to := post - p
	input.move = to.limit_length(1.0) if to.length() > 0.4 else Vector2.ZERO
	# Parer ce qui est annoncé sur soi ; le bot moyen réagit une fois sur trois.
	for g in s.telegraphs:
		if g.t < 0.2 and g.t > 0.16 and g.shape == "circle" and p.distance_to(Vector2(g.x, g.y)) < float(g.r):
			if good or _rng.randf() < 0.35:
				_think = 9
				if g.src >= 0:
					input.aim = Vector2(s.x[g.src], s.y[g.src]) - p
	if good:
		for g in s.charges:
			var from := Vector2(s.x[g.i], s.y[g.i])
			if _think == 0 and p.distance_to(from) < float(g.r) + 3.0 and p.distance_to(from) > float(g.r) + 0.5:
				_think = 7
				input.aim = from - p
	if _think > 0:
		_think -= 1
		input.block = true
		input.attack = false
		return input
	# L'adroit serre les boucliers le temps que tombe le coup annoncé d'un boss, puis reprend la phalange.
	var brace := false
	if good and s.active and s.tick % 5 == 0 and s.posture != "assault":
		for g in s.telegraphs:
			if g.t < 0.4 and (s.bosses.has(g.src) or g.kind == "fire") and (g.shape == "lane" or g.x < s.line_x + float(g.r)):
				brace = true
		for g in s.charges:
			brace = brace or s.bosses.has(g.i)
		if brace != (s.posture == "tortoise") and (brace or _braced):
			input.posture = "tortoise" if brace else "phalanx"
			_braced = brace
	if s.tick % (15 if good else 45) != 0 or not s.active or _braced:
		return input
	var shooters := 0
	for i in range(BattleSim.FOE, s.foes_hi):
		if s.alive[i] and s.type[i] == 1 and s.ammo[i] > 0:
			shooters += 1
	var close := _touching(s, 6.0)
	if s.fury >= 100.0 and (close > 15 or (close > 0 and not s.bosses.is_empty())):
		input.warcry = true
	if s.volleys > 0 and (s.foes > 40 or not s.bosses.is_empty()):
		input.javelins = true
	var want := "phalanx"
	if shooters >= 8 and close < 5:
		want = "tortoise"
	elif s.spawn_queue.is_empty() and s.foes > 0 and (_touching(s, 3.4) == 0 or s.foes <= 8 or s.allies < 12):
		want = "assault" # plus personne ne vient à la ligne, ou presque : aller les chercher
	elif good and s.aegis_time > 1.0:
		want = "assault" # invulnérables : le seul moment où rompre la ligne ne coûte rien
	if want != s.posture:
		if s.posture == "assault":
			input.line_here = true
		input.posture = want
	return input


## Pouvoirs : dès qu'ils servent à quelque chose.
func _powers(s: BattleSim, good: bool) -> void:
	if not s.active or s.tick % (6 if good else 40) != 0:
		return
	var near := s._foes_in(s.x[s.king], s.y[s.king], 5.0).size()
	for k in s.powers.size():
		if s.powers[k].cool <= 0.0 and near >= (8 if good else 5):
			if s.powers[k].id == "leap" and good and near < 14:
				continue
			input.set("power%d" % (k + 1), true)
			return


## Ennemis à moins de `reach` devant la ligne.
func _touching(s: BattleSim, reach: float) -> int:
	var n := 0
	for i in range(BattleSim.FOE, s.foes_hi):
		if s.alive[i] and s.x[i] < s.line_x + reach + s.radius_of(i) - 0.42:
			n += 1
	return n


## Milieu du tiers de ligne sans mur.
func _bare(s: BattleSim) -> float:
	for y: float in [12.0, 4.0, 20.0]:
		var free := true
		for b in s.builds:
			if b.kind == "wall" and absf(b.y - y) < 4.0:
				free = false
		if free:
			return y
	return 12.0


func _first_foe(s: BattleSim) -> int:
	var best := -1
	for i in range(BattleSim.FOE, s.foes_hi):
		if s.alive[i] and (best < 0 or s.x[i] < s.x[best]):
			best = i
	return best


func _count(s: BattleSim, kind: String) -> int:
	var n := 0
	for b in s.builds:
		if b.kind == kind:
			n += 1
	return n


## Décisions entre les vagues.
func camp(c: Campaign) -> void:
	while c.phase == Campaign.Phase.BOON:
		c.take_boon(_pick(c), _rng.randi_range(0, 1))
	if c.phase != Campaign.Phase.CAMP:
		return
	if style != "idle":
		c.heal_all()
		c.repair_all()
		for _k in 12:
			var best := ""
			for id: String in c.levels:
				# Le bot moyen achète le moins cher ; l'adroit préfère ce qui sert toute la troupe.
				if not c.upgrade_maxed(id) and (best == "" or _price(c, id) < _price(c, best)):
					best = id
			if best == "" or not c.buy_upgrade(best):
				break
		# Des murs à portée de lance derrière lesquels frapper, un passage au centre hérissé de pieux.
		for y: float in [4.0, 20.0]:
			c.build("wall", HOME + 1.4, y)
		for y: float in [12.0, 4.0, 20.0]:
			c.build("stakes", HOME + (2.4 if y == 12.0 else 3.4), y)
	c.start_wave()


## L'adroit suit un dieu et prend les cartes rares ; le moyen prend la plus rare une fois sur deux, sinon au hasard.
func _pick(c: Campaign) -> String:
	var best := _rng.randi_range(0, c.offer.size() - 1)
	if style == "good" or (style == "average" and _rng.randf() < 0.5):
		var top := -1.0
		for k in c.offer.size():
			var v := float(c.data.content.rarities[c.offer_rarity[k]].mul)
			if style == "good":
				if c.offer_kind == "power":
					v += 1.0 if c.power_level(c.offer[k]) > 0 else 0.0
				else:
					v += 0.25 * float(c.points.get(c.data.content.boons[c.offer[k]].god, 0))
			if v > top:
				top = v
				best = k
	return c.offer[best]


func _price(c: Campaign, id: String) -> float:
	return c.upgrade_cost(id) * (1.6 if style == "good" and (id == "javelin" or id == "king") else 1.0)
