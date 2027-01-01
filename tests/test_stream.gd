## Mode spectateurs : chat Twitch simulé en local et registre des noms. Aucun accès à Internet.
extends TestCase

var _got: Array = []
var _states: Array = []


func _chat(server: FakeChat) -> TwitchChat:
	var c := TwitchChat.new()
	c.url = server.url()
	c.retry_min = 0.05
	_got.clear()
	_states.clear()
	c.message.connect(func(l: String, d: String, t: String) -> void: _got.append([l, d, t]))
	var weak: WeakRef = weakref(c) # une capture directe créerait un cycle
	c.state_changed.connect(func() -> void: _states.append(weak.get_ref().state))
	return c


## Fait tourner le serveur et le client jusqu'à la condition, 1 s au plus.
func _until(server: FakeChat, c: TwitchChat, done: Callable) -> bool:
	var end := Time.get_ticks_msec() + 1000
	while Time.get_ticks_msec() < end:
		server.poll()
		c.poll(0.002)
		if done.call():
			return true
		OS.delay_usec(500)
	return false


func _join(server: FakeChat, c: TwitchChat) -> void:
	c.connect_to("Sparte")
	check(_until(server, c, func() -> bool: return c.state == TwitchChat.State.ON), "connecté à la chaîne")


func _battle(seed_ := 1) -> BattleSim:
	var c := new_run(seed_)
	c.start_wave()
	return c.sim


func _crowd(v: Viewers, n: int, prefix := "v") -> void:
	for k in n:
		v.request(prefix + str(k), "")


# ------------------------------------------------------------------ Chat

func test_channel_names() -> void:
	for raw: String in ["sparte_300", " Sparte_300 ", "@SPARTE_300", "#sparte_300", "https://twitch.tv/sparte_300",
			"https://www.twitch.tv/Sparte_300/videos?x=1", "twitch.tv/sparte_300/", "https://m.twitch.tv/sparte_300#a",
			"https://www.twitch.tv/popout/sparte_300/chat"]:
		check(TwitchChat.channel_name(raw) == "sparte_300", "saisie comprise : " + raw)
	for raw: String in ["", "  ", "@", "a", "deux mots", "léonidas", "https://twitch.tv/", "https://ailleurs.tv/sparte",
			"x".repeat(26), "sparte\r\nQUIT", "sparte,autre"]:
		check(TwitchChat.channel_name(raw) == "", "saisie refusée : " + raw.c_escape())
	var c := TwitchChat.new()
	check(not c.connect_to("deux mots") and c.state == TwitchChat.State.OFF and c.text().contains("invalide"), "nom invalide expliqué")


func test_connect_is_anonymous() -> void:
	var s := FakeChat.new()
	var c := _chat(s)
	_join(s, c)
	check(_states == [TwitchChat.State.CONNECTING, TwitchChat.State.ON], "états signalés une fois")
	check(s.received.size() == 3 and s.received[0].begins_with("CAP REQ :twitch.tv/tags"), "étiquettes demandées")
	check(RegEx.create_from_string("^NICK justinfan\\d+$").search(s.received[1]) != null, "pseudonyme anonyme")
	check(s.received[2] == "JOIN #sparte", "chaîne en minuscules")
	s.send("PING :tmi.twitch.tv\r\n")
	check(_until(s, c, func() -> bool: return "PONG :tmi.twitch.tv" in s.received), "PONG")
	for line in s.received:
		check(not line.begins_with("PASS") and not line.begins_with("PRIVMSG"), "ni jeton ni message")
	c.close()
	check(c.state == TwitchChat.State.OFF and c.text() == "Chat déconnecté.", "fermé")
	s.stop()


