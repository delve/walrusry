class_name Character
extends RefCounted
## A character sheet: origin, class, attributes, skills and experience. It
## lasts from fight to fight, while Member holds the state of the moment.

var name: String
var origin: String
var job: String
var weapon: String
var zone: String
var level := 1
var xp := 0
## Points still to spend.
var attribute_points := 0
var skill_points := 0

var _data: GameData
var _numbers: Dictionary
## Attributes before the origin changes them.
var _attributes: Dictionary = {}
## What has been added to each skill's starting value.
var _training: Dictionary = {}


func _init(data: GameData, sheet: Dictionary) -> void:
	_data = data
	_numbers = data.progression
	name = sheet.name
	origin = sheet.origin
	job = sheet["class"]
	weapon = sheet.weapon
	zone = sheet.zone
	_clear_points()
	var attributes: Dictionary = sheet.get("attributes", {})
	for id: String in attributes:
		_attributes[id] = int(attributes[id])
		attribute_points -= _attributes[id] - int(_numbers.attribute_base)
	var trained: Dictionary = sheet.get("skills", {})
	for id: String in trained:
		_training[id] = int(trained[id])
		skill_points -= _training[id]


func _clear_points() -> void:
	attribute_points = int(_numbers.attribute_points) + (level - 1) * int(_numbers.level_attribute_points)
	skill_points = int(_numbers.skill_points) + (level - 1) * int(_numbers.level_skill_points)
	for id: String in _numbers.attributes:
		_attributes[id] = int(_numbers.attribute_base)
	for id: String in _data.skills:
		_training[id] = 0


## Changing origin or class starts the sheet over, with points spent to suit.
func remake(p_origin: String, p_job: String) -> void:
	origin = p_origin
	job = p_job
	_clear_points()
	spend_the_rest()


## For new characters only.
func start_at_level(new_level: int) -> void:
	xp = int(_numbers.level_xp[new_level - 1])
	_reach_level(new_level)
	spend_the_rest()


# --- Attributes and skills ---------------------------------------------------


func attribute(id: String) -> int:
	return _attributes[id] + int(_data.origins[origin].attributes.get(id, 0))


func skill(id: String) -> int:
	var start: int = _numbers.class_skill_start if is_class_skill(id) else _numbers.other_skill_start
	return mini(skill_cap(id), start + _training[id])


func skill_cap(id: String) -> int:
	if is_class_skill(id):
		return int(_numbers.class_skill_cap)
	return int(trait_with("adaptable").get("cap", _numbers.other_skill_cap))


func is_class_skill(id: String) -> bool:
	return id in _data.classes[job].skills


func can_change_attribute(id: String, by: int) -> bool:
	if by > 0:
		return attribute_points >= by \
				and attribute(id) + by <= int(_numbers.attribute_highest) + level - 1
	return _attributes[id] + by >= int(_numbers.attribute_lowest) and attribute(id) + by >= 1


func change_attribute(id: String, by: int) -> void:
	if can_change_attribute(id, by):
		_attributes[id] += by
		attribute_points -= by


func can_change_skill(id: String, by: int) -> bool:
	if by > 0:
		return skill_points >= by and skill(id) + by <= skill_cap(id)
	return _training[id] + by >= 0


func change_skill(id: String, by: int) -> void:
	if can_change_skill(id, by):
		_training[id] += by
		skill_points -= by


## Improves a skill by using it, for free. Returns whether it could.
func practise(id: String) -> bool:
	if skill(id) >= skill_cap(id):
		return false
	_training[id] += 1
	return true


## Spends what is left the way the class usually does.
func spend_the_rest() -> void:
	var growth: Dictionary = _data.classes[job].growth
	var turn := 0
	while attribute_points > 0:
		var options: Array = growth.attributes.filter(
				func(id: String) -> bool: return can_change_attribute(id, 1))
		if options.is_empty():
			options = _attributes.keys().filter(func(id: String) -> bool: return can_change_attribute(id, 1))
		if options.is_empty():
			break
		change_attribute(options[turn % options.size()], 1)
		turn += 1
	var favoured: Array = [_data.weapons[weapon].range] + growth.skills
	while skill_points > 0:
		var options := favoured.filter(func(id: String) -> bool: return can_change_skill(id, 1))
		if options.is_empty():
			options = _data.skills.keys().filter(func(id: String) -> bool: return can_change_skill(id, 1))
		if options.is_empty():
			break
		options.sort_custom(func(a: String, b: String) -> bool: return skill(a) < skill(b))
		change_skill(options[0], 1)


# --- Traits, powers and combat numbers ---------------------------------------


## The origin or class trait with this effect, or an empty dictionary.
func trait_with(effect: String) -> Dictionary:
	for from: Dictionary in [_data.origins[origin], _data.classes[job]]:
		if from["trait"].effect == effect:
			return from["trait"]
	return {}


## Skills unlock powers for anyone. Techniques belong to a class and a level.
func powers() -> Array[String]:
	var known: Array[String] = []
	for id: String in _data.powers:
		var power: Dictionary = _data.powers[id]
		if power.has("skill") and skill(power.skill) >= int(power.needs):
			known.append(id)
	for technique: Dictionary in _data.classes[job].techniques:
		if level >= int(technique.level):
			known.append(technique.id)
	return known


func max_health() -> int:
	return int(_data.classes[job].health) + attribute("toughness") * int(_numbers.health_per_toughness) \
			+ (level - 1) * int(_numbers.level_health)


func max_energy() -> int:
	return attribute("focus") * int(_numbers.energy_per_focus)


func speed() -> int:
	return int(_numbers.speed_base) + attribute("agility")


func accuracy() -> float:
	return attribute("aim") + skill(_data.weapons[weapon].range) * float(_numbers.accuracy_per_skill)


## Guard only helps against attackers that are close.
func defence(against_ranged: bool) -> float:
	var trained := skill("evasion") if against_ranged else maxi(skill("evasion"), skill("guard"))
	return attribute("agility") + trained * float(_numbers.defence_per_skill)


func armour() -> int:
	return int(_data.classes[job].armour)


## Extra damage from Might, for close and reach weapons.
func melee_bonus() -> int:
	return maxi(0, floori((attribute("might") - int(_numbers.attribute_base)) / float(_numbers.might_per_damage)))


## Multiplies what a power does. Techniques don't depend on a skill.
func power_strength(power: Dictionary) -> float:
	return 1.0 + skill(power.skill) * float(_numbers.power_per_skill) if power.has("skill") else 1.0


# --- Experience --------------------------------------------------------------


func top_level() -> int:
	return _numbers.level_xp.size()


## Experience needed for the next level, or 0 at the top.
func next_level_xp() -> int:
	return int(_numbers.level_xp[level]) if level < top_level() else 0


## Moves up as far as the experience allows. Returns whether it did.
func level_up() -> bool:
	var reached := level
	while reached < top_level() and xp >= int(_numbers.level_xp[reached]):
		reached += 1
	if reached == level:
		return false
	_reach_level(reached)
	return true


func _reach_level(new_level: int) -> void:
	attribute_points += (new_level - level) * int(_numbers.level_attribute_points)
	skill_points += (new_level - level) * int(_numbers.level_skill_points)
	level = new_level
