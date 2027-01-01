extends TestCase


func _camp(c: Campaign) -> void:
	c.start_wave()
	c.sim.spawn_queue.clear()
	for _i in 80:
		c.step(BattleInput.new())


func test_flow() -> void:
	var c := new_run()
	check(c.phase == Campaign.Phase.CAMP, "on commence au camp")
	_camp(c)
	check(c.phase == Campaign.Phase.BOON and c.offer.size() == 3, "trois faveurs après la vague")
	check(not c.take_boon("inconnue"), "faveur absente refusée")
	check(c.offer_kind == "power" and c.take_boon(c.offer[0]) and c.phase == Campaign.Phase.BOON, "après la vague 1, un pouvoir puis une faveur")
	check(c.sim.powers.size() == 1 and c.offer_kind == "boon" and c.offer.size() == 3, "trois faveurs ensuite")
	check(c.take_boon(c.offer[0]) and c.phase == Campaign.Phase.CAMP, "puis le camp")
	check(c.score() == 500, "500 points par vague")


func test_upgrades() -> void:
	var c := new_run()
	check(not c.buy_upgrade("armor"), "sans bronze : refusé")
	c.bronze = 1000.0
	var hp := c.sim.max_hp[5]
	check(c.buy_upgrade("armor"), "achat")
	near(c.sim.max_hp[5], hp * 1.15, 0.01, "vie des hoplites")
	check(c.upgrade_cost("armor") > 80, "le coût monte")
	var king_hp := c.sim.max_hp[c.sim.king]
	c.buy_upgrade("king")
	check(c.sim.max_hp[c.sim.king] > king_hp, "vie du roi")
	for _i in 9:
		c.bronze = 1e6
		c.buy_upgrade("shield")
	check(c.levels.shield == 5, "plafond des boucliers")


func test_heal_and_repair() -> void:
	var c := new_run()
	c.sim.hp[4] = 10.0
	c.sim.shield[4] = 0.0
	check(c.heal_cost() > 0 and c.repair_cost() > 0, "coûts")
	c.bronze = 100.0
	c.heal_all()
	c.repair_all()
	near(c.sim.hp[4], c.sim.max_hp[4], 0.01, "soigné")
	near(c.sim.shield[4], c.sim.shield_max(), 0.01, "réparé")
	check(c.heal_cost() == 0 and c.repair_cost() == 0, "plus rien à payer")


func test_builds() -> void:
	var c := new_run()
	check(not c.build("wall", 32.0, 12.0), "mur sans corps refusé")
	check(not c.build("oil", 32.0, 12.0), "fosse verrouillée")
	c.wood = 20.0
	check(c.build("stakes", 32.0, 12.0), "pieux")
	check(not c.build("stakes", 32.5, 12.0), "chevauchement refusé")
	near(c.wood, 12.0, 0.01, "bois payé")


func test_unlocks_valid_and_reachable() -> void:
	var p := Profile.load_from(data, "")
	var known: Array[String] = ["waves", "king_kills", "parries", "boss_parries", "walls_built", "walls_battle", "javelin_kills", "arrows_blocked",
			"perfect_waves", "boss_kills", "warcries", "pickups", "heavy_kills", "ripostes", "veterans3", "grand_oaths"]
	for q: Dictionary in data.content.quests:
		var table: Dictionary = data.bal.builds if q.unlock[0] == "build" else data.content[q.unlock[0] + "s"]
		check(table.has(q.unlock[1]), q.id + " débloque un élément existant")
		check(not p.is_unlocked(q.unlock[0], q.unlock[1]), q.id + " : verrouillé au départ")
		check(known.has(q.stat) or (q.stat.begins_with("kills_") and data.bal.enemies.has(q.stat.substr(6))), q.id + " : compteur connu")
	for id: String in data.content.boons:
		check(data.content.boons[id].has("start") != not p.quest_for("boon", id).is_empty(), id + " : départ ou exploit")


func test_quest_unlocks_during_run() -> void:
	var c := new_run()
	c.sim.add_stat("waves", 3)
	for _i in 15:
		c.step(BattleInput.new())
	check(c.profile.is_unlocked("weapon", "sword") and c.new_unlocks.size() == 1, "glaive débloqué en pleine partie")


func test_save_roundtrip() -> void:
	var path := "user://test_profile.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var p := Profile.load_from(data, path)
	p.done["q_wave3"] = true
	p.totals["kills"] = 12.0
	p.settings.weapon = "sword"
	p.save()
	var q := Profile.load_from(data, path)
	check(q.done.has("q_wave3") and q.totals.kills == 12.0 and q.settings.weapon == "sword", "relu")
	for bad in ["", "[]", "{\"totals\": 3, \"done\": [], \"settings\": {\"sfx\": \"x\", \"weapon\": \"club\"}, \"runs\": \"a\"}"]:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(bad)
		f.close()
		var r := Profile.load_from(data, path)
		check(r.runs == 0 and r.settings.weapon == "spear" and r.settings.sfx is float, "fichier abîmé toléré")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
