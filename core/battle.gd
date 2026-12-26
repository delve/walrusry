class_name Battle
extends RefCounted
## The whole simulation: exploring, orders, turns and creature behaviour.
## It never touches the scene tree, so tests can run it without a window.

signal logged(text: String)
## kind is "hit", "miss", "shot", "blast", "cone", "line", "heal", "notice",
## "shriek" or "reveal".
signal effect(kind: String, info: Dictionary)
## The party came out of a teleporter, so everything around it is different.
signal entered_room

enum Mode {
	EXPLORE,  ## Real time.
	ORDERS,  ## Clock stopped, waiting for orders.
	RESOLVE,  ## Turns are playing out.
	STEER,  ## The party's own turn: the player walks it, untimed.
	LOST,
}

const WALK_SPEED := 4.0
const RUN_SPEED := 8.0
const TURN_SPEED := 2.4
const CREATURE_WALK := 3.0
const CREATURE_RUN := 9.0
const ACTION_PAUSE := 0.45
const THINK_SECONDS := 0.4

var data: GameData
var rules: Dictionary
## The room the party is in, with its walls and creatures.
var room: Room
var terrain: Terrain
var creatures: Array[Creature] = []
var rooms: Array[Room] = []
var senses: Senses
var targeting: Targeting
var party := Party.new()
var mode := Mode.EXPLORE
var round_number := 0
## Rounds follow each other without stopping for orders.
var rolling := false
## How many characters give up their turn so that the party can move.
var movers := 0
var moved := 0.0
var interrupt_wanted := false
var interrupt_used := false
## True while ORDERS was reached by an interrupt instead of a new round.
var interrupting := false
## True while ambushers take their free turns before the first round.
var ambushed := false
## Full rounds in a row in which every enemy left in the fight was going home.
var calm_rounds := 0
var _calm_start := false
## Turns still to come: Member, Creature or Party objects.
var queue: Array = []
var rng := RandomNumberGenerator.new()

var _round_members: Array[Member] = []
var _waiting: Array[Member] = []
## What each group knows about where the party went: {pos, heading, stamp}.
var _trails: Dictionary = {}
var _busy := 0.0
var _acting: Creature
var _allowance := 0.0
var _player_started := false
var _standing_on: Room.Teleporter


func _init(p_data: GameData, p_seed := 0) -> void:
	data = p_data
	rules = data.rules.duplicate(true)
	if p_seed == 0:
		rng.randomize()
	else:
		rng.seed = p_seed
	party.radius = rules.party_radius
	party.footprint = rules.party_footprint
	for stats: Dictionary in data.party:
		party.members.append(Member.new(stats, data))
	senses = Senses.new(party, terrain, rules)
	targeting = Targeting.new(party, rules, rng, _can_strike)
	_build_rooms()
	var start: Dictionary = data.arena.start
	_go_to(find_room(start.room), Vector2(start.pos[0], start.pos[1]), deg_to_rad(start.facing_degrees))


# --- Rooms -------------------------------------------------------------------


func find_room(room_name: String) -> Room:
	for other in rooms:
		if other.name == room_name:
			return other
	return null


func _build_rooms() -> void:
	rooms.clear()
	for stats: Dictionary in data.arena.rooms:
		rooms.append(Room.new(stats, data))


## Takes the party to a room, out of the teleporter that leads back to where it
## was. Going back to the room where the game starts resets everything.
func enter_room(room_name: String) -> void:
	if room_name == data.arena.start.room:
		_reset()
	var next := find_room(room_name)
	var way_in := next.way_from(room)
	_go_to(next, way_in.arrival(), way_in.facing)
	entered_room.emit()


## Every room and the party are as they were at the start.
func _reset() -> void:
	_build_rooms()
	rolling = false
	party.deafened = 0.0
	party.revealing = 0.0
	for m in party.members:
		m.reset()


## From here on only this room is played.
func _go_to(next: Room, place: Vector2, facing: float) -> void:
	_trails.clear()
	targeting.lures.clear()
	for m in party.members:
		m.order = {type = "attack", target = null}
	room = next
	terrain = room.terrain
	creatures = room.creatures
	party.terrain = terrain
	senses.terrain = terrain
	party.pos = place
	party.facing = facing
	party.noise = rules.noise.still
	_standing_on = room.teleporter_at(place)


## A teleporter works when the party steps onto it, not while it stands there.
func _use_teleporters() -> void:
	var under := room.teleporter_at(party.pos)
	if under != null and under != _standing_on:
		enter_room(under.to)
	else:
		_standing_on = under


func in_combat() -> bool:
	return mode in [Mode.ORDERS, Mode.RESOLVE, Mode.STEER]


func living_creatures() -> Array[Creature]:
	return creatures.filter(func(c: Creature) -> bool: return c.is_up())


func tick(delta: float) -> void:
	match mode:
		Mode.EXPLORE:
			_tick_explore(delta)
		Mode.RESOLVE:
			_tick_resolve(delta)


# --- Player commands ---------------------------------------------------------


func start_combat() -> void:
	if mode == Mode.EXPLORE:
		_player_started = true
		_enter_combat()


func can_order(m: Member) -> bool:
	return m.is_up() and not m.gone and in_combat()


func set_order(m: Member, order: Dictionary) -> void:
	m.order = order


