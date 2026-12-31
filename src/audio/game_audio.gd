## Bruitages et tambours. Lit les événements de la simulation ; nombre de voix limité, volume selon la distance au roi.
class_name GameAudio
extends Node

const VOICES := 20
const FADE := 1.6
const Ev := BattleSim.Ev
const MUSIC_DB := {"camp": -7.0, "battle": -8.0, "boss": -7.0, "over": -7.0}
const MOODS := {"title": "camp", "camp": "camp", "battle": "battle", "boss": "boss", "over": "over"}
## nom : [volume dB, intervalle minimal s, variation de hauteur, priorité]
const SOUNDS := {
	"hit": [-15.0, 0.055, 0.14, 0], "hit_king": [-7.0, 0.05, 0.08, 2], "hit_heavy": [-6.0, 0.08, 0.06, 2],
	"block": [-16.0, 0.06, 0.16, 0], "block_king": [-7.0, 0.08, 0.06, 2], "arrow_block": [-17.0, 0.045, 0.2, 0], "shield_break": [-10.0, 0.1, 0.1, 1],
	"death": [-14.0, 0.07, 0.16, 0], "ally_death": [-11.0, 0.10, 0.10, 1], "king_death": [-4.0, 0.5, 0.0, 3], "new_king": [-6.0, 0.5, 0.0, 3],
	"swing": [-13.0, 0.05, 0.08, 1], "swing_heavy": [-9.0, 0.1, 0.06, 1], "disc": [-10.0, 0.1, 0.05, 1], "bow": [-9.0, 0.08, 0.05, 1],
	"dash": [-10.0, 0.1, 0.05, 1], "parry": [-3.0, 0.08, 0.03, 3],
	"posture": [-8.0, 0.15, 0.03, 2], "line": [-9.0, 0.15, 0.03, 2], "volley": [-5.0, 0.2, 0.03, 2], "arrows": [-10.0, 0.35, 0.08, 1], "land": [-19.0, 0.05, 0.22, 0],
	"warcry": [-3.0, 0.3, 0.02, 3], "denied": [-10.0, 0.15, 0.0, 2],
	"thunder": [-5.0, 0.12, 0.08, 3], "fire": [-7.0, 0.1, 0.08, 2], "slam": [-4.0, 0.08, 0.05, 3], "boom": [-13.0, 0.09, 0.12, 1],
	"boss": [-3.0, 0.5, 0.0, 3], "charge": [-7.0, 0.3, 0.06, 2], "boss_death": [-3.0, 0.5, 0.0, 3],
	"build": [-8.0, 0.2, 0.08, 2], "collapse": [-6.0, 0.2, 0.06, 2], "leap": [-14.0, 0.12, 0.12, 0],
	"drop": [-9.0, 0.15, 0.04, 2], "pickup": [-7.0, 0.1, 0.04, 2],
	"ui": [-14.0, 0.03, 0.03, 3], "buy": [-8.0, 0.05, 0.04, 3], "unlock": [-6.0, 0.3, 0.0, 3], "boon": [-6.0, 0.3, 0.0, 3],
	"wave_start": [-4.0, 0.5, 0.0, 3], "wave_won": [-5.0, 0.5, 0.0, 3], "defeat": [-4.0, 0.5, 0.0, 3],
}

var _streams := {}
var _last := {}
var _voices: Array[AudioStreamPlayer] = []
var _rank: Array[int] = []
var _music := {}
var _mood := ""
var _music_volume := 0.7
var _sfx_volume := 0.8
var _sfx_bus := &"Sfx"
var _music_bus := &"Music"
var _arrows_seen := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bus(_sfx_bus)
	_bus(_music_bus)
	if AudioServer.get_bus_effect_count(0) == 0:
		var limit := AudioEffectHardLimiter.new()
		limit.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, limit)
	for name: String in SOUNDS:
		var path := "res://assets/sfx/%s.wav" % name
		if ResourceLoader.exists(path):
			_streams[name] = load(path)
	for _i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = _sfx_bus
		add_child(p)
		_voices.append(p)
		_rank.append(0)
	for name: String in MUSIC_DB:
		var path := "res://assets/sfx/music_%s.wav" % name
		if not ResourceLoader.exists(path):
			continue
		var stream: AudioStreamWAV = load(path)
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = int(round(stream.get_length() * stream.mix_rate))
		var p := AudioStreamPlayer.new()
		p.stream = stream
		p.bus = _music_bus
		p.volume_db = -60.0
		add_child(p)
		_music[name] = p
	set_volumes(_music_volume, _sfx_volume)
	if _mood != "":
		var m := _mood
		_mood = ""
		set_mood(m)


static func _bus(name: StringName) -> void:
	if AudioServer.get_bus_index(name) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, name)


## 0 à 1 chacun.
func set_volumes(music: float, sfx: float) -> void:
	_music_volume = clampf(music, 0.0, 1.0)
	_sfx_volume = clampf(sfx, 0.0, 1.0)
	for pair: Array in [[_music_bus, _music_volume], [_sfx_bus, _sfx_volume]]:
		var b := AudioServer.get_bus_index(pair[0])
		if b >= 0:
			AudioServer.set_bus_volume_db(b, linear_to_db(maxf(pair[1], 0.001)))
			AudioServer.set_bus_mute(b, pair[1] <= 0.001)


func set_mood(mood: String) -> void:
	if mood == _mood:
		return
	_mood = mood
	var p: AudioStreamPlayer = _music.get(MOODS.get(mood, ""))
	if p != null and not p.playing:
		p.play()


