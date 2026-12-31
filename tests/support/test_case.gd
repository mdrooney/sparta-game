## Base des tests : chaque méthode test_* est lancée ; le code de sortie est le nombre d'échecs.
class_name TestCase
extends SceneTree

const DT := BattleSim.DT

var failures := 0
var checks := 0
var data := GameData.load_files()


func _initialize() -> void:
	for m in get_method_list():
		if String(m.name).begins_with("test_"):
			var before := failures
			await call(m.name)
			print("%s %s" % ["  ok  " if failures == before else "ECHEC ", m.name])
	print("%s : %d vérifications, %d échec(s)" % [get_script().resource_path.get_file(), checks, failures])
	quit(mini(failures, 100))


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("    ECHEC : ", what)


func near(value: float, expected: float, tolerance: float, what: String) -> void:
	check(absf(value - expected) <= tolerance, "%s : %f au lieu de %f (± %f)" % [what, value, expected, tolerance])


func new_run(seed_ := 1, weapon := "spear") -> Campaign:
	return Campaign.new(data, Profile.load_from(data, ""), seed_, weapon)


func steps(s: BattleSim, input: BattleInput, n: int) -> void:
	for _i in n:
		s.step(input)
		input.clear_edges()


func type_of(s: BattleSim, id: String) -> int:
	return s.enemy_ids.find(id)


func kill(s: BattleSim, i: int) -> void:
	s.king_grace = 0.0
	s.aegis_time = 0.0
	s.king_block = false
	s.king_dash = 0.0
	s.shield[i] = 0.0
	s.hurt(i, 1e6, s.x[i] + 1.0, s.y[i], -1)


func has_event(s: BattleSim, kind: BattleSim.Ev) -> bool:
	for e: Array in s.events:
		if int(e[0]) == kind:
			return true
	return false
