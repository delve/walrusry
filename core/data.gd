class_name GameData
extends RefCounted
## Loads the JSON files in res://data. Everything genre-specific lives there.

var rules: Dictionary
var ranges: Dictionary
var weapons: Dictionary
var powers: Dictionary
var creatures: Dictionary
var party: Array
var arena: Dictionary


func _init() -> void:
	rules = _load("rules")
	ranges = _load("ranges")
	weapons = _load("weapons")
	powers = _load("powers")
	creatures = _load("creatures")
	party = _load("party")
	arena = _load("arena")


func _load(file: String) -> Variant:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file))
	assert(parsed != null, "Could not read data/%s.json" % file)
	return parsed
