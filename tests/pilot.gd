class_name Pilot
extends RefCounted
## Plays the ready-made parties the way they are meant to be played, well
## enough to compare them.


static func orders(b: Battle, party: String) -> void:
	for m in b.party.living():
		match m.character.job:
			"bulwark": m.order = _bulwark(b, m)
			"skirmisher": m.order = _skirmisher(b, m)
			"marksman": m.order = _marksman(b, m)
			"channeler": m.order = _channeler(b, m)
	b.set_movers(floori(b.party.living().size() / 2.0) if party == "hunters" else 0)


static func _hunters(b: Battle) -> Array[Creature]:
	return b.living_creatures().filter(func(c: Creature) -> bool: return c.state == Creature.State.AWARE)


static func _can(m: Member, b: Battle, id: String) -> bool:
	return id in m.powers and m.energy >= float(b.data.powers[id].cost)


static func _bulwark(b: Battle, m: Member) -> Dictionary:
	var close := _hunters(b).filter(func(c: Creature) -> bool: return c.pos.distance_to(b.party.pos) < 6.0)
	if close.size() >= 2 and b.best_target(m) == null and _can(m, b, "challenge"):
		return {type = "power", id = "challenge"}
	return {type = "attack", target = null} if b.best_target(m) != null else {type = "defend"}


static func _skirmisher(b: Battle, m: Member) -> Dictionary:
	var target := _prey(b)
	if target != null and _can(m, b, "opportunist"):
		return {type = "power", id = "opportunist", target = target}
	return {type = "attack", target = null}


static func _marksman(b: Battle, m: Member) -> Dictionary:
	var target := b.best_target(m)
	if target == null and _can(m, b, "overwatch"):
		return {type = "power", id = "overwatch"}
	if target != null and _hunters(b).size() > 2 and _can(m, b, "pin"):
		return {type = "power", id = "pin", target = target}
	return {type = "attack", target = null}


static func _channeler(b: Battle, m: Member) -> Dictionary:
	for ally in b.party.living():
		if ally.hp < ally.max_hp * 0.5 and _can(m, b, "patch"):
			return {type = "power", id = "patch", ally = ally}
	if not _can(m, b, "frag"):
		return {type = "attack", target = null}
	var best := {}
	var most := 1
	for wide: bool in [false, true]:
		for c in _hunters(b):
			var area := b.assess_area(m, "frag", c.pos, wide)
			var count: int = area.creatures.size() - area.members.size()
			if area.ok and count > most:
				most = count
				best = {type = "power", id = "frag", at = c.pos, wide = wide}
	return best if not best.is_empty() else {type = "attack", target = null}


## The enemy the party goes for: weak and near.
static func _prey(b: Battle) -> Creature:
	var best: Creature = null
	var best_score := INF
	for c in _hunters(b):
		var score := c.pos.distance_to(b.party.pos) + c.hp * 0.2
		if score < best_score:
			best_score = score
			best = c
	return best


## Just behind the prey, seen from where it looks.
static func destination(b: Battle) -> Vector2:
	var prey := _prey(b)
	if prey == null:
		return b.party.pos
	var reach := b.party.radius + prey.radius + 0.4
	var best := b.party.pos
	var best_score := INF
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0]:
		var place := prey.pos - Angles.to_dir(prey.facing).rotated(turn) * reach
		if b.terrain.hits_circle(place, b.party.footprint):
			continue
		var score := b.party.pos.distance_to(place) + absf(turn)
		if score < best_score:
			best_score = score
			best = place
	return best


## Turns the front to the prey.
static func face(b: Battle) -> void:
	var prey := _prey(b)
	if prey != null:
		b.party.facing = Angles.from_dir(prey.pos - b.party.pos)