## Closes the orders phase and lets turns play out.
func confirm_orders() -> void:
	if mode != Mode.ORDERS:
		return
	if interrupting:
		interrupting = false
	else:
		_build_queue()
	mode = Mode.RESOLVE


## The interrupt opens once enough of the party has had its turn.
func can_interrupt() -> bool:
	if mode != Mode.RESOLVE or rolling or interrupt_used or interrupt_wanted:
		return false
	var gone := _round_members.filter(func(m: Member) -> bool: return m.gone).size()
	return gone >= ceili(_round_members.size() * float(rules.interrupt_after)) \
			and _round_members.any(_still_to_act)


func interrupt() -> void:
	if can_interrupt():
		interrupt_wanted = true


func set_rolling(on: bool) -> void:
	rolling = on
	if on and mode == Mode.STEER:
		end_party_move()


func set_movers(count: int) -> void:
	if mode == Mode.ORDERS and not interrupting:
		movers = clampi(count, 0, party.living().size())
		_apply_forfeits(movers)


func move_budget(count := movers) -> float:
	var total := maxi(1, party.living().size())
	return float(rules.full_move) * count / total


## Whether steering works right now: exploring, the party's own turn, or live
## in rolling combat.
func can_steer() -> bool:
	return mode == Mode.EXPLORE or mode == Mode.STEER \
			or (mode == Mode.RESOLVE and rolling and not ambushed)


## Walks and turns the party. direction is x = right, y = forward.
## Returns the distance covered.
func steer(direction: Vector2, turn: float, run: bool, delta: float) -> float:
	var live := mode == Mode.RESOLVE and rolling and not ambushed
	if not can_steer():
		return 0.0
	party.facing = wrapf(party.facing + turn * TURN_SPEED * delta, -PI, PI)
	var distance := (RUN_SPEED if run else WALK_SPEED) * delta
	if direction == Vector2.ZERO:
		if mode == Mode.EXPLORE:
			party.noise = rules.noise.still
		return 0.0
	if mode == Mode.STEER:
		distance = minf(distance, move_budget() - moved)
	elif live:
		distance = minf(distance, _live_budget() - moved)
	if distance <= 0.0001:
		return 0.0
	var dir := direction.limit_length()
	var step := (Angles.to_right(party.facing) * dir.x + Angles.to_dir(party.facing) * dir.y) * distance
	var before := party.pos
	_walk_party(step)
	var covered := minf(before.distance_to(party.pos), distance)
	party.noise = maxf(party.noise if in_combat() else 0.0, rules.noise.run if run else rules.noise.walk)
	if in_combat():
		moved += covered
		if live:
			_apply_forfeits(_movers_needed(moved))
		if covered > 0.0:
			_notice_all()
	return covered


## Ends the party's turn. Characters whose turns weren't needed for the
## distance actually covered get them back if they are still to come.
func end_party_move() -> void:
	if mode != Mode.STEER:
		return
	_apply_forfeits(_movers_needed(moved))
	mode = Mode.RESOLVE


# --- Reach, cover and odds ---------------------------------------------------


## Everything that decides an attack by a member on a creature.
## Returns {ok, reason, chance, visible, distance}.
func assess_attack(m: Member, c: Creature) -> Dictionary:
	var gap := _gap(c)
	var reach := _effective_distance(m.zone, c.pos, gap, m.is_ranged())
	var visible := terrain.visible_points(party.zone_eye(m.zone), c.pos, c.height)
	var result := {ok = false, reason = "", chance = 0.0, visible = visible, distance = gap}
	if not c.is_up():
		result.reason = "Already down"
	elif reach > m.weapon_range:
		result.reason = "Out of reach"
	elif visible == 0:
		result.reason = "No clear line"
	elif senses.is_hidden(c):
		result.reason = "Can't see it"
	else:
		result.ok = true
		var behind := Angles.to_dir(c.facing).dot((party.pos - c.pos).normalized()) < -0.5
		result.chance = _chance(m, c, visible, rules.behind_bonus if behind else 0.0)
	return result


func assess_strike(c: Creature, m: Member) -> Dictionary:
	var reach := _effective_distance(m.zone, c.pos, _gap(c), c.is_ranged())
	var visible := terrain.visible_points(c.eye(), party.zone_pos(m.zone), Party.BODY_HEIGHT)
	var ok := m.is_up() and visible > 0 and reach <= c.weapon_range
	return {ok = ok, visible = visible, chance = _chance(c, m, visible, 0.0)}


## Who an area power would touch: {ok, reason, creatures, members}, each entry
## a dictionary of the target and how many body points are exposed.
func assess_area(m: Member, id: String, at: Vector2) -> Dictionary:
	var power: Dictionary = data.powers[id]
	var from := party.zone_pos(m.zone)
	var eye := party.zone_eye(m.zone)
	var result := {ok = true, reason = "", creatures = [], members = []}
	if m.energy < power.cost:
		result.ok = false
		result.reason = "Not enough energy"
	var origin := eye
	if power.shape == "blast":
		origin = Vector3(at.x, 0.8, at.y)
		if from.distance_to(at) > power.range:
			result.ok = false
			result.reason = "Out of range"
		elif not terrain.line_clear(eye, origin):
			result.ok = false
			result.reason = "No clear line"
	for c in living_creatures():
		if _in_area(power, from, at, c.pos, c.radius):
			var seen := terrain.visible_points(origin, c.pos, c.height)
			if seen > 0:
				result.creatures.append({target = c, visible = seen})
	# Only blasts can touch the party.
	if power.shape != "blast":
		return result
	for zone in Party.ZONES:
		var place := party.zone_pos(zone)
		if _in_area(power, from, at, place, 0.0):
			var seen := terrain.visible_points(origin, place, Party.BODY_HEIGHT)
			if seen > 0:
				for ally in party.living_in_zone(zone):
					result.members.append({target = ally, visible = seen})
	return result


