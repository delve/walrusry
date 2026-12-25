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
## Shows the distance from home over its head, to help with testing.
var show_leash: bool
## How far it can be heard while hunting. Quiet creatures make no sound at all.
var noise: float
var quiet: bool
var invisible: bool
## Multiplies how far away it hears the party.
var hearing: float
var ability: Dictionary
## Machines smell nothing, so scents and lures don't draw them.
var living: bool
var ability_wait := 0
var state := State.IDLE
var home: Vector2
var home_facing: float
var patrol: Array[Vector2] = []
var patrol_index := 0
var last_known: Vector2
## Which way the party was going when it was lost.
var trail_heading := Vector2.ZERO
## The last group sighting this creature has been told about.
var trail_stamp := 0
## Rounds spent running to where the party was last sensed. Searching, and with
## it the patience to go on, only starts there.
var chase_rounds := 0
var at_trail_end := false
var rounds_lost := 0
## Real-time hunting only: seconds to the next decision, and since losing track.
var think_time := 0.0
var lost_time := 0.0
var moving := false
## Seconds since the party last saw or heard it.
var seen_ago := Senses.NEVER
var heard_ago := Senses.NEVER
var path: Array[Vector2] = []
## Set by Targeting: what pulls it, whom it attacks, the challenges that count on
## its next turn and the stamp of the newest draw it has weighed up.
var draw: Targeting.Draw
var target: Member
var challenges: Array[Targeting.Draw] = []
var newest_draw := 0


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
	show_leash = stats.get("show_leash", false)
	noise = stats.noise
	quiet = stats.get("quiet", false)
	invisible = stats.get("invisible", false)
	hearing = stats.get("hearing", 1.0)
	ability = stats.get("ability", {})
	living = stats.get("living", true)
	pos = Vector2(placement.pos[0], placement.pos[1])
	facing = deg_to_rad(placement.facing_degrees)
	home = pos
	home_facing = facing
	for p: Array in placement.get("patrol", []):
		patrol.append(Vector2(p[0], p[1]))


## As it was at the start, rested and unaware of the party.
func back_to_post() -> void:
	state = State.IDLE
	hp = max_hp
	pos = home
	facing = home_facing
	path.clear()
	patrol_index = 0
	trail_stamp = 0
	rounds_lost = 0
	moving = false
	seen_ago = Senses.NEVER
	heard_ago = Senses.NEVER


## Half as loud when it isn't hunting.
func loudness() -> float:
	return noise if state == State.AWARE else noise * 0.5


## Practice targets never notice anything.
func is_dummy() -> bool:
	return behaviour == "still"


func eye() -> Vector3:
	return Vector3(pos.x, height * 0.9, pos.y)
