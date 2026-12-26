class_name Room
extends RefCounted
## One separate place: its own floor, walls and creatures. Only the room the
## party is in is played, so nothing in a room can reach another one.

const WALL_HEIGHT := 4.0

## A pad on the floor that takes the party to another room.
class Teleporter:
	const RADIUS := 1.0
	## How far in front of the pad the party comes out.
	const ARRIVAL_DISTANCE := 3.0

	var pos: Vector2
	## The way the party faces when it comes out here.
	var facing: float
	## The name of the room it leads to.
	var to: String

	func arrival() -> Vector2:
		return pos + Angles.to_dir(facing) * ARRIVAL_DISTANCE


var name: String
var hint: String
var terrain: Terrain
var creatures: Array[Creature] = []
var teleporters: Array[Teleporter] = []


func _init(room: Dictionary, data: GameData) -> void:
	name = room.name
	hint = room.get("hint", "")
	var size := Vector2(room.size[0], room.size[1])
	terrain = Terrain.new(size, room.boxes)
	# Walls all round, just outside the floor.
	for wall: Rect2 in [Rect2(-1, -1, size.x + 2, 1), Rect2(-1, size.y, size.x + 2, 1),
			Rect2(-1, 0, 1, size.y), Rect2(size.x, 0, 1, size.y)]:
		terrain.add_box(AABB(Vector3(wall.position.x, 0, wall.position.y),
				Vector3(wall.size.x, WALL_HEIGHT, wall.size.y)))
	for placement: Dictionary in room.creatures:
		creatures.append(Creature.new(placement.kind, placement, name, data))
	for pad: Dictionary in room.get("teleporters", []):
		var teleporter := Teleporter.new()
		teleporter.pos = Vector2(pad.pos[0], pad.pos[1])
		teleporter.facing = deg_to_rad(pad.facing_degrees)
		teleporter.to = pad.to
		teleporters.append(teleporter)


## Had creatures, and all of them are down.
func is_clear() -> bool:
	return not creatures.is_empty() and not creatures.any(func(c: Creature) -> bool: return c.is_up())


func teleporter_at(place: Vector2) -> Teleporter:
	for teleporter in teleporters:
		if teleporter.pos.distance_to(place) <= Teleporter.RADIUS:
			return teleporter
	return null


## The teleporter that leads back to a room, or else the first one.
func way_from(other: Room) -> Teleporter:
	for teleporter in teleporters:
		if other != null and teleporter.to == other.name:
			return teleporter
	return teleporters[0]