func _in_area(power: Dictionary, from: Vector2, at: Vector2, point: Vector2, body: float) -> bool:
	if power.shape == "blast":
		return point.distance_to(at) <= power.radius + body
	var aim := (at - from).normalized()
	var to := point - from
	if power.shape == "cone":
		return to.length() <= power.range + body \
				and absf(aim.angle_to(to)) <= deg_to_rad(power.angle) / 2
	var along := to.dot(aim)
	return along > 0 and along <= power.range + body and absf(to.cross(aim)) <= power.width / 2 + body


func _gap(c: Creature) -> float:
	return maxf(0.0, party.pos.distance_to(c.pos) - party.radius - c.radius)


## Range is measured by zone: every place in a zone is equally far from a target.
func _effective_distance(zone: String, point: Vector2, gap: float, ranged: bool) -> float:
	var rank := party.rank_toward(zone, point)
	if rank >= 2 and not ranged:
		return INF
	return gap + rank * float(rules.zone_step)


func _chance(attacker: Combatant, target: Combatant, visible: int, bonus: float) -> float:
	var chance := float(rules.base_hit) + attacker.accuracy - target.defence + bonus
	chance -= (3 - visible) * float(rules.cover_hit_penalty)
	if target.defending:
		chance -= rules.defend_bonus
	return clampf(chance, rules.min_hit, rules.max_hit)


func _can_strike(c: Creature, m: Member) -> bool:
	return assess_strike(c, m).ok


# --- Exploring ---------------------------------------------------------------


func _tick_explore(delta: float) -> void:
	for m in party.members:
		m.hp = minf(m.max_hp, m.hp + m.max_hp * float(rules.party_recovery_per_second) * delta)
		m.energy = minf(m.max_energy, m.energy + m.max_energy * float(rules.party_recovery_per_second) * delta)
	party.pass_time(delta)
	_use_teleporters()
	for c in living_creatures():
		c.moving = false
		_wander(c, delta)
	_notice_all()
	_look_for_contact(delta)


## Combat starts when the party sees a hunter, or when one it can't see gets
## close enough in the open to strike. Undetected hunters start it with an ambush.
func _look_for_contact(delta: float) -> void:
	var contact := false
	var ambush := false
	for c in living_creatures():
		c.seen_ago += delta
		c.heard_ago = 0.0 if senses.party_hears(c) else c.heard_ago + delta
		var hunting := c.state == Creature.State.AWARE
		if not hunting and not senses.is_silent(c):
			continue
		var distance := c.pos.distance_to(party.pos)
		var sees := senses.party_sees(c)
		if hunting and sees:
			contact = true
			# A silent creature that turns up right in front of the party.
			if senses.is_silent(c) and c.seen_ago > float(rules.party_memory_seconds) \
					and distance <= float(rules.discovery_distance):
				ambush = true
		elif hunting:
			var reach: float = rules.ambush_distance_ranged if c.is_ranged() else rules.ambush_distance
			if distance <= reach and senses.has_clear_line(c):
				contact = true
				if senses.is_silent(c) or c.heard_ago > float(rules.party_memory_seconds):
					ambush = true
		if sees:
			c.seen_ago = 0.0
	if contact:
		_enter_combat(ambush)


## Follows the party in real time, by the same rules as a turn in combat.
func _hunt(c: Creature, delta: float) -> void:
	c.lost_time += delta
	c.think_time -= delta
	if c.think_time <= 0.0:
		c.think_time = THINK_SECONDS
		var searched: bool = c.lost_time >= rules.hunt_seconds_per_search_round
		_track(c, searched)
		if searched or c.rounds_lost == 0:
			c.lost_time = 0.0
		if c.state != Creature.State.AWARE:
			return
		targeting.update(c)
		if c.path.is_empty() or c.rounds_lost == 0:
			_plan_move(c)
	_advance(c, float(rules.hunt_speed) * delta)


func _wander(c: Creature, delta: float) -> void:
	if c.state == Creature.State.AWARE:
		_hunt(c, delta)
		return
	if c.state == Creature.State.RETURNING:
		c.hp = minf(c.max_hp, c.hp + c.max_hp * float(rules.give_up_regen_per_second) * delta)
		_walk_home(c, CREATURE_WALK * 1.6 * delta)
		return
	c.hp = minf(c.max_hp, c.hp + c.max_hp * float(rules.give_up_regen_per_second) * delta)
	if not c.patrol.is_empty():
		if c.path.is_empty():
			if c.pos.distance_to(c.patrol[c.patrol_index]) < 1.0:
				c.patrol_index = (c.patrol_index + 1) % c.patrol.size()
			c.path = terrain.find_path(c.pos, c.patrol[c.patrol_index], c.radius)
		_advance(c, CREATURE_WALK * 0.6 * delta)


