class_name Senses
extends RefCounted
## Who can see and hear whom. The party is always one person at its middle.
## Anything that changes how visible or how loud someone is belongs here.

const NEVER := 1.0e6

var party: Party
var terrain: Terrain
var rules: Dictionary


func _init(p_party: Party, p_terrain: Terrain, p_rules: Dictionary) -> void:
	party = p_party
	terrain = p_terrain
	rules = p_rules


# --- Creatures sensing the party ---------------------------------------------


func creature_senses_party(c: Creature) -> bool:
	return creature_hears_party(c) or creature_sees_party(c)


func creature_sees_party(c: Creature) -> bool:
	var to := party.pos - c.pos
	# Creatures already hunting look all around, and farther.
	var hunting := c.state == Creature.State.AWARE
	if to.length() > c.sight * (float(rules.hunting_sight) if hunting else 1.0):
		return false
	if not hunting and absf(Angles.relative(c.facing, to)) > deg_to_rad(60):
		return false
	return terrain.visible_points(c.eye(), party.pos, Party.BODY_HEIGHT) > 0


func creature_hears_party(c: Creature) -> bool:
	return _carries(party.noise * c.hearing, c)


# --- The party sensing creatures ---------------------------------------------


## In the party's view: ahead, not hidden, with a clear line to it.
func party_sees(c: Creature) -> bool:
	var angle := absf(Angles.relative(party.facing, c.pos - party.pos))
	return angle <= deg_to_rad(rules.party_view_degrees) / 2 and not is_hidden(c) and has_clear_line(c)


func party_hears(c: Creature) -> bool:
	if not c.moving or is_silent(c):
		return false
	return _carries(maxf(c.loudness(), _keen_distance() if c.quiet else 0.0), c)


## Invisible creatures can't be seen by anyone unless something reveals them.
func is_hidden(c: Creature) -> bool:
	return c.invisible and party.revealing <= 0.0


## To a deafened party every creature is silent.
func is_silent(c: Creature) -> bool:
	return (c.quiet and not is_noticed_by_keen_ears(c)) or party.deafened > 0.0


## Keen ears notice even quiet creatures, and even ones that stand still.
func is_noticed_by_keen_ears(c: Creature) -> bool:
	return party.deafened <= 0.0 and c.pos.distance_to(party.pos) <= _keen_distance()


func _keen_distance() -> float:
	return party.trait_with("keen_ears").get("distance", 0.0)


## A clear line from the middle of the party, in any direction.
func has_clear_line(c: Creature) -> bool:
	return terrain.visible_points(party.zone_eye("center"), c.pos, c.height) > 0


## Whether any standing member has a creature in view, in any direction. This
## decides what is drawn and what can be attacked.
func anyone_sees(c: Creature) -> bool:
	if is_hidden(c):
		return false
	for zone in Party.ZONES:
		if not party.living_in_zone(zone).is_empty() \
				and terrain.visible_points(party.zone_eye(zone), c.pos, c.height) > 0:
			return true
	return false


# --- Sound -------------------------------------------------------------------


## Whether a sound that carries this far in the open passes between the party
## and a creature. Works both ways.
func _carries(distance: float, c: Creature) -> bool:
	return sound_reaches(distance, party.zone_eye("center"), c)


func sound_reaches(distance: float, from: Vector3, c: Creature) -> bool:
	var gap := c.pos.distance_to(Vector2(from.x, from.z))
	if gap > distance:
		return false
	if gap <= distance * float(rules.wall_muffling):
		return true
	return terrain.line_clear(c.eye(), from)
