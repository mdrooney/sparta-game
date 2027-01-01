## Parties complètes jouées par le bot : godot --headless --path . -s tools/bot_run.gd -- style=average seeds=1-3 [weapon=sword] [max=30] [all]
extends SceneTree


func _initialize() -> void:
	var opt := {"style": "average", "seeds": "1-3", "weapon": "spear", "max": "30"}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var data := GameData.load_files()
	var span: PackedStringArray = opt.seeds.split("-")
	for sd in range(int(span[0]), int(span[-1]) + 1):
		var profile := Profile.load_from(data, "")
		if opt.has("all"):
			for q: Dictionary in data.content.quests:
				profile.done[q.id] = true
		var c := Campaign.new(data, profile, sd, opt.weapon)
		var bot := Bot.new(opt.style, sd)
		var t0 := Time.get_ticks_msec()
		var worst := 0
		while c.phase != Campaign.Phase.OVER and c.wave <= int(opt.max):
			if c.phase == Campaign.Phase.BATTLE:
				var i := bot.act(c)
				var u := Time.get_ticks_usec()
				c.step(i)
				worst = maxi(worst, Time.get_ticks_usec() - u)
			else:
				bot.camp(c)
				if opt.has("trace"):
					print("  t=%ds vague %d vivants %d" % [(Time.get_ticks_msec() - t0) / 1000, c.wave, c.sim.allies])
		var minutes := 0.0
		var line := ""
		for h in c.history:
			minutes += h.time / 60.0
			line += " %d:%d/%d(%ds)" % [h.wave, h.losses, h.kills, int(h.time)]
		print("%s graine %d : vague %d, score %d, %.1f min, tués %d, roi %d, rois %d, parades %d, exploits %d | pire pas %.1f ms, calcul %.0f s"
				% [opt.style, sd, c.wave, c.score(), minutes, c.sim.stats.get("kills", 0), c.sim.stats.get("king_kills", 0), c.sim.stats.get("kings", 0),
				c.sim.stats.get("parries", 0), c.unlocked_now.size(), worst / 1000.0, (Time.get_ticks_msec() - t0) / 1000.0])
		print("   pertes/tués :", line)
		print("   niveaux ", c.levels, " faveurs ", c.boons, " points ", c.points, " pouvoirs ", c.sim.powers.map(func(p: Dictionary) -> String: return "%s %d" % [p.id, p.level]), " bronze ", int(c.bronze))
	quit()