func _walk_home(c: Creature, distance: float) -> void:
	if c.pos.distance_to(c.home) < 1.0:
		c.state = Creature.State.IDLE
		c.facing = c.home_facing
		c.path.clear()
		return
	if c.path.is_empty():
		c.path = terrain.find_path(c.pos, c.home, c.radius, _crowd(c))
	_advance(c, distance)


# --- Noticing ----------------------------------------------------------------


func _notice_all() -> void:
	for c in living_creatures():
		if c.state == Creature.State.IDLE and not c.is_dummy() and senses.creature_senses_party(c):
			_alert(c)
		elif c.state == Creature.State.AWARE and senses.creature_senses_party(c):
			_record_sighting(c)


## The creature hunts the party and calls the rest of its group nearby. A cry
## for help also brings back those who had given up.
func _alert(c: Creature, attacked := false) -> void:
	_make_aware(c)
	for other in living_creatures():
		var free := other.state == Creature.State.IDLE \
				or (attacked and other.state == Creature.State.RETURNING)
		if other.group == c.group and free and other.pos.distance_to(c.pos) <= rules.alert_radius:
			_make_aware(other)


func _record_sighting(c: Creature) -> void:
	var old: Dictionary = _trails.get(c.group, {pos = party.pos, heading = Vector2.ZERO, stamp = 0})
	var moved_by: Vector2 = party.pos - old.pos
	# Ignore jitter, so the heading is where the party was really going.
	if old.stamp > 0 and moved_by.length() < 0.5:
		return
	_trails[c.group] = {pos = party.pos, heading = moved_by.normalized(), stamp = old.stamp + 1}


## A group hunts together: while one of them senses the party, all of them know
## where it is.
func _group_senses_party(c: Creature) -> bool:
	return _hunters_with(c).any(senses.creature_senses_party)


func _make_aware(c: Creature) -> void:
	if c.is_dummy():
		return
	var news := c.state != Creature.State.AWARE
	calm_rounds = 0
	_calm_start = false
	c.state = Creature.State.AWARE
	c.last_known = party.pos
	_restart_chase(c)
	c.think_time = 0.0
	c.lost_time = 0.0
	c.path.clear()
	if news:
		effect.emit("notice", {creature = c})
		if _can_shriek(c):
			_shriek(c)


func _can_shriek(c: Creature) -> bool:
	return c.ability.get("type", "") == "shriek" and c.ability_wait <= 0 and party.deafened <= 0.0 \
			and c.pos.distance_to(party.pos) <= float(c.ability.range)


## Deafens the party, through walls too, and wakes the rest of the group.
func _shriek(c: Creature) -> void:
	c.ability_wait = int(c.ability.wait_rounds)
	party.deafened = c.ability.seconds
	logged.emit("A shriek leaves your ears ringing. You can't hear anything.")
	effect.emit("shriek", {at = c.pos})
	for other in living_creatures():
		if other.group == c.group and other.state == Creature.State.IDLE:
			_make_aware(other)


func _any_hunting() -> bool:
	return living_creatures().any(func(c: Creature) -> bool: return c.state == Creature.State.AWARE)


# --- Rounds ------------------------------------------------------------------


func _enter_combat(ambush := false) -> void:
	round_number = 0
	calm_rounds = 0
	if ambush:
		_begin_ambush()
	else:
		logged.emit("Combat begins.")
		_begin_round()


## The fastest hunters each take a free turn before anyone in the party.
func _begin_ambush() -> void:
	logged.emit("Ambush!")
	ambushed = true
	_round_members.clear()
	_waiting.clear()
	for m in party.members:
		m.gone = true
	queue = ambushers()
	mode = Mode.RESOLVE


func ambushers() -> Array:
	var hunters: Array = living_creatures().filter(
			func(c: Creature) -> bool: return c.state == Creature.State.AWARE)
	for c: Creature in hunters:
		c.initiative = c.speed + rng.randf() * 0.5
	hunters.sort_custom(func(a: Creature, b: Creature) -> bool: return a.initiative > b.initiative)
	var share := ceili(hunters.size() * float(rules.ambush_share))
	return hunters.slice(0, maxi(share, int(rules.ambush_minimum)))


func _begin_round() -> void:
	round_number += 1
	ambushed = false
	_calm_start = is_calm()
	party.pass_time(rules.seconds_per_round)
	moved = 0.0
	movers = 0
	interrupt_used = false
	interrupt_wanted = false
	interrupting = false
	party.noise = rules.noise.still
	targeting.begin_round()
	_waiting.clear()
	queue.clear()
	_round_members = party.living()
	for m in _round_members:
		m.gone = false
		m.forfeited = false
		m.initiative = _roll_initiative(m)
	for c in living_creatures():
		c.initiative = _roll_initiative(c)
		c.ability_wait -= 1
		targeting.update(c)
	if rolling:
		_build_queue()
		mode = Mode.RESOLVE
	else:
		mode = Mode.ORDERS


func _roll_initiative(who: Combatant) -> float:
	# The fraction only breaks ties.
	return who.speed + rng.randi_range(1, int(rules.initiative_die)) + rng.randf() * 0.5


