class_name Creature
extends Combatant

enum State { IDLE, AWARE, RETURNING }

var kind: String
var behaviour: String
var group: String
var pos: Vector2
var facing: float
var radius: float
var height: float
var move: float
var sight: float
var color: Color
var pursuit: Dictionary
var state := State.IDLE
var home: Vector2
var home_facing: float
var patrol: Array[Vector2] = []
var patrol_index := 0
var last_known: Vector2
var rounds_lost := 0
## Real-time hunting only: seconds to the next decision, and since losing track.
var think_time := 0.0
var lost_time := 0.0
var path: Array[Vector2] = []


func _init(p_kind: String, placement: Dictionary, p_group: String, data: GameData) -> void:
	var stats: Dictionary = data.creatures[p_kind]
	load_stats(stats, data)
	kind = p_kind
	group = p_group
	behaviour = stats.behaviour
	radius = stats.radius
	height = stats.height
	move = stats.move
	sight = stats.sight
	color = Color(stats.color)
	pursuit = stats.pursuit
	pos = Vector2(placement.pos[0], placement.pos[1])
	facing = deg_to_rad(placement.facing_degrees)
	home = pos
	home_facing = facing
	for p: Array in placement.get("patrol", []):
		patrol.append(Vector2(p[0], p[1]))


func eye() -> Vector3:
	return Vector3(pos.x, height * 0.9, pos.y)
