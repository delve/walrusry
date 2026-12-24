class_name Party
extends RefCounted
## The party walks as if it were one person: only a small footprint touches
## walls. Members stand in five zones around it, and squeeze up near walls.
## Enemies are kept out of the full radius.

const ZONES: Array[String] = ["front", "left", "right", "rear", "center"]
const EYE_HEIGHT := 1.6
const BODY_HEIGHT := 1.75

var members: Array[Member] = []
var pos: Vector2
var facing: float
var radius: float
var footprint: float
var terrain: Terrain
## How far the party can be heard in the open right now.
var noise := 0.0
## Seconds left of effects on the whole party.
var deafened := 0.0
var revealing := 0.0


func pass_time(seconds: float) -> void:
	deafened = maxf(0.0, deafened - seconds)
	revealing = maxf(0.0, revealing - seconds)


func living() -> Array[Member]:
	return members.filter(func(m: Member) -> bool: return m.is_up())


func in_zone(zone: String) -> Array[Member]:
	return members.filter(func(m: Member) -> bool: return m.zone == zone)


func living_in_zone(zone: String) -> Array[Member]:
	return in_zone(zone).filter(func(m: Member) -> bool: return m.is_up())


## The trait with this effect of the first standing member who has it, or an
## empty dictionary.
func trait_with(effect: String) -> Dictionary:
	for m in living():
		var found := m.trait_with(effect)
		if not found.is_empty():
			return found
	return {}


## Zones next to each other. The center touches all of them.
static func are_neighbours(a: String, b: String) -> bool:
	if a == b or a == "center" or b == "center":
		return true
	return (a in ["front", "rear"]) != (b in ["front", "rear"])


func zone_pos(zone: String) -> Vector2:
	return terrain.stop_at_walls(pos, _open_zone_pos(zone), 0.25)


func _open_zone_pos(zone: String) -> Vector2:
	var forward := Angles.to_dir(facing)
	var right := Angles.to_right(facing)
	match zone:
		"front": return pos + forward
		"rear": return pos - forward
		"left": return pos - right
		"right": return pos + right
	return pos


func zone_eye(zone: String) -> Vector3:
	var p := zone_pos(zone)
	return Vector3(p.x, EYE_HEIGHT, p.y)


## Fixed standing place of a member, for drawing only.
func member_pos(m: Member) -> Vector2:
	var mates := in_zone(m.zone)
	var offset := (mates.find(m) - (mates.size() - 1) * 0.5) * 0.7
	var along := Angles.to_right(facing)
	if m.zone == "left" or m.zone == "right":
		along = Angles.to_dir(facing)
	return terrain.stop_at_walls(pos, _open_zone_pos(m.zone) + along * offset, 0.25)


func zone_facing(point: Vector2) -> String:
	var angle := Angles.relative(facing, point - pos)
	if absf(angle) <= PI / 4:
		return "front"
	if absf(angle) >= PI * 3 / 4:
		return "rear"
	return "right" if angle > 0 else "left"


## How many ranks of standing members lie between a zone and a point outside:
## 0 for the zone nearest it, 1 for its neighbours and the center, 2 for the
## far side. Empty ranks don't count, so losing the front exposes the middle.
func rank_toward(zone: String, point: Vector2) -> int:
	var near := zone_facing(point)
	var opposite: String = {front = "rear", rear = "front", left = "right", right = "left"}[near]
	var ranks: Array[Array] = [[near], [], [opposite]]
	for z in ZONES:
		if z != near and z != opposite:
			ranks[1].append(z)
	var rank := 0
	for group in ranks:
		if zone in group:
			return rank
		if group.any(func(z: String) -> bool: return not living_in_zone(z).is_empty()):
			rank += 1
	return rank