func test_messages_and_frames() -> void:
	var s := FakeChat.new()
	var c := _chat(s)
	_join(s, c)
	s.say("ana", "!300", "badges=;display-name=Ana\\sB\\:\\\\c;mod=0")
	s.say("bob", "a :b !300", "display-name=;mod=0")
	s.say("hana", "salut", "display-name=花子")
	s.say("nu", "sans étiquette")
	# Une ligne en trois trames, puis deux lignes et demie en une.
	s.send("@display-name=Cut :cut!cut@cut PRIV")
	s.send("MSG #sparte :!3")
	s.send("00\r\n:d!d@d PRIVMSG #sparte :un\r\n:e!e@e PRIVMSG #sparte :deux\r\n:f!f@f PRIVMSG")
	s.send(" #sparte :trois\r\n")
	check(_until(s, c, func() -> bool: return _got.size() == 8), "huit messages")
	check(_got == [["ana", "Ana B;\\c", "!300"], ["bob", "bob", "a :b !300"], ["hana", "花子", "salut"],
			["nu", "nu", "sans étiquette"], ["cut", "Cut", "!300"], ["d", "d", "un"], ["e", "e", "deux"], ["f", "f", "trois"]], "contenu")
	check(TwitchChat.tag("a=1;display-name=A\\sB\\:\\\\c\\", "display-name") == "A B;\\c", "échappements IRCv3")
	# Lignes malformées : ignorées sans erreur.
	for bad: String in ["\r\n", "@\r\n", ":\r\n", "@a=b\r\n", ":x\r\n", "PRIVMSG\r\n", "PRIVMSG #sparte :anonyme\r\n", "x".repeat(40000), "\r\n", "x".repeat(70000), "\r\n"]:
		s.send(bad)
	s.say("fin", "ok")
	check(_until(s, c, func() -> bool: return _got.size() == 9) and _got[-1][0] == "fin", "le chat survit aux lignes malformées")
	c.close()
	s.stop()


func test_cut_and_retry() -> void:
	var s := FakeChat.new()
	var c := _chat(s)
	_join(s, c)
	s.cut()
	check(_until(s, c, func() -> bool: return c.state == TwitchChat.State.RETRY), "coupure vue")
	check(c.text().contains("perdue") and c.text().contains("Nouvel essai"), "coupure expliquée")
	check(_until(s, c, func() -> bool: return c.state == TwitchChat.State.ON) and s.joins == 2, "reprise")
	s.send(":tmi.twitch.tv RECONNECT\r\n")
	check(_until(s, c, func() -> bool: return c.state == TwitchChat.State.RETRY), "RECONNECT obéi")
	check(_until(s, c, func() -> bool: return c.state == TwitchChat.State.ON) and s.joins == 3, "nouvelle reprise")
	s.say("ana", "!300")
	check(_until(s, c, func() -> bool: return _got.size() == 1), "les messages reviennent")
	s.send("@msg-id=msg_channel_suspended :tmi.twitch.tv NOTICE #sparte :This channel has been suspended.\r\n")
	check(_until(s, c, func() -> bool: return c.state == TwitchChat.State.OFF) and c.text().contains("accessible"), "chaîne suspendue")
	s.stop()


func test_refusal_and_timeout() -> void:
	var s := FakeChat.new()
	s.welcome = false
	var c := _chat(s)
	c.timeout = 0.05
	c.connect_to("sparte")
	check(_until(s, c, func() -> bool: return c.state == TwitchChat.State.RETRY) and c.text().contains("ne répond pas"), "serveur muet")
	c.timeout = 5.0
	c.connect_to("sparte")
	_until(s, c, func() -> bool: return s.joins >= 2)
	s.send(":tmi.twitch.tv NOTICE * :Login unsuccessful\r\n")
	check(_until(s, c, func() -> bool: return c.state == TwitchChat.State.RETRY) and c.text().contains("refusé"), "identification refusée")
	s.stop()
	# Attente croissante et plafonnée.
	c.retry_min = 1.0
	c._tries = 0
	var waits: Array[float] = []
	for _i in 12:
		c._retry("")
		waits.append(c._clock)
	check(waits[0] <= 1.0 and waits[3] > waits[1] and waits[11] <= 60.0 and waits[11] >= 48.0, "attente croissante, 60 s au plus")
	c.close()


## Câble débranché : rien n'annonce la coupure, le serveur ne répond simplement plus.
func test_silent_cut() -> void:
	var s := FakeChat.new()
	var c := _chat(s)
	c.heartbeat = 0.1
	_join(s, c)
	check(not _until(s, c, func() -> bool: return c.state != TwitchChat.State.ON), "un chat calme reste connecté")
	var end := Time.get_ticks_msec() + 1000
	while c.state == TwitchChat.State.ON and Time.get_ticks_msec() < end:
		c.poll(0.002)
		OS.delay_usec(500)
	check(c.state == TwitchChat.State.RETRY, "liaison morte détectée")
	c.close()
	s.stop()


func test_close_while_reading() -> void:
	var s := FakeChat.new()
	var c := _chat(s)
	_join(s, c)
	var weak: WeakRef = weakref(c)
	c.message.connect(func(_l: String, _d: String, _t: String) -> void: weak.get_ref().close())
	s.send(":a!a@a PRIVMSG #sparte :1\r\n:b!b@b PRIVMSG #sparte :2\r\n")
	check(_until(s, c, func() -> bool: return c.state == TwitchChat.State.OFF) and _got.size() == 1, "fermé au premier message")
	s.stop()