func _process(dt: float) -> void:
	var on: String = MOODS.get(_mood, "")
	for name: String in _music:
		var p: AudioStreamPlayer = _music[name]
		if not p.playing:
			continue
		var goal: float = MUSIC_DB[name] if name == on else -60.0
		# Montée rapide, descente plus douce : jamais de trou entre deux ambiances.
		p.volume_db = move_toward(p.volume_db, goal, dt * (90.0 if goal > p.volume_db else 45.0) / FADE)
		if p.volume_db <= -59.0 and name != on:
			p.stop()


func play(name: String) -> void:
	_play(name, 0.0)


func _play(name: String, db: float) -> void:
	if not _streams.has(name) or _sfx_volume <= 0.001:
		return
	var cfg: Array = SOUNDS[name]
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(name, -10.0)) < cfg[1]:
		return
	# Une voix libre, sinon la moins importante ; un son mineur ne coupe jamais personne.
	var at := -1
	for i in VOICES:
		if not _voices[i].playing:
			at = i
			break
	if at < 0:
		if cfg[3] == 0:
			return
		var low: int = cfg[3]
		for i in VOICES:
			if _rank[i] < low:
				low = _rank[i]
				at = i
		if at < 0:
			return
	_last[name] = now
	_rank[at] = cfg[3]
	var p := _voices[at]
	p.stream = _streams[name]
	p.volume_db = cfg[0] + db
	p.pitch_scale = 1.0 + randf_range(-cfg[2], cfg[2])
	p.play()


## Atténuation avec la distance au roi, en dB.
func _far(sim: BattleSim, ax: float) -> float:
	return -minf(absf(ax - sim.x[sim.king]) * 0.5, 14.0)


func on_events(events: Array, sim: BattleSim) -> void:
	# Un seul son par genre et par pas, au plus proche du roi : la mêlée reste lisible.
	var near := {}
	for e: Array in events:
		match e[0]:
			Ev.HIT:
				if e[4]:
					var heavy: bool = sim.weapon == "club" or (int(e[1]) >= BattleSim.FOE and sim.radius_of(e[1]) >= 0.8)
					_note(near, "hit_heavy" if heavy else "hit_king", 0.0)
				else:
					_note(near, "hit", _far(sim, sim.x[e[1]]))
			Ev.BLOCK:
				if e[1] == sim.king:
					_note(near, "block_king", 0.0)
				else:
					_note(near, "arrow_block" if sim.posture == "tortoise" else "block", _far(sim, sim.x[e[1]]))
			Ev.DEATH:
				if e[6]:
					_note(near, "king_death", 0.0)
				elif e[2] < 0:
					_note(near, "ally_death", _far(sim, e[3]) * 0.5)
				elif sim.enemy_defs[e[2]].get("ai", "") == "boss":
					_note(near, "boss_death", 0.0)
				else:
					_note(near, "death", _far(sim, e[3]))
			Ev.SHIELD_BREAK:
				_note(near, "shield_break", _far(sim, sim.x[e[1]]))
			Ev.SWING:
				_note(near, {"club": "swing_heavy", "disc": "disc", "bow": "bow"}.get(e[2], "swing"), 0.0)
			Ev.DASH:
				_note(near, "dash", 0.0)
			Ev.PARRY:
				_note(near, "parry", 0.0)
			Ev.NEW_KING:
				_note(near, "new_king", 0.0)
			Ev.POSTURE:
				_note(near, "posture", 0.0)
			Ev.LINE:
				_note(near, "line", 0.0)
			Ev.JAVELINS:
				_note(near, "volley", 0.0)
			Ev.WARCRY:
				_note(near, "warcry", 0.0)
			Ev.DENIED:
				_note(near, "denied", 0.0)
			Ev.SHOT_LAND:
				_note(near, "land", _far(sim, e[1]) * 0.5)
			Ev.BLAST:
				match e[4]:
					"zeus", "lightning":
						_note(near, "thunder", _far(sim, e[1]) * 0.4)
					"fire":
						_note(near, "fire", _far(sim, e[1]) * 0.4)
					"javelin", "sweep":
						_note(near, "boom", _far(sim, e[1]))
					_:
						_note(near, "slam", 0.0)
			Ev.SPAWN_BOSS:
				_note(near, "boss", 0.0)
			Ev.BOSS_CHARGE:
				_note(near, "charge", _far(sim, sim.x[e[1]]) * 0.4)
			Ev.WALL_START, Ev.BUILT:
				_note(near, "build", 0.0)
			Ev.BUILD_LOST:
				_note(near, "collapse" if e[3] != "oil" else "fire", _far(sim, e[1]) * 0.4)
			Ev.OIL:
				_note(near, "fire", 0.0)
			Ev.DROP:
				_note(near, "drop", _far(sim, e[1]) * 0.4)
			Ev.PICKUP:
				_note(near, "pickup", 0.0)
			Ev.LEAP:
				_note(near, "leap", _far(sim, sim.x[e[1]]))
	# Décochage : la simulation n'émet pas d'événement, on compte les traits en vol.
	if sim.shot_n >= _arrows_seen + 2 and not near.has("volley"):
		_note(near, "arrows", -2.0)
	_arrows_seen = sim.shot_n
	for name: String in near:
		_play(name, near[name])


static func _note(near: Dictionary, name: String, db: float) -> void:
	near[name] = maxf(near.get(name, -80.0), db)
