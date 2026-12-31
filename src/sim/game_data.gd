## Règles et contenus chargés depuis data/. Aucune valeur d'équilibrage ailleurs.
class_name GameData
extends RefCounted

var bal: Dictionary
var content: Dictionary


static func load_files() -> GameData:
	var d := GameData.new()
	d.bal = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json"))
	d.content = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	return d


func copy() -> GameData:
	var d := GameData.new()
	d.bal = bal.duplicate(true)
	d.content = content.duplicate(true)
	return d
