class_name Targeting
extends RefCounted
## Decides who or what each enemy goes for, and why. Nothing else picks targets
## for creatures: their behaviours only decide how they get there.
##
## A draw is anything that pulls enemies toward it. The strongest one wins, and
## the closest of equally strong ones. Their numbers are in data/rules.json.

class Draw:
	## The name of its entry under "draws" in the rules.
	var kind: String
	## Pulls toward this character's zone, or toward a spot if there is none.
	var member: Member
	var spot: Vector2
	var rounds_left := 0
	## Later draws have higher stamps, so an enemy can tell when one is new.
	var stamp := 0


var party: Party
var rules: Dictionary
var rng: RandomNumberGenerator
var lures: Array[Draw] = []

## Whether a creature can attack a member right now: (Creature, Member) -> bool.
var _can_strike: Callable
var _scents: Array[Draw] = []
var _last_stamp := 0


func _init(p_party: Party, p_rules: Dictionary, p_rng: RandomNumberGenerator, can_strike: Callable) -> void:
	party = p_party
	rules = p_rules
	rng = p_rng
	_can_strike = can_strike


# --- Draws -------------------------------------------------------------------


## The hunters among these creatures that are close enough go for this member on
## their next turn. Returns how many.
func challenge(m: Member, creatures: Array[Creature]) -> int:
	var draw := _new_draw("challenge")
	draw.member = m
	var count := 0
	for c in creatures:
		if c.state == Creature.State.AWARE and _is_near(c, draw):
			c.challenges.append(draw)
			count += 1
	return count


## The round it is thrown in doesn't count toward its duration.
func throw_lure(at: Vector2) -> void:
	var draw := _new_draw("lure")
	draw.spot = at
	draw.rounds_left = int(rules.draws.lure.rounds) + 1
	lures.append(draw)


func begin_round() -> void:
	for lure in lures:
		lure.rounds_left -= 1
	lures = lures.filter(func(d: Draw) -> bool: return d.rounds_left > 0)


## A challenge is over once the creature has had its turn.
func end_turn(c: Creature) -> void:
	c.challenges.clear()


func forget(c: Creature) -> void:
	c.challenges.clear()
	c.draw = null
	c.target = null


# --- Choosing ----------------------------------------------------------------


## Looks again at what draws this creature and whom it attacks. Only hunters who
## know where the party is have a target.
func update(c: Creature) -> void:
	if c.state != Creature.State.AWARE or c.rounds_lost > 0:
		c.draw = null
		c.target = null
		return
	_update_draw(c)
	pick_target(c)


## Whom it attacks from where it stands, or null if it can't reach anyone: the
## member who draws it, or else the one it was already attacking, or else its
## usual choice.
func pick_target(c: Creature) -> Member:
	if c.draw != null and c.draw.member != null and _can_strike.call(c, c.draw.member):
		c.target = c.draw.member
	elif c.target == null or not _can_strike.call(c, c.target):
		c.target = _usual_choice(c)
	return c.target


## For the labels shown while testing.
func describe(c: Creature) -> String:
	if c.draw != null:
		if c.draw.kind == "lure":
			return "lure" if c.target == null else "lure, attacks %s" % c.target.name
		return "%s (%s)" % [c.draw.member.name, c.draw.kind]
	return c.target.name if c.target != null else ""


func _update_draw(c: Creature) -> void:
	var options := _strongest_draws(c)
	if options.is_empty():
		# With nothing else to go for, it stays on its last challenger.
		if c.draw != null and (c.draw.kind != "challenge" or not c.draw.member.is_up()):
			c.draw = null
		return
	var newest: int = options.map(func(d: Draw) -> int: return d.stamp).max()
	if c.draw in options and newest <= c.newest_draw:
		return
	c.newest_draw = newest
	c.draw = options[0]
	for option in options:
		# The newer one wins a tie, such as two challengers in one zone.
		if c.pos.distance_to(place_of(option)) <= c.pos.distance_to(place_of(c.draw)):
			c.draw = option
	# A lure overrides whom it was attacking.
	if c.draw.kind == "lure":
		c.target = null


func place_of(draw: Draw) -> Vector2:
	return party.zone_pos(draw.member.zone) if draw.member != null else draw.spot


func _strongest_draws(c: Creature) -> Array[Draw]:
	var all: Array[Draw] = c.challenges.duplicate()
	all.append_array(lures)
	all.append_array(_current_scents())
	var best: Array[Draw] = []
	var strongest := 0
	for draw in all:
		if not _affects(c, draw):
			continue
		var strength := int(rules.draws[draw.kind].strength)
		if strength > strongest:
			strongest = strength
			best.clear()
		if strength == strongest:
			best.append(draw)
	return best


func _affects(c: Creature, draw: Draw) -> bool:
	if draw.member != null and not draw.member.is_up():
		return false
	# Who is challenged was settled when the challenge was made.
	if draw.kind == "challenge":
		return true
	var draw_rules: Dictionary = rules.draws[draw.kind]
	return c.living and _is_near(c, draw) \
			and (not draw_rules.has("behaviours") or c.behaviour in draw_rules.behaviours)


func _is_near(c: Creature, draw: Draw) -> bool:
	return c.pos.distance_to(place_of(draw)) <= float(rules.draws[draw.kind].get("radius", INF))


## One draw for each scented member, always the same one, so that enemies can
## stay with it.
func _current_scents() -> Array[Draw]:
	for m in party.members:
		if m.scented and not _scents.any(func(d: Draw) -> bool: return d.member == m):
			var draw := Draw.new()
			draw.kind = "scent"
			draw.member = m
			_scents.append(draw)
	return _scents


## Without a ranged attack it only picks from the nearest zone. So does anyone at
## a lure. Chance decides among those who are left.
func _usual_choice(c: Creature) -> Member:
	var options: Array[Member] = party.living().filter(
			func(m: Member) -> bool: return _can_strike.call(c, m))
	if options.is_empty():
		return null
	if not c.is_ranged() or (c.draw != null and c.draw.kind == "lure"):
		options = _nearest_zone(c, options)
	return options[rng.randi_range(0, options.size() - 1)]


func _nearest_zone(c: Creature, options: Array[Member]) -> Array[Member]:
	var nearest: int = options.map(func(m: Member) -> int: return party.rank_toward(m.zone, c.pos)).min()
	return options.filter(func(m: Member) -> bool: return party.rank_toward(m.zone, c.pos) == nearest)


func _new_draw(kind: String) -> Draw:
	_last_stamp += 1
	var draw := Draw.new()
	draw.kind = kind
	draw.stamp = _last_stamp
	return draw
