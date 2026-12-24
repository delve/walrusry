class_name GameData
extends RefCounted
## Loads the JSON files in res://data. Everything genre-specific lives there.

var rules: Dictionary
var ranges: Dictionary
var weapons: Dictionary
var powers: Dictionary
var creatures: Dictionary
var origins: Dictionary
var classes: Dictionary
var skills: Dictionary
var progression: Dictionary
## Ready-made parties by id: {name, text, members}.
var parties: Dictionary
var arena: Dictionary


func _init() -> void:
	rules = _load("rules")
	ranges = _load("ranges")
	weapons = _load("weapons")
	powers = _load("powers")
	creatures = _load("creatures")
	origins = _load("origins")
	classes = _load("classes")
	skills = _load("skills")
	progression = _load("progression")
	parties = _load("parties")
	arena = _load("arena")


## Fresh characters of a ready-made party. Points for levels above the first
## are spent for them.
func make_party(id: String, level := 1) -> Array[Character]:
	var characters: Array[Character] = []
	for sheet: Dictionary in parties[id].members:
		var c := Character.new(self, sheet)
		c.start_at_level(level)
		characters.append(c)
	return characters


func _load(file: String) -> Variant:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file))
	assert(parsed != null, "Could not read data/%s.json" % file)
	return parsed