func party_initiative() -> float:
	var total := 0.0
	var living := party.living()
	for m in living:
		total += m.initiative
	return total / maxi(1, living.size())


## Everyone who acts this round, fastest first. No character acts before the
## party has moved: those faster than the party's move come right after it.
func turn_order() -> Array:
	var entries: Array = []
	var move_turn := party_initiative() if movers > 0 else INF
	for m in party.living():
		var turn := m.initiative
		if turn >= move_turn:
			# Still in order among themselves, but all just behind the move.
			turn = move_turn - 0.001 + (turn - move_turn) * 0.00001
		entries.append([turn, m])
	for c in living_creatures():
		if c.state != Creature.State.IDLE:
			entries.append([c.initiative, c])
	if movers > 0:
		entries.append([move_turn, party])
	entries.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return entries.map(func(e: Array) -> Object: return e[1])


func _build_queue() -> void:
	queue = turn_order()


func _still_to_act(m: Member) -> bool:
	return m.is_up() and not m.gone and not m.forfeited


## The slowest characters who haven't acted yet give up their turns.
func _apply_forfeits(count: int) -> void:
	var pending := party.living().filter(func(m: Member) -> bool: return not m.gone)
	pending.sort_custom(func(a: Member, b: Member) -> bool: return a.initiative < b.initiative)
	# Turns already passed over stay given up.
	count -= party.living().filter(func(m: Member) -> bool: return m.gone and m.forfeited).size()
	for i in pending.size():
		pending[i].forfeited = i < count


func _movers_needed(distance: float) -> int:
	return ceili(distance / float(rules.full_move) * party.living().size() - 0.001)


## In rolling combat the party can only spend turns nobody has taken yet.
func _live_budget() -> float:
	var free := party.living().filter(
			func(m: Member) -> bool: return m.forfeited or not m.gone).size()
	return move_budget(free)


func _tick_resolve(delta: float) -> void:
	if _busy > 0.0:
		_busy -= delta
		return
	if _acting != null:
		_continue_creature(delta)
		return
	if party.living().is_empty():
		mode = Mode.LOST
		logged.emit("The party is down.")
		return
	if room.is_clear():
		_end_combat()
		return
	for m in _waiting:
		if not m.is_up():
			_waiting.erase(m)
			return
		if _try_attack(m):
			_waiting.erase(m)
			return
	if queue.is_empty():
		_end_round()
		return
	var next: Object = queue[0]
	if next is Member and interrupt_wanted and _still_to_act(next):
		interrupt_wanted = false
		interrupt_used = true
		interrupting = true
		mode = Mode.ORDERS
		return
	queue.pop_front()
	if next is Party:
		if not rolling:
			mode = Mode.STEER
	elif next is Member:
		_member_turn(next)
	elif next is Creature:
		_creature_turn(next)


func _end_round() -> void:
	for m in _waiting:
		m.defending = true
	_waiting.clear()
	_notice_all()
	if _is_over():
		_end_combat()
		return
	_player_started = false
	_begin_round()


func _end_combat() -> void:
	logged.emit("The room is clear." if room.is_clear() else "Nothing is hunting you. Combat ends.")
	_waiting.clear()
	queue.clear()
	_player_started = false
	_calm_start = false
	mode = Mode.EXPLORE
	_standing_on = room.teleporter_at(party.pos)
	targeting.lures.clear()
	for m in party.members:
		m.defending = false
		m.gone = false
		m.forfeited = false
		m.hp = maxf(m.hp, 1.0)
		if m.order.type != "attack":
			m.order = {type = "attack", target = null}


## Combat ends when no enemy is left in it, or once all of them have been going
## home for a few full rounds.
func _is_over() -> bool:
	if _any_hunting():
		calm_rounds = 0
		return false
	if not _any_returning():
		return not _player_started
	calm_rounds = calm_rounds + 1 if _calm_start else 0
	return calm_rounds >= int(rules.calm_rounds)


func _any_returning() -> bool:
	return living_creatures().any(func(c: Creature) -> bool: return c.state == Creature.State.RETURNING)


## Whether everyone still in the fight is on the way home.
func is_calm() -> bool:
	return in_combat() and not _any_hunting() and _any_returning()


# --- Party turns -------------------------------------------------------------


func _member_turn(m: Member) -> void:
	m.gone = true
	if not m.is_up() or m.forfeited:
		return
	m.defending = false
	match m.order.type:
		"defend":
			m.defending = true
			logged.emit("%s defends." % m.name)
			_busy = ACTION_PAUSE * 0.4
		"zone":
			_change_zone(m, m.order.zone)
			m.order = {type = "attack", target = null}
			_busy = ACTION_PAUSE * 0.4
		"power":
			_use_power(m)
		_:
			if not _try_attack(m):
				_waiting.append(m)


func _try_attack(m: Member) -> bool:
	var target: Creature = m.order.get("target")
	if target == null or not target.is_up() or not assess_attack(m, target).ok:
		# A chosen target is waited for while it lives. Otherwise take the best shot.
		if target != null and target.is_up():
			return false
		target = best_target(m)
	if target == null:
		return false
	var odds := assess_attack(m, target)
	party.noise = maxf(party.noise, rules.noise.fight)
	_swing(m, target, odds.chance, party.member_pos(m), target.pos)
	if target.is_up():
		_alert(target, true)
	_notice_all()
	return true


