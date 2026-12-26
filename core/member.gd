class_name Member
extends Combatant
## One party character. Position comes from the zone they stand in.

## Orders are dictionaries:
##   {type="attack", target=Creature}   {type="defend"}
##   {type="power", id=String, at=Vector2}   {type="power", id=String, ally=Member}
##   {type="zone", zone=String}
var order: Dictionary = {type = "attack", target = null}
var zone: String
var start_zone: String
var energy: float
var max_energy: float
var powers: Array
## Smells like dinner: a constant draw for enemies that rush.
var scented: bool
## Turn state for the current round.
var gone := false
var forfeited := false


func _init(stats: Dictionary, data: GameData) -> void:
	load_stats(stats, data)
	start_zone = stats.zone
	max_energy = stats.energy
	powers = stats.powers
	scented = stats.get("scented", false)
	reset()


## Unhurt, rested and back in the zone where they started.
func reset() -> void:
	hp = max_hp
	energy = max_energy
	zone = start_zone
