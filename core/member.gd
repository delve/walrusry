class_name Member
extends Combatant
## One party character in the field. Position comes from the zone they stand
## in, and all numbers come from the character sheet.

## Orders are dictionaries:
##   {type="attack", target=Creature}   {type="defend"}
##   {type="power", id=String, at=Vector2, wide=bool}   {type="power", id=String, ally=Member}
##   {type="power", id=String, target=Creature}   {type="zone", zone=String}
var order: Dictionary = {type = "attack", target = null}
var character: Character
var zone: String
var energy: float
var max_energy: float
var powers: Array[String]
## Turn state for the current round.
var gone := false
var forfeited := false
## Whether it has already taken a hit for someone else this round.
var sheltered := false
## Overwatch: the creatures already in view, which don't set it off.
var watching := false
var watched: Array[Creature] = []
## How much each skill has improved by use in this fight.
var practised: Dictionary = {}

var _data: GameData


func _init(p_character: Character, data: GameData) -> void:
	character = p_character
	_data = data
	zone = character.zone
	refresh()
	hp = max_hp
	energy = max_energy


## Reads the character sheet again after it has changed.
func refresh() -> void:
	name = character.name
	var gained := character.max_health() - max_hp
	max_hp = character.max_health()
	if is_up():
		hp = clampf(hp + gained, 1.0, max_hp)
	energy = clampf(energy + character.max_energy() - max_energy, 0.0, character.max_energy())
	max_energy = character.max_energy()
	speed = character.speed()
	accuracy = character.accuracy()
	defence = character.defence(true)
	armour = character.armour()
	weapon = _data.weapons[character.weapon]
	weapon_range = _data.ranges[weapon.range]
	damage_bonus = 0 if is_ranged() else character.melee_bonus()
	powers = character.powers()


func defence_against(attacker: Combatant) -> float:
	return character.defence(attacker.is_ranged())


## The trait with this effect while the member is standing, or an empty
## dictionary.
func trait_with(effect: String) -> Dictionary:
	return character.trait_with(effect) if is_up() else {}


func stop_watching() -> void:
	watching = false
	watched.clear()