## The hunting creature this member is most likely to hit.
func best_target(m: Member) -> Creature:
	var best: Creature = null
	var best_chance := 0.0
	for c in living_creatures():
		if c.state == Creature.State.IDLE:
			continue
		var odds := assess_attack(m, c)
		if odds.ok and odds.chance > best_chance:
			best_chance = odds.chance
			best = c
	return best


func zone_has_room(zone: String) -> bool:
	return party.in_zone(zone).size() < int(rules.zone_capacity)


func _change_zone(m: Member, zone: String) -> void:
	if zone == m.zone:
		return
	if zone_has_room(zone):
		m.zone = zone
		logged.emit("%s moves to the %s." % [m.name, zone])
		return
	# A full zone means a swap, which costs the other character's turn too.
	for other in party.in_zone(zone):
		if _still_to_act(other) or not other.is_up():
			other.zone = m.zone
			other.gone = true
			queue.erase(other)
			m.zone = zone
			logged.emit("%s swaps places with %s." % [m.name, other.name])
			return
	logged.emit("%s finds no room in the %s." % [m.name, zone])


## Free rearranging while nothing is happening.
func rearrange(m: Member, zone: String) -> void:
	if mode != Mode.EXPLORE or zone == m.zone:
		return
	if not zone_has_room(zone):
		party.in_zone(zone)[0].zone = m.zone
	m.zone = zone


## Healing and revealing also work while exploring, at once.
func use_while_exploring(m: Member, order: Dictionary) -> void:
	if mode == Mode.EXPLORE and m.is_up():
		m.order = order
		_use_power(m)
		_busy = 0.0


func _use_power(m: Member) -> void:
	var order := m.order
	m.order = {type = "attack", target = null}
	var power: Dictionary = data.powers[order.id]
	if m.energy < power.cost:
		logged.emit("%s is out of energy." % m.name)
		return
	if power.shape == "reveal":
		m.energy -= power.cost
		party.revealing = power.seconds
		logged.emit("%s uses %s. Nothing can hide from the party." % [m.name, power.name])
		effect.emit("reveal", {at = party.pos})
		_busy = ACTION_PAUSE
		return
	if power.shape == "heal":
		var ally: Member = order.ally
		m.energy -= power.cost
		var amount := _roll(power.heal)
		ally.hp = minf(ally.max_hp, ally.hp + amount)
		logged.emit("%s patches up %s for %d." % [m.name, ally.name, amount])
		effect.emit("heal", {at = party.member_pos(ally), amount = amount})
		_busy = ACTION_PAUSE
		return
	var area := assess_area(m, order.id, order.at)
	if not area.ok:
		logged.emit("%s can't use %s: %s." % [m.name, power.name, area.reason.to_lower()])
		return
	m.energy -= power.cost
	party.noise = maxf(party.noise, rules.noise.fight)
	logged.emit("%s uses %s." % [m.name, power.name])
	effect.emit(power.shape, {from = party.zone_pos(m.zone), at = order.at, power = power})
	for hit: Dictionary in area.creatures:
		_area_damage(power, hit, 1.0)
		if hit.target.is_up():
			_alert(hit.target, true)
	if float(rules.friendly_fire) > 0.0:
		for hit: Dictionary in area.members:
			_area_damage(power, hit, rules.friendly_fire)
	_notice_all()
	_busy = ACTION_PAUSE * 1.6


func _area_damage(power: Dictionary, hit: Dictionary, strength: float) -> void:
	var target: Combatant = hit.target
	var exposed := 1.0 - (3 - int(hit.visible)) * float(rules.cover_damage_penalty)
	var amount := maxf(1.0, roundf((_roll(power.damage) - target.armour) * exposed * strength))
	var at: Vector2 = target.pos if target is Creature else party.member_pos(target)
	_hurt(target, amount, at)


# --- Creature turns ----------------------------------------------------------


func _creature_turn(c: Creature) -> void:
	if not c.is_up() or c.state == Creature.State.IDLE:
		return
	c.defending = false
	if c.state == Creature.State.AWARE:
		_track(c)
	targeting.update(c)
	if c.state == Creature.State.AWARE and _can_shriek(c):
		_shriek(c)
		targeting.end_turn(c)
		_busy = ACTION_PAUSE * 1.6
		return
	if c.state == Creature.State.RETURNING:
		c.hp = minf(c.max_hp, c.hp + c.max_hp * float(rules.give_up_regen_per_turn))
		if c.path.is_empty():
			c.path = terrain.find_path(c.pos, c.home, c.radius, _crowd(c))
	elif c.rounds_lost == 0 and _is_in_place(c):
		# Once in reach it stays and fights, flankers included.
		c.path.clear()
	else:
		_plan_move(c)
	_acting = c
	_allowance = c.move


## Whether it can stay where it is this turn.
func _is_in_place(c: Creature) -> bool:
	if c.draw == null:
		return c.target != null
	if c.draw.member != null:
		return c.target == c.draw.member
	return c.pos.distance_to(_place_at_lure(c)) < c.radius