func test_burst() -> void:
	var s := FakeChat.new()
	var c := _chat(s)
	var v := Viewers.new(1)
	v.bind(_battle())
	c.message.connect(v.on_message)
	_join(s, c)
	var tags := "badge-info=;badges=;color=#FF0000;emotes=;id=%s;mod=0;room-id=1;tmi-sent-ts=1;user-id=1;" % "a".repeat(200)
	for k in 2000:
		s.say("viewer%d" % k, "!300", tags + "display-name=Viewer%d" % k)
	var worst := 0
	var most := 0
	var end := Time.get_ticks_msec() + 2000
	while _got.size() < 2000 and Time.get_ticks_msec() < end:
		s.poll()
		var before := _got.size()
		var t := Time.get_ticks_usec()
		c.poll(0.016)
		worst = maxi(worst, Time.get_ticks_usec() - t)
		most = maxi(most, _got.size() - before)
	check(_got.size() == 2000, "aucun message perdu : %d" % _got.size())
	check(most <= TwitchChat.PER_POLL, "débit borné par image")
	check(worst < 30000, "pas de blocage : %d µs" % worst)
	print("    rafale : pire image %.1f ms" % (worst / 1000.0))
	check(v.count() == 299 and v.waiting() == Viewers.MAX_WAITING, "299 hommes, file pleine")
	c.close()
	s.stop()


# ------------------------------------------------------------------ Registre

func test_commands() -> void:
	var v := Viewers.new(1)
	var s := _battle()
	v.bind(s)
	for t: String in ["300", "!3000", "salut !300", "!", "", "!30"]:
		v.on_message("ana", "Ana", t)
	check(v.count() == 0, "rien sans la commande")
	var k := 0
	for t: String in ["!300", "  !300  ", "! 300", "!300 svp", "!300 \U0E0000"]:
		v.on_message("u%d" % k, "", t)
		k += 1
	check(v.count() == 5, "commande tolérante")
	var i := v.index_of("U0")
	check(i > 0 and v.name_of(i) == "u0", "login insensible à la casse, sert de nom")
	check(v.request("u0", "Autre") == Viewers.Result.ALREADY and v.index_of("u0") == i, "un spectateur, un homme")
	v.on_message("u0", "", " !QUIT ")
	check(v.index_of("u0") == -1 and v.name_of(i) == "" and v.count() == 4, "départ")


func test_assignment() -> void:
	var v := Viewers.new(3)
	var s := _battle()
	for i in range(200, 300):
		kill(s, i)
	v.bind(s)
	_crowd(v, 60)
	var ranks := 0.0
	for k in 60:
		ranks += s.rank[v.index_of("v%d" % k)]
	var mean := 0.0
	for i in range(1, 200):
		mean += s.rank[i]
	check(ranks / 60.0 < mean / 199.0 * 0.8, "premiers rangs préférés : %.1f contre %.1f" % [ranks / 60.0, mean / 199.0])
	_crowd(v, 300)
	check(v.count() == 199 and v.waiting() == 101, "un homme chacun, le reste attend")
	var seen := {}
	for p in v.roster():
		if p.man >= 0:
			seen[p.man] = true
			check(s.alive[p.man] == 1 and p.man != s.king, "vivant et non roi")
	check(seen.size() == 199, "aucun homme partagé")
	var i := v.index_of("v0")
	v.leave("v0")
	check(v.index_of("v199") == i and v.waiting() == 100, "le premier de la file prend la place")
	_crowd(v, 700)
	check(v.waiting() == Viewers.MAX_WAITING and v.request("trop", "") == Viewers.Result.FULL, "file bornée")


func test_death_and_reenlist() -> void:
	var v := Viewers.new(1)
	var s := _battle()
	v.bind(s)
	v.request("ana", "Ana")
	var i := v.index_of("ana")
	kill(s, i)
	v.on_death(i)
	check(v.index_of("ana") == -1 and v.count() == 0 and v.name_of(i) == "Ana", "mort, mais son nom reste pour l'annonce")
	check(v.request("ana", "Ana") == Viewers.Result.WAITING, "réengagement noté")
	v.leave("ana")
	check(v.request("ana", "Ana") == Viewers.Result.WAITING and v.name_of(i) == "", "partir ne contourne pas l'attente")
	v.request("bob", "Bob")
	check(v.count() == 1 and v.index_of("ana") == -1, "les autres passent")
	v.on_wave_end()
	var j := v.index_of("ana")
	check(j >= 0 and j != i and v.waiting() == 0, "un nouvel homme à la vague suivante")
	kill(s, v.index_of("bob"))
	v.on_death(v.index_of("bob"))
	v.on_wave_end()
	check(v.index_of("bob") == -1, "sans !300, pas de nouvel homme")
	v.on_death(BattleSim.FOE + 3)
	v.on_death(-1)


