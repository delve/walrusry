class_name Combatant
extends RefCounted
## What party members and creatures have in common.

var name: String
var hp: float
var max_hp: float
var speed: float
var accuracy: float
var defence: float
var armour: float
var damage_bonus := 0
var weapon: Dictionary
var weapon_range: float
var initiative := 0.0
var defending := false


func load_stats(stats: Dictionary, data: GameData) -> void:
	name = stats.name
	max_hp = stats.hp
	hp = max_hp
	speed = stats.speed
	accuracy = stats.accuracy
	defence = stats.defence
	armour = stats.armour
	weapon = data.weapons[stats.weapon]
	weapon_range = data.ranges[weapon.range]


func defence_against(_attacker: Combatant) -> float:
	return defence


func is_up() -> bool:
	return hp > 0.0


func is_ranged() -> bool:
	return weapon.range == "thrown" or weapon.range == "long"