## Updates what a hunting creature knows, and whether it gives up. searched is
## true when another round of looking without finding the party has passed.
func _track(c: Creature, searched := true) -> void:
	var trail: Dictionary = _trails.get(c.group, {})
	if _group_senses_party(c):
		_alert(c)
		_record_sighting(c)
		c.last_known = party.pos
		_restart_chase(c)
	elif not trail.is_empty() and trail.stamp != c.trail_stamp:
		c.last_known = trail.pos
		c.trail_heading = trail.heading
		c.trail_stamp = trail.stamp
		_restart_chase(c)
		c.rounds_lost = 1
	elif searched and not c.at_trail_end and not c.pursuit.get("tracks", false) \
			and c.chase_rounds < int(rules.longest_chase) and c.pos.distance_to(c.last_known) > 3.0:
		c.chase_rounds += 1
		c.rounds_lost = 1
	elif searched or c.rounds_lost == 0:
		c.rounds_lost += 1
		c.at_trail_end = c.at_trail_end or searched
	if c.pursuit.get("never_gives_up", false):
		c.last_known = party.pos
		return
	if c.pursuit.get("tracks", false):
		c.last_known = party.pos
	if _group_is_leashed(c):
		for other in _hunters_with(c):
			_give_up(other)
	elif c.rounds_lost > int(c.pursuit.get("search_rounds", 0)):
		_give_up(c)


func _restart_chase(c: Creature) -> void:
	c.rounds_lost = 0
	c.chase_rounds = 0
	c.at_trail_end = false


func _give_up(c: Creature) -> void:
	c.state = Creature.State.RETURNING
	c.path.clear()
	targeting.forget(c)
	if in_combat() or senses.party_sees(c):
		logged.emit("%s gives up the chase." % display_name(c))


## Everyone in this creature's group who is hunting, itself included.
func _hunters_with(c: Creature) -> Array[Creature]:
	return living_creatures().filter(func(other: Creature) -> bool:
		return other.group == c.group and other.state == Creature.State.AWARE)


## Leashed creatures turn back together: only when all of the group's hunters
## are too far from home and none of them is up against the party.
func _group_is_leashed(c: Creature) -> bool:
	return _hunters_with(c).all(func(other: Creature) -> bool:
		return other.pursuit.has("leash") \
				and other.pos.distance_to(other.home) > float(other.pursuit.leash) \
				and _gap(other) > float(rules.engaged_distance))


func _plan_move(c: Creature) -> void:
	var goal := c.last_known
	if c.rounds_lost == 0:
		if c.draw != null and c.draw.member == null:
			goal = _place_at_lure(c)
			# It attacks whoever is closest once it gets there.
			c.target = null
		elif c.behaviour == "shoot":
			goal = _shooting_place(c)
		else:
			goal = _place_beside_party(c)
	elif c.pos.distance_to(goal) < 2.5 + c.radius:
		# At the end of the trail: search on from here.
		goal = _search_place(c)
		c.last_known = goal
	c.path = terrain.find_path(c.pos, goal, c.radius, _crowd(c))


## Somewhere to look next: on the way the party was going if possible, and
## preferably a place this creature can't see from where it stands.
func _search_place(c: Creature) -> Vector2:
	var best := c.last_known
	var best_score := -INF
	var from := Vector3(c.last_known.x, 1.0, c.last_known.y)
	for i in 24:
		var dir := Vector2.from_angle(TAU * i / 24)
		for distance: float in [4.0, 8.0]:
			var place := c.last_known + dir * distance
			if terrain.hits_circle(place, c.radius) or not terrain.line_clear(from, Vector3(place.x, 1.0, place.y)):
				continue
			var score := dir.dot(c.trail_heading) * 2.0 + distance * 0.1 + rng.randf() * 0.5
			if terrain.visible_points(c.eye(), place, Party.BODY_HEIGHT) == 0:
				score += 1.5
			if score > best_score:
				best_score = score
				best = place
	if best_score > -INF:
		c.trail_heading = (best - c.last_known).normalized()
	return best


## The free place closest to the lure, so that enemies crowd around it.
func _place_at_lure(c: Creature) -> Vector2:
	var spot := c.draw.spot
	var from := Vector3(spot.x, 1.0, spot.y)
	for ring in 13:
		var best := Vector2.INF
		for i in 1 if ring == 0 else 24:
			var place := spot + Vector2.from_angle(TAU * i / 24) * ring * 0.5
			if not _creature_blocked(c, place, false) \
					and terrain.line_clear(from, Vector3(place.x, 1.0, place.y)) \
					and c.pos.distance_to(place) < c.pos.distance_to(best):
				best = place
		if best != Vector2.INF:
			return best
	return c.pos


func _place_beside_party(c: Creature) -> Vector2:
	var best := party.pos
	var best_score := INF
	var reach := party.radius + c.radius + 0.3
	for i in 24:
		var dir := Vector2.from_angle(TAU * i / 24)
		var place := party.pos + dir * reach
		if _creature_blocked(c, place, false):
			continue
		var score := c.pos.distance_to(place)
		if c.behaviour == "flank":
			# Worth a long way round to reach an unguarded side.
			score += (PI - absf(Angles.relative(party.facing, dir))) * 8.0
		if c.draw != null:
			# Go round to the zone of whoever draws it, or where that zone is exposed.
			score += party.rank_toward(c.draw.member.zone, place) * 100.0
		if score < best_score:
			best_score = score
			best = place
	return best