func test_becomes_king() -> void:
	var v := Viewers.new(1)
	var s := _battle()
	v.bind(s)
	_crowd(v, 400)
	kill(s, s.king)
	steps(s, BattleInput.new(), 90)
	check(s.alive[s.king] == 1 and v.name_of(s.king) != "", "le nouveau roi garde son spectateur")


func test_new_run_keeps_people() -> void:
	var v := Viewers.new(1)
	check(v.request("v0", "") == Viewers.Result.WAITING, "inscription avant la partie")
	v.bind(_battle())
	_crowd(v, 310)
	var i := v.index_of("v5")
	v.on_death(i)
	v.bind(_battle(2))
	check(v.count() == 299 and v.waiting() == 11, "tous réaffectés, morts compris")
	check(v.index_of("v5") >= 0 and v.index_of("v298") >= 0 and v.index_of("v299") == -1, "ordre d'inscription gardé")
	v.clear()
	check(v.count() == 0 and v.waiting() == 0 and v.roster().is_empty() and v.name_of(5) == "", "tout oublié")


func test_remove_hide_and_list() -> void:
	var v := Viewers.new(1)
	v.bind(_battle())
	check(v.add_list("Ana, Bob;  Chloé \r\n\n@Dan\n,ana") == 4, "liste collée, doublon ignoré")
	var i := v.index_of("chloé")
	check(v.name_of(i) == "Chloé", "nom accentué")
	v.hidden = true
	check(v.name_of(i) == "" and v.count() == 4, "noms masqués")
	v.hidden = false
	v.remove("Chloé")
	check(v.name_of(i) == "" and v.request("chloé", "Chloé") == Viewers.Result.BANNED, "retiré pour la session")
	v.clear()
	v.bind(_battle())
	check(v.add_list("Chloé") == 0, "toujours refusé après clear et nouvelle partie")


func test_hostile_names() -> void:
	check(Viewers.clean_name("[b]Gras[/b]") == "(b)Gras(/b)", "BBCode neutralisé")
	check(Viewers.clean_name("a\u202Eb\u200Bc\u0007d\u2066e\uFEFF") == "abcde", "invisibles et sens d'écriture")
	check(Viewers.clean_name("Z" + "\u0301".repeat(50) + "o") == "Z\u0301\u0301o", "accents empilés")
	check(Viewers.clean_name("\u0301\u0301a") == "a", "accent orphelin")
	check(Viewers.clean_name("  a \t\n b  ") == "a b", "espaces")
	check(Viewers.clean_name("x".repeat(5000)).length() == 25, "25 caractères")
	check(Viewers.clean_name("花子") == "花子" and Viewers.clean_name("Éloïse") == "Éloïse" and Viewers.clean_name("สวัสดี") == "สวัสดี", "écritures légitimes")
	var v := Viewers.new(1)
	v.bind(_battle())
	check(v.request("ana", "\u200B\u3164") == Viewers.Result.ENLISTED and v.name_of(v.index_of("ana")) == "ana", "nom vide : login")
	check(v.request("\u200B", "x") == Viewers.Result.INVALID, "login vide refusé")


func _fingerprint(with_viewers: bool) -> int:
	var c := new_run(7)
	var v := Viewers.new(9)
	if with_viewers:
		v.bind(c.sim)
		_crowd(v, 200)
	c.start_wave()
	var input := BattleInput.new()
	for k in 450:
		c.step(input)
		if with_viewers:
			for e: Array in c.sim.events:
				if int(e[0]) == BattleSim.Ev.DEATH:
					v.on_death(e[1])
			if k % 10 == 0:
				v.request("t%d" % k, "")
				v.leave("v%d" % k)
			if k % 150 == 0:
				v.on_wave_end()
	var s := c.sim
	return hash([s.tick, s.rng.state, s.alive, s.hp, s.x, s.y, s.kills, s.rank, s.king])


func test_simulation_is_untouched() -> void:
	check(_fingerprint(false) == _fingerprint(true), "même partie avec et sans spectateurs")