func _shooting_place(c: Creature) -> Vector2:
	var best := party.pos
	var best_score := -INF
	var aim := party.pos if c.draw == null else targeting.place_of(c.draw)
	for i in 32:
		var place := c.pos + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.0, c.move)
		if _creature_blocked(c, place, false):
			continue
		var distance := place.distance_to(party.pos)
		var from := Vector3(place.x, c.height * 0.9, place.y)
		var score := -absf(distance - 11.0)
		if terrain.visible_points(from, aim, Party.BODY_HEIGHT) > 0:
			score += 50.0
		if score > best_score:
			best_score = score
			best = place
	return best if best_score > 0.0 else party.pos


func _continue_creature(delta: float) -> void:
	var c := _acting
	if c.is_up() and _allowance > 0.0 and not c.path.is_empty():
		var step := minf(CREATURE_RUN * delta, _allowance)
		_allowance -= step
		_advance(c, step)
		return
	_acting = null
	c.path.clear()
	if not c.is_up():
		return
	if c.state == Creature.State.RETURNING:
		if c.pos.distance_to(c.home) < 1.0:
			c.state = Creature.State.IDLE
			c.facing = c.home_facing
		return
	if c.rounds_lost > 0 and senses.creature_senses_party(c):
		c.last_known = party.pos
		_restart_chase(c)
		targeting.update(c)
	if c.rounds_lost == 0:
		c.facing = Angles.from_dir(party.pos - c.pos)
		var victim := targeting.pick_target(c)
		if victim != null:
			_swing(c, victim, assess_strike(c, victim).chance, c.pos, party.member_pos(victim))
	targeting.end_turn(c)


# --- Movement of bodies ------------------------------------------------------


func _crowd(c: Creature) -> Array:
	var bodies: Array = [{pos = party.pos, radius = party.radius}]
	for other in living_creatures():
		if other != c:
			bodies.append({pos = other.pos, radius = other.radius})
	return bodies


func _advance(c: Creature, distance: float) -> void:
	while distance > 0.0 and not c.path.is_empty():
		var to := c.path[0] - c.pos
		if to.length() < 0.05:
			c.path.pop_front()
			continue
		var step := minf(minf(0.15, distance), to.length())
		distance -= step
		var dir := to.normalized()
		var free := false
		for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
			var next := c.pos + dir.rotated(turn) * step
			if not _creature_blocked(c, next, true):
				c.pos = next
				c.moving = true
				c.facing = Angles.from_dir(dir)
				free = true
				break
		if not free:
			c.path.clear()


## With leaving set, bodies that already touch may still move apart.
func _creature_blocked(c: Creature, place: Vector2, leaving: bool) -> bool:
	if terrain.hits_circle(place, c.radius):
		return true
	if _touches(c.pos, place, party.pos, c.radius + party.radius, leaving):
		return true
	for other in living_creatures():
		if other != c and _touches(c.pos, place, other.pos, c.radius + other.radius, leaving):
			return true
	return false


## Walks in small steps, sliding around whatever is in the way.
func _walk_party(step: Vector2) -> void:
	var parts := ceili(step.length() / 0.15)
	for i in parts:
		var place := terrain.push_out(party.pos + step / parts, party.footprint)
		for c in living_creatures():
			var reach := party.radius + c.radius
			if _touches(party.pos, place, c.pos, reach, true):
				place = c.pos + (place - c.pos).normalized() * (reach + 0.0005)
		if _party_blocked(place):
			return
		party.pos = place


func _party_blocked(place: Vector2) -> bool:
	if terrain.hits_circle(place, party.footprint):
		return true
	return living_creatures().any(func(c: Creature) -> bool:
		return _touches(party.pos, place, c.pos, party.radius + c.radius, true))


func _touches(from: Vector2, to: Vector2, other: Vector2, reach: float, leaving: bool) -> bool:
	var distance := to.distance_to(other)
	if distance >= reach:
		return false
	return not (leaving and distance > from.distance_to(other))


# --- Dice and damage ---------------------------------------------------------


func _roll(span: Array) -> int:
	return rng.randi_range(int(span[0]), int(span[1]))


## Creatures nobody can see aren't named.
func display_name(who: Combatant) -> String:
	if who is Creature and in_combat() and not senses.anyone_sees(who):
		return "Something unseen"
	return who.name


func _swing(attacker: Combatant, target: Combatant, chance: float, from: Vector2, to: Vector2) -> void:
	_busy = ACTION_PAUSE
	if attacker.is_ranged():
		effect.emit("shot", {from = from, to = to})
	if rng.randf() * 100.0 >= chance:
		logged.emit("%s misses %s (%d%%)." % [display_name(attacker), display_name(target), chance])
		effect.emit("miss", {at = to})
		return
	var amount := maxf(1.0, _roll(attacker.weapon.damage) - target.armour)
	logged.emit("%s hits %s for %d (%d%%)." % [display_name(attacker), display_name(target), amount, chance])
	_hurt(target, amount, to)


func _hurt(target: Combatant, amount: float, at: Vector2) -> void:
	target.hp = maxf(0.0, target.hp - amount)
	effect.emit("hit", {at = at, amount = amount, target = target})
	if not target.is_up():
		logged.emit("%s goes down." % display_name(target))
