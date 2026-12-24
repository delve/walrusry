extends SceneTree
## Run with: godot --headless --path . --script tests/run_tests.gd
## Add "-- word" to run only the tests whose name contains that word.

var _failures := 0
var _checks := 0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var only := args[0] if not args.is_empty() else ""
	for method in get_method_list():
		if method.name.begins_with("test_") and (only == "" or only in method.name):
			print(method.name)
			call(method.name)
	print("%d checks, %d failed" % [_checks, _failures])
	# Running nothing at all is a failure too.
	quit(1 if _failures > 0 or _checks == 0 else 0)


func check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("  FAILED: " + what)


## An empty 40 x 40 floor with the party in the middle, facing north.
func field(boxes: Array = [], creatures: Array = []) -> Battle:
	var data := GameData.new()
	data.arena = {
		size = [40, 40], start = {pos = [20, 20], facing_degrees = 0}, boxes = boxes,
		groups = [{name = "test", creatures = creatures}]}
	return Battle.new(data, 7)


func foe(kind: String, x: float, y: float, facing := 180.0) -> Dictionary:
	return {kind = kind, pos = [x, y], facing_degrees = facing}


func member(b: Battle, name: String) -> Member:
	for m in b.party.members:
		if m.name == name:
			return m
	return null


## Plays until the battle needs the player, or time runs out.
func run(b: Battle, seconds := 120.0) -> void:
	var t := 0.0
	while b.mode == Battle.Mode.RESOLVE and t < seconds:
		b.tick(0.05)
		t += 0.05


func test_zones_and_reach() -> void:
	var b := field([], [foe("rusher", 20, 17.7)])
	var c := b.creatures[0]
	check(b.party.zone_facing(c.pos) == "front", "north is the front")
	check(b.assess_attack(member(b, "Ione"), c).ok, "close weapon reaches from the front")
	check(b.assess_attack(member(b, "Kesh"), c).ok, "reach weapon reaches from the side")
	check(b.assess_attack(member(b, "Wren"), c).ok, "ranged weapon reaches from the rear")
	member(b, "Ione").zone = "left"
	check(not b.assess_attack(member(b, "Ione"), c).ok, "close weapon can't reach from the side")
	member(b, "Kesh").zone = "rear"
	check(not b.assess_attack(member(b, "Kesh"), c).ok, "reach weapon can't reach from the rear")
	b.party.facing = PI
	check(b.party.zone_facing(c.pos) == "rear", "turning round puts the foe at the rear")
	check(b.assess_strike(c, member(b, "Wren")).ok, "claws reach the zone they face")
	check(not b.assess_strike(c, member(b, "Sio")).ok, "claws can't reach the center")


func test_empty_front_exposes_center() -> void:
	var b := field([], [foe("rusher", 20, 17.7)])
	for m in b.party.in_zone("front"):
		m.hp = 0
	check(b.assess_strike(b.creatures[0], member(b, "Sio")).ok, "center is exposed when the front is down")


func test_cover() -> void:
	var b := field([{rect = [17, 12, 6, 0.8], height = 1.1}], [foe("rusher", 20, 11)])
	var wren := member(b, "Wren")
	# Once the party has moved, a Marksman gets no help against cover.
	b.moved = 1.0
	var low := b.assess_attack(wren, b.creatures[0])
	check(low.visible in [1, 2], "a low wall hides part of the target")
	b.terrain.boxes.clear()
	b.terrain._buckets.clear()
	var open := b.assess_attack(wren, b.creatures[0])
	check(open.visible == 3 and is_equal_approx(open.chance - low.chance, (3 - low.visible) * 20.0),
			"each hidden point costs 20")
	b.terrain.add_box(AABB(Vector3(17, 0, 12), Vector3(6, 4, 1)))
	check(not b.assess_attack(wren, b.creatures[0]).ok, "a tall wall blocks the shot")


func test_behind_bonus() -> void:
	var b := field([], [foe("rusher", 20, 10, 180)])
	var front: float = b.assess_attack(member(b, "Wren"), b.creatures[0]).chance
	b.creatures[0].facing = 0
	check(is_equal_approx(b.assess_attack(member(b, "Wren"), b.creatures[0]).chance, front + 20), "+20 from behind")


func test_blast_cover_and_friendly_fire() -> void:
	var b := field([{rect = [22, 5, 0.6, 6], height = 4}],
			[foe("rusher", 20, 8), foe("rusher", 24, 8), foe("rusher", 30, 8)])
	var sio := member(b, "Sio")
	var area := b.assess_area(sio, "frag", Vector2(20.5, 8))
	check(area.creatures.size() == 1 and area.creatures[0].target == b.creatures[0], "walls stop a blast")
	check(area.members.is_empty(), "a distant blast spares the party")
	var near := b.assess_area(sio, "frag", Vector2(20, 16))
	check(near.members.is_empty(), "a Channeler's own blast spares the most crowded zone")
	var by_other := b.assess_area(member(b, "Brask"), "frag", Vector2(20, 16))
	check(by_other.members.size() == 3, "anyone else's catches the front zone only")
	var hit := {target = member(b, "Brask"), visible = 3}
	var power := {damage = [23, 23]}
	b._area_damage(power, hit, b.rules.friendly_fire)
	check(member(b, "Brask").hp == member(b, "Brask").max_hp - 16, "friendly fire is 80% after armour")
	b._area_damage(power, {target = b.creatures[2], visible = 1}, 1.0)
	check(b.creatures[2].hp == 34 - 13, "cover reduces blast damage")


func test_cones_and_lines_spare_the_party() -> void:
	var b := field([], [foe("rusher", 20, 17)])
	var dov := member(b, "Dov")
	dov.zone = "rear"
	var ahead := Vector2(20, 10)
	var cone := b.assess_area(dov, "flame", ahead)
	check(cone.members.is_empty() and cone.creatures.size() == 1, "a cone through the party hits only the creature")
	var line := b.assess_area(dov, "arc", ahead)
	check(line.members.is_empty() and line.creatures.size() == 1, "so does a line")
	check(not b.assess_area(dov, "frag", b.party.pos).members.is_empty(), "a blast still hits the party")
	dov.order = {type = "power", id = "flame", at = ahead}
	b._use_power(dov)
	check(b.party.members.all(func(m: Member) -> bool: return m.hp == m.max_hp), "nobody in the party is hurt")
	check(b.creatures[0].hp < b.creatures[0].max_hp, "the creature is")


func test_moving_costs_the_slowest_turns() -> void:
	var b := field([], [foe("rusher", 20, 2, 0)])
	b.start_combat()
	check(b.mode == Battle.Mode.ORDERS, "attacking first opens orders")
	b.set_movers(8)
	check(b.party.members.all(func(m: Member) -> bool: return m.forfeited), "a full move takes every turn")
	check(is_equal_approx(b.move_budget(), 15.0), "a full move is 15 m")
	b.set_movers(4)
	var by_speed := b.party.members.duplicate()
	by_speed.sort_custom(func(x: Member, y: Member) -> bool: return x.initiative < y.initiative)
	var light := func(m: Member) -> bool: return not m.trait_with("light_feet").is_empty()
	check(range(8).all(func(i: int) -> bool: return by_speed[i].forfeited == (i < 4 and not light.call(by_speed[i]))),
			"the slowest give up turns, except the light on their feet")
	var losing := b.party.members.filter(func(m: Member) -> bool: return m.forfeited).size()
	for m in b.party.members:
		m.order = {type = "defend"}
	b.confirm_orders()
	run(b)
	check(b.mode == Battle.Mode.STEER, "the party's own turn waits for steering")
	check(not b.party.members.any(func(m: Member) -> bool: return m.gone), "nobody acts before the party moves")
	for i in 200:
		b.steer(Vector2(-1, 0), 0, false, 0.05)
	check(absf(b.moved - 7.5) < 0.01, "steering stops at the budget")
	b.end_party_move()
	run(b)
	check(b.party.members.filter(func(m: Member) -> bool: return m.defending).size() == 8 - losing, "the others act")


func test_unused_move_gives_turns_back() -> void:
	var b := field([], [foe("rusher", 20, 2, 0)])
	b.start_combat()
	b.set_movers(8)
	b.confirm_orders()
	run(b)
	b.end_party_move()
	var waiting := b.party.members.filter(func(m: Member) -> bool: return not m.gone)
	check(waiting.size() == 8 and waiting.all(func(m: Member) -> bool: return not m.forfeited),
			"everyone gets their turn back")


func test_party_moves_before_any_character() -> void:
	for battle_seed in range(1, 30):
		var b := field([], [foe("flanker", 20, 2, 0), foe("rusher", 24, 2, 0), foe("shooter", 28, 2, 0)])
		b.rng.seed = battle_seed
		for c in b.creatures:
			c.state = Creature.State.AWARE
		b.start_combat()
		b.set_movers(2)
		var order := b.turn_order()
		var at := order.find(b.party)
		var before := order.slice(0, at)
		if before.any(func(who: Object) -> bool: return who is Member):
			check(false, "seed %d: a character acts before the move" % battle_seed)
		for i in range(1, order.size()):
			if order[i] is Member and order[i - 1] is Member and order[i].initiative > order[i - 1].initiative:
				check(false, "seed %d: characters out of order" % battle_seed)
		for who: Object in order:
			if who is Creature and (order.find(who) < at) != (who.initiative > b.party_initiative()):
				check(false, "seed %d: %s changed place" % [battle_seed, who.name])
	check(true, "")


func test_flankers_stay_in_the_fight() -> void:
	for kind: String in ["prowler", "flanker"]:
		var b := field([], [foe(kind, 20, 8)])
		var c := b.creatures[0]
		c.hp = 1000
		b._make_aware(c)
		b.start_combat()
		var engaged := false
		var moved := 0.0
		for i in 10:
			b.party.facing += PI / 2
			for m in b.party.members:
				m.order = {type = "defend"}
				m.hp = m.max_hp
			var before := c.pos
			var could := b._pick_victim(c) != null
			b.confirm_orders()
			run(b)
			if could:
				engaged = true
				moved += before.distance_to(c.pos)
		check(engaged and moved < 0.01, "%s stays once in reach (moved %.1f m)" % [kind, moved])


func test_guards_give_up_first() -> void:
	var kinds := GameData.new().creatures
	var guard: Dictionary = kinds.guard.pursuit
	for kind: String in kinds:
		var pursuit: Dictionary = kinds[kind].pursuit
		if kind == "guard" or kinds[kind].behaviour == "still" or pursuit.get("never_gives_up", false):
			continue
		check(pursuit.search_rounds > guard.search_rounds and pursuit.get("leash", INF) > guard.leash,
				"%s goes farther and searches longer than a guard" % kind)


func test_guards_turn_back_together() -> void:
	var b := field([], [foe("guard", 20, 17), foe("guard", 20, 6), foe("guard", 28, 6)])
	for c in b.creatures:
		c.state = Creature.State.AWARE
		c.home = c.pos + Vector2(27, 0)
	var states := func() -> Array: return b.creatures.map(func(c: Creature) -> int: return c.state)
	b._track(b.creatures[1])
	check(states.call().all(func(s: int) -> bool: return s == Creature.State.AWARE),
			"nobody leaves while one is up against the party")
	b.creatures[0].pos = Vector2(20, 8)
	b.creatures[2].home = b.creatures[2].pos + Vector2(20, 0)
	b._track(b.creatures[1])
	check(states.call().all(func(s: int) -> bool: return s == Creature.State.AWARE),
			"or while one is still within its leash")
	b.creatures[2].home = b.creatures[2].pos + Vector2(27, 0)
	b._track(b.creatures[1])
	check(states.call().all(func(s: int) -> bool: return s == Creature.State.RETURNING), "then all leave at once")


## Back away down the hall in front of the guards, then stand and fight well past
## their leash: none of them may walk out on it.
func test_guards_finish_a_fight() -> void:
	for battle_seed in range(1, 9):
		var b := Battle.new(GameData.new(), battle_seed)
		b.party.pos = Vector2(74, 20.5)
		b.party.facing = PI / 2
		var guards := b.creatures.filter(func(c: Creature) -> bool: return c.group == "Guards")
		for c: Creature in guards:
			b._make_aware(c)
		b.start_combat()
		var stand := Vector2(44, 22.5)
		var left := 0
		var farthest := 0.0
		for i in 12:
			for m in b.party.members:
				m.order = {type = "defend"}
				m.hp = m.max_hp
			b.set_movers(4 if b.party.pos.distance_to(stand) > 1 else 0)
			b.confirm_orders()
			run(b)
			if b.mode == Battle.Mode.STEER:
				for step in 60:
					walk_to(b, stand, false, 0.05)
				b.end_party_move()
				run(b)
			for c: Creature in guards:
				left += 1 if c.state != Creature.State.AWARE else 0
				farthest = maxf(farthest, c.pos.distance_to(c.home))
		check(left == 0 and farthest > 26, "seed %d: all stay (%d left, %.0f m from home)" % [battle_seed, left, farthest])


func test_guards_call_for_help() -> void:
	var b := field([{rect = [14, 8, 1, 8], height = 4}, {rect = [25, 8, 1, 8], height = 4}],
			[foe("guard", 20, 10, 0), foe("guard", 10, 12, 0), foe("guard", 30, 12, 0)])
	b.party.noise = 0
	b.start_combat()
	b._alert(b.creatures[0], true)
	for c in b.creatures:
		check(c.state == Creature.State.AWARE, "every guard answers")
	for m in b.party.members:
		m.order = {type = "defend"}
	b.confirm_orders()
	run(b)
	for c in b.creatures:
		check(c.state == Creature.State.AWARE and c.pos.distance_to(c.home) > 1, "and keeps coming without seeing you")


## Walks towards a place, whichever way the party faces.
func walk_to(b: Battle, place: Vector2, run_there: bool, delta: float) -> void:
	var to := place - b.party.pos
	if to.length() < 0.2:
		b.steer(Vector2.ZERO, 0, false, delta)
		return
	var dir := to.normalized()
	b.steer(Vector2(dir.dot(Angles.to_right(b.party.facing)), dir.dot(Angles.to_dir(b.party.facing))),
			0, run_there, delta)


## Show yourself to the pack, run out of the room and wait round the corner.
func test_a_lured_pack_follows() -> void:
	for turn_based: bool in [false, true]:
		var followed := 0
		for battle_seed in range(1, 9):
			var b := Battle.new(GameData.new(), battle_seed)
			b.party.pos = Vector2(42, 12)
			b.party.facing = 0.0 if turn_based else PI
			for c in b.creatures:
				if c.group == "Luring":
					b._make_aware(c)
			var route: Array[Vector2] = [Vector2(42, 21), Vector2(52, 22.5)]
			var best := 0
			var waited := 0
			for i in 20000:
				if route.size() > 1 and b.party.pos.distance_to(route[0]) < 0.3:
					route.pop_front()
				match b.mode:
					Battle.Mode.EXPLORE:
						walk_to(b, route[0], true, 0.05)
						b.tick(0.05)
					Battle.Mode.STEER:
						var before := b.moved
						walk_to(b, route[0], true, 0.05)
						if b.moved - before < 0.01:
							b.end_party_move()
					Battle.Mode.ORDERS:
						waited += 1
						for m in b.party.members:
							m.order = {type = "defend"}
							m.hp = m.max_hp
						var arrived := b.party.pos.distance_to(Vector2(52, 22.5)) < 1
						b.set_movers(0 if arrived else 8)
						b.confirm_orders()
						if waited > 7:
							break
					_:
						b.tick(0.05)
				best = maxi(best, b.creatures.filter(func(c: Creature) -> bool:
						return c.group == "Luring" and c.pos.y > 19).size())
			followed += best
			print("  %s seed %d: %d of 6 came out" % ["turns" if turn_based else "real time", battle_seed, best])
		check(followed >= 8 * 5, "nearly the whole pack follows (%d of 48)" % followed)


func test_interrupt() -> void:
	var b := field([], [foe("rusher", 20, 2, 0)])
	b.start_combat()
	for m in b.party.members:
		m.order = {type = "defend"}
	b.confirm_orders()
	check(not b.can_interrupt(), "too early to interrupt")
	while b.mode == Battle.Mode.RESOLVE and not b.can_interrupt():
		b.tick(0.05)
	check(b.party.members.filter(func(m: Member) -> bool: return m.gone).size() == 4, "opens after half the party")
	b.interrupt()
	run(b)
	check(b.mode == Battle.Mode.ORDERS and b.interrupting, "pauses at the next character")
	check(b.queue[0] is Member and b.can_order(b.queue[0]), "that character can be given orders")
	var changed: Member = b.queue[0]
	b.set_order(changed, {type = "zone", zone = "rear" if changed.zone != "rear" else "left"})
	var before := changed.zone
	b.confirm_orders()
	check(not b.can_interrupt(), "only once per round")
	run(b)
	check(changed.zone != before, "the new order is followed")


## Walks the party and returns how far it got.
func walk(b: Battle, direction: Vector2, seconds: float) -> float:
	var from := b.party.pos
	for i in roundi(seconds * 60):
		b.steer(direction, 0, false, 1.0 / 60)
	return from.distance_to(b.party.pos)


func test_party_walks_like_one_person() -> void:
	var gap := field([{rect = [0, 15, 19.5, 1], height = 4}, {rect = [20.5, 15, 19.5, 1], height = 4}])
	check(walk(gap, Vector2(0, 1), 3) > 11.9, "fits through a 1 m gap")
	var corner := field([{rect = [20.1, 15, 4, 4], height = 4}])
	check(walk(corner, Vector2(0, 1), 3) > 11.0, "slips round a corner it clips")
	var wall := field([{rect = [0, 15, 40, 1], height = 4}])
	walk(wall, Vector2(0, 1), 3)
	check(absf(wall.party.pos.y - 16.4) < 0.01, "walks right up to a wall")
	var slid := walk(wall, Vector2(1, 1).normalized(), 2)
	check(slid > 8 * 0.7, "slides along the wall at an angle")
	for zone in Party.ZONES:
		check(not wall.terrain.hits_circle(wall.party.zone_pos(zone), 0.05), "%s zone stays out of the wall" % zone)
	var c := field([], [foe("rusher", 20.3, 14, 0)])
	c.mode = Battle.Mode.EXPLORE
	walk(c, Vector2(0, 1), 4)
	check(c.party.pos.y < 13, "slides round a creature")


func test_notice_and_give_up() -> void:
	var wall := [{rect = [0, 14, 30, 1], height = 4}]
	var b := field(wall, [foe("shooter", 35, 6)])
	b.tick(0.05)
	check(b.mode == Battle.Mode.EXPLORE, "a wall hides the party")
	var c := b.creatures[0]
	c.hp = 5
	b._make_aware(c)
	b.start_combat()
	b.creatures[0].pos = Vector2(4, 4)
	c.home = Vector2(12, 4)
	b.terrain.add_box(AABB(Vector3(0, 0, 14), Vector3(40, 4, 1)))
	for i in 12:
		if b.mode == Battle.Mode.ORDERS:
			b.confirm_orders()
			run(b)
	check(b.mode == Battle.Mode.EXPLORE, "combat ends when it gives up")
	for i in 400:
		b.tick(0.05)
	check(c.hp == c.max_hp and c.state == Creature.State.IDLE, "it goes home and heals")


func test_detection_uses_one_person() -> void:
	# The wall ends just right of the party's middle, so only the right side sticks out.
	var b := field([{rect = [5, 14, 15.6, 1], height = 4}], [foe("rusher", 21, 8)])
	var c := b.creatures[0]
	check(b.terrain.visible_points(c.eye(), b.party.zone_pos("right"), Party.BODY_HEIGHT) > 0, "the right flank is in view")
	check(not b.senses.creature_senses_party(c), "an exposed flank isn't noticed")
	b.party.pos.x = 21.5
	check(b.senses.creature_senses_party(c), "stepping out is noticed")


func test_unseen_hunters_stay_in_real_time() -> void:
	var b := field([{rect = [5, 14, 30, 1], height = 4}], [foe("flanker", 20, 5)])
	var c := b.creatures[0]
	b._make_aware(c)
	for i in 20:
		b.tick(0.05)
	check(b.mode == Battle.Mode.EXPLORE and c.pos.distance_to(Vector2(20, 5)) > 3, "it hunts while hidden")
	for i in 400:
		if b.mode == Battle.Mode.EXPLORE:
			b.tick(0.05)
	check(b.mode == Battle.Mode.ORDERS and b.senses.has_clear_line(c), "combat starts once it is in the open")


func test_combat_starts_on_sight() -> void:
	var b := field([], [foe("rusher", 20, 4, 0)])
	b.tick(0.05)
	check(b.mode == Battle.Mode.EXPLORE, "a creature that hasn't noticed you starts nothing")
	b._make_aware(b.creatures[0])
	b.tick(0.05)
	check(b.mode == Battle.Mode.ORDERS, "a hunter in view starts combat")


## Lets a hunter come up behind the party and returns the battle at contact.
func stalked_by(kind: String, prepare := Callable()) -> Battle:
	var b := field([], [foe(kind, 20, 38, 0)])
	if prepare.is_valid():
		prepare.call(b)
	b._make_aware(b.creatures[0])
	b.tick(0.05)
	check(b.mode == Battle.Mode.EXPLORE, "%s: far behind isn't seen" % kind)
	for i in 600:
		if b.mode == Battle.Mode.EXPLORE:
			b.tick(0.05)
	return b


func test_coming_up_from_behind() -> void:
	for kind: String in ["rusher", "shooter", "flanker"]:
		var b := stalked_by(kind)
		check(b.mode == Battle.Mode.ORDERS and not b.ambushed, "%s is heard coming, so no ambush" % kind)
	var quiet := stalked_by("prowler")
	check(quiet.ambushed and quiet.mode == Battle.Mode.RESOLVE, "a quiet prowler ambushes")
	check(not quiet.party.members.any(func(m: Member) -> bool: return quiet.can_order(m)), "nobody can act yet")
	run(quiet)
	check(quiet.mode == Battle.Mode.ORDERS and quiet.round_number == 1 and not quiet.ambushed, "then round 1 starts")
	var deaf := stalked_by("rusher", func(b: Battle) -> void: b.party.deafened = 60.0)
	check(deaf.ambushed, "a deafened party is ambushed by anything")


func test_quiet_creature_round_a_corner() -> void:
	# The party walks past the end of a wall with a prowler right behind it.
	for kind: String in ["prowler", "rusher"]:
		var b := field([{rect = [10, 15, 9, 1], height = 4}], [foe(kind, 17.5, 13, 90)])
		b._make_aware(b.creatures[0])
		for i in 600:
			if b.mode == Battle.Mode.EXPLORE:
				b.steer(Vector2(0, 1) if b.party.pos.y > 14 else Vector2.ZERO, 0, false, 0.05)
				b.tick(0.05)
		check(b.mode != Battle.Mode.EXPLORE and b.ambushed == (kind == "prowler"),
				"%s: only a quiet creature surprises you up close" % kind)
	var far := field([], [foe("prowler", 20, 8, 180)])
	far.tick(0.05)
	check(far.mode == Battle.Mode.ORDERS and not far.ambushed, "a quiet creature seen from afar doesn't ambush")
	var watched := field([], [foe("prowler", 20, 15.5, 0)])
	watched.party.noise = 0
	for i in 10:
		watched.tick(0.05)
	watched._make_aware(watched.creatures[0])
	watched.tick(0.05)
	check(watched.mode == Battle.Mode.ORDERS and not watched.ambushed, "nor does one you were already watching")


func test_who_gets_a_free_turn() -> void:
	for count: int in [1, 2, 3, 5, 7, 8]:
		var foes: Array = []
		for i in count:
			foes.append(foe("flanker" if i < 2 else "rusher", 4 + i * 4, 4))
		var b := field([], foes)
		for c in b.creatures:
			c.state = Creature.State.AWARE
		var first := b.ambushers()
		var expected: int = {1: 1, 2: 2, 3: 3, 5: 3, 7: 4, 8: 4}[count]
		check(first.size() == expected, "%d hunters: %d free turns" % [count, expected])
		check(first[0].kind == "flanker" and (count < 2 or first[1].kind == "flanker"), "the fastest go first")


func test_ambushes_hurt() -> void:
	var total := 0.0
	for battle_seed in range(1, 21):
		var b := field([], [foe("prowler", 17, 27, 0), foe("prowler", 20, 27, 0), foe("prowler", 23, 27, 0)])
		b.rng.seed = battle_seed
		for c in b.creatures:
			b._make_aware(c)
		while b.mode != Battle.Mode.ORDERS:
			b.tick(0.05)
		for m in b.party.members:
			total += m.max_hp - m.hp
	print("  average damage from three prowlers: %.0f" % (total / 20))
	check(total / 20 > 12, "the free turns do real damage")


func test_invisible() -> void:
	var b := field([], [foe("phantom", 20, 17.7)])
	var c := b.creatures[0]
	var ione := member(b, "Ione")
	check(not b.senses.party_sees(c) and not b.senses.anyone_sees(c), "a phantom can't be seen")
	check(not b.assess_attack(ione, c).ok, "or attacked")
	check(b.assess_area(member(b, "Sio"), "frag", Vector2(20, 14)).creatures.size() == 1, "but a blast still catches it")
	b.use_while_exploring(member(b, "Wren"), {type = "power", id = "scan"})
	check(b.senses.party_sees(c) and b.assess_attack(ione, c).ok, "a scan reveals it")
	b.party.pass_time(60)
	check(b.senses.is_hidden(c), "until it wears off")


func test_shriek() -> void:
	var b := field([{rect = [0, 14, 40, 1], height = 4}], [foe("howler", 20, 12, 0), foe("rusher", 5, 5, 0)])
	b.party.pos.y = 16
	b.steer(Vector2(1, 0), 0, false, 0.05)
	b.tick(0.05)
	check(b.party.deafened > 0, "a howler hears walking through a wall and shrieks")
	check(b.creatures[1].state == Creature.State.AWARE, "which wakes its group")
	check(b.senses.is_silent(b.creatures[1]), "and hides their footsteps")


func test_fast_line_checks_match_slow_ones() -> void:
	var t := Battle.new(GameData.new(), 1).terrain
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var wrong := 0
	for i in 20000:
		var from := Vector3(random.randf_range(0.1, 83.9), 1.5, random.randf_range(0.1, 44.9))
		var to := from + Vector3(random.randf_range(-25, 25), random.randf_range(-1.2, 0.2), random.randf_range(-25, 25))
		var slow := not t.boxes.any(func(b: AABB) -> bool: return b.intersects_segment(from, to) != null)
		if slow != t.line_clear(from, to):
			wrong += 1
	check(wrong == 0, "%d of 20000 lines differ" % wrong)


## Every room must be playable: nobody starts in a wall, groups don't notice
## someone walking the hall, and each can be reached.
func test_rooms() -> void:
	var b := Battle.new(GameData.new(), 1)
	check(b.rooms.size() == 10, "ten rooms")
	for c in b.creatures:
		check(not b.terrain.hits_circle(c.pos, c.radius), "%s in %s starts clear of walls" % [c.name, c.group])
	for room in b.rooms:
		var middle: Vector2 = room.area.get_center()
		var door := Vector2(middle.x, 19.5 if middle.y < 22 else 25.5)
		var foes := b.creatures.filter(func(c: Creature) -> bool: return c.group == room.name)
		for c: Creature in foes:
			var path := b.terrain.find_path(door, c.pos, 0.9 if c.kind == "apex" else 0.5)
			check(not path.is_empty() and path[-1].distance_to(c.pos) < 0.1, "%s in %s can reach the hall" % [c.name, c.group])
	b.party.pos = Vector2(1.5, 22.5)
	for i in 2000:
		if b.party.pos.x < 82:
			b.steer(Vector2(0, 1), 0, false, 0.05)
			b.tick(0.05)
	check(b.mode == Battle.Mode.EXPLORE and not b._any_hunting(), "walking down the hall wakes nobody")


func test_real_time_hunters_give_up() -> void:
	var b := field([{rect = [0, 14, 40, 1], height = 4}], [foe("rusher", 20, 9)])
	var c := b.creatures[0]
	b._make_aware(c)
	for i in 1200:
		b.tick(0.05)
	check(b.mode == Battle.Mode.EXPLORE and c.state == Creature.State.IDLE, "a hunter that can't find you goes home")


func test_walls_muffle_sound() -> void:
	# Facing away, so only hearing counts. Running carries 11 m in the open.
	var b := field([], [foe("rusher", 20, 12, 0)])
	var c := b.creatures[0]
	b.party.noise = b.rules.noise.run
	check(b.senses.creature_senses_party(c), "running is heard 8 m away in the open")
	b.terrain.add_box(AABB(Vector3(10, 0, 14), Vector3(20, 1.1, 1)))
	check(b.senses.creature_senses_party(c), "a low wall doesn't muffle it")
	b.terrain.add_box(AABB(Vector3(10, 0, 14), Vector3(20, 4, 1)))
	check(not b.senses.creature_senses_party(c), "a tall wall does")
	c.pos.y = 13.4
	b.party.pos.y = 16.5
	check(b.senses.creature_senses_party(c), "close by, it is heard through the wall")


func test_player_can_always_look_back() -> void:
	var b := Battle.new(GameData.new(), 11)
	var c := b.creatures[0]
	c.state = Creature.State.AWARE
	var seen := 0
	var unfair := 0
	for i in 20000:
		c.pos = Vector2(b.rng.randf_range(1, 83), b.rng.randf_range(1, 44))
		b.party.pos = c.pos + Vector2.from_angle(b.rng.randf() * TAU) * b.rng.randf_range(2, 17)
		if b.terrain.hits_circle(c.pos, c.radius) or b.terrain.hits_circle(b.party.pos, 0.4):
			continue
		if b.senses.creature_sees_party(c):
			seen += 1
			var view := Vector3(b.party.pos.x, 1.75, b.party.pos.y)
			if b.terrain.visible_points(view, c.pos, c.height) == 0:
				unfair += 1
	check(seen > 1000 and unfair == 0, "seen by %d, %d of them hidden from the player" % [seen, unfair])


func test_combat_ends_after_two_calm_rounds() -> void:
	var b := field([{rect = [0, 14, 40, 1], height = 4}], [foe("guard", 5, 5)])
	var c := b.creatures[0]
	c.home = Vector2(38, 2)
	b._make_aware(c)
	b.start_combat()
	c.state = Creature.State.RETURNING
	c.move = 0.5
	var full_rounds := 0
	for i in 8:
		for m in b.party.members:
			m.order = {type = "defend"}
		if b.mode == Battle.Mode.ORDERS:
			full_rounds += 1 if b.round_number > 1 else 0
			b.confirm_orders()
			run(b)
	check(b.mode == Battle.Mode.EXPLORE and full_rounds == 2, "ends after two full rounds (%d)" % full_rounds)

	b._make_aware(c)
	b.start_combat()
	c.state = Creature.State.RETURNING
	for i in 2:
		b.confirm_orders()
		run(b)
	b._make_aware(c)
	b.confirm_orders()
	run(b)
	check(b.mode == Battle.Mode.ORDERS and b.calm_rounds == 0, "a new hunt starts the count again")
	c.hp = 0
	b.creatures.append(Creature.new("dummy", foe("dummy", 2, 2), "test", b.data))
	b.confirm_orders()
	run(b)
	check(b.mode == Battle.Mode.EXPLORE, "ends at once when no enemy is left")


func test_apex_never_gives_up() -> void:
	var b := field([{rect = [0, 14, 40, 1], height = 4}], [foe("apex", 20, 5)])
	b._make_aware(b.creatures[0])
	b.start_combat()
	for i in 8:
		b.confirm_orders()
		run(b)
	check(b.creatures[0].state == Creature.State.AWARE, "still hunting after eight rounds")


func test_bodies_never_overlap() -> void:
	for battle_seed: int in [1, 2, 3, 4, 5, 6]:
		var b := Battle.new(GameData.new(), battle_seed)
		var place: int = [0, 1, 2, 3, 6, 9][battle_seed - 1]
		var room: Dictionary = b.rooms[place]
		b.party.pos = Vector2(room.area.get_center().x, 16.0 if place < 5 else 29.0)
		for c in b.creatures:
			if c.group == room.name:
				b._make_aware(c)
		b.rolling = battle_seed % 2 == 0
		var worst := 0.0
		var in_wall := false
		for i in 6000:
			b.tick(0.05)
			if b.mode == Battle.Mode.ORDERS:
				b.set_movers(battle_seed % 5)
				b.confirm_orders()
			elif b.mode == Battle.Mode.STEER:
				b.steer(Vector2(0, -1), 0.3, true, 0.5)
				b.end_party_move()
			elif b.mode in [Battle.Mode.WON, Battle.Mode.LOST]:
				break
			var alive := b.living_creatures()
			for j in alive.size():
				in_wall = in_wall or b.terrain.hits_circle(alive[j].pos, alive[j].radius - 0.01)
				worst = maxf(worst, alive[j].radius + 1.5 - alive[j].pos.distance_to(b.party.pos))
				for k in j:
					worst = maxf(worst, alive[j].radius + alive[k].radius - alive[j].pos.distance_to(alive[k].pos))
		check(worst < 0.01, "seed %d: bodies stay apart (worst %.2f)" % [battle_seed, worst])
		check(not in_wall, "seed %d: nobody is inside a wall" % battle_seed)
		print("  seed %d ended %s in round %d, %d standing, %d creatures left" % [battle_seed,
				Battle.Mode.keys()[b.mode], b.round_number, b.party.living().size(), b.living_creatures().size()])


## The fight the arena exists for: wait beside the corridor and blast the pack in it.
func test_luring_bunches_the_pack() -> void:
	var best := 0
	for battle_seed in range(1, 6):
		var b := Battle.new(GameData.new(), battle_seed)
		# In the hall, beside the door of the luring room.
		b.party.pos = Vector2(46, 22.5)
		for c in b.creatures:
			if c.group == "Luring":
				b._make_aware(c)
		for i in 600:
			if b.mode == Battle.Mode.EXPLORE:
				b.tick(0.05)
		check(b.mode == Battle.Mode.ORDERS, "the pack comes to you")
		var sio := member(b, "Sio")
		for i in 4:
			for c in b.living_creatures():
				best = maxi(best, b.assess_area(sio, "frag", c.pos).creatures.size())
			for m in b.party.members:
				m.order = {type = "defend"}
			b.confirm_orders()
			run(b)
	print("  most creatures under one blast: %d of 6" % best)
	check(best >= 4, "one blast can catch most of the pack")


# --- Characters --------------------------------------------------------------


## A battle on an open floor with a ready-made party at some level.
func field_with(party: String, level: int, creatures: Array, boxes: Array = []) -> Battle:
	var data := GameData.new()
	data.arena = {
		size = [40, 40], start = {pos = [20, 20], facing_degrees = 0}, boxes = boxes,
		groups = [{name = "test", creatures = creatures}]}
	return Battle.new(data, 7, data.make_party(party, level))


func hunt(b: Battle) -> void:
	for c in b.creatures:
		c.state = Creature.State.AWARE
	b.start_combat()


func test_data_fits_together() -> void:
	var data := GameData.new()
	for id: String in data.classes:
		var job: Dictionary = data.classes[id]
		check(job.skills.all(func(s: String) -> bool: return data.skills.has(s)), "%s has real skills" % id)
		check(job.techniques.all(func(t: Dictionary) -> bool: return data.powers.has(t.id)), "%s has real techniques" % id)
	for id: String in data.powers:
		check(not data.powers[id].has("skill") or data.skills.has(data.powers[id].skill), "%s needs a real skill" % id)
	for id: String in data.weapons:
		check(data.skills.has(data.weapons[id].range), "%s has a skill" % id)
	for id: String in data.parties:
		check(data.parties[id].members.size() == 8, "%s has eight members" % id)
		for sheet: Dictionary in data.parties[id].members:
			var c := Character.new(data, sheet)
			check(c.attribute_points == 0 and c.skill_points == 0, "%s spends exactly the starting points" % c.name)
			for a: String in data.progression.attributes:
				check(c.attribute(a) >= 1 and c.attribute(a) <= 10, "%s has a legal %s" % [c.name, a])
		for level in range(1, 6):
			for c in data.make_party(id, level):
				check(c.level == level and c.attribute_points == 0 and c.skill_points == 0,
						"%s starts at level %d with everything spent" % [c.name, level])


func test_sheet_rules() -> void:
	var data := GameData.new()
	var c := Character.new(data, {"name": "X", "origin": "korr", "class": "bulwark", "weapon": "baton", "zone": "front"})
	check(c.attribute("might") == 7 and c.attribute("agility") == 3, "origins change attributes")
	check(c.max_health() == 30 + 7 * 4 and c.speed() == 8 and c.max_energy() == 8, "attributes set the numbers")
	check(c.skill("guard") == 30 and c.skill("force") == 5, "class skills start higher")
	check(c.skill_cap("force") == 50 and c.skill_cap("guard") == 100, "and go higher")
	check(is_equal_approx(c.defence(false), 3 + 7.5) and is_equal_approx(c.defence(true), 3 + 1.25),
			"guard helps against close attacks only")
	check(not "patch" in c.powers(), "nobody starts with a power they lack the skill for")
	c.change_skill("mending", 10)
	check("patch" in c.powers(), "but anyone can learn to patch people up")
	c.change_skill("mending", 11)
	check(c.skill_points == 10, "points can't be overspent")
	c.remake("human", "bulwark")
	check(c.skill_cap("force") == 75, "humans adapt")
	check(c.skill_points == 0 and c.attribute_points == 0, "a new origin spends the points again")
	c.start_at_level(4)
	check("challenge" in c.powers() and "shove" in c.powers(), "techniques come with levels")
	c.xp = 10000
	check(c.level_up() and c.level == 5 and not c.level_up(), "five levels")
	check(c.attribute_points == 1 and c.skill_points == 10, "a level brings points to spend")


func test_experience_and_practice() -> void:
	var b := field_with("mixed", 1, [foe("guard", 20, 17.5)])
	var ione := member(b, "Ione")
	var c := b.creatures[0]
	c.state = Creature.State.RETURNING
	b._attack(ione, c, 0.0)
	check(ione.practised.is_empty(), "an enemy that isn't hunting teaches nothing")
	c.state = Creature.State.AWARE
	var before := ione.character.skill("close")
	for i in 5:
		b._attack(ione, c, 0.0)
	check(ione.character.skill("close") == before + 2, "a skill gains two points per fight at most")
	member(b, "Tam").hp = 0
	b.start_combat()
	c.xp = 60
	b._hurt(c, 1000, c.pos)
	var health := ione.max_hp
	b.confirm_orders()
	run(b)
	check(b.party.members.all(func(m: Member) -> bool: return m.character.level == 2),
			"everyone levels up, those who are down included")
	check(ione.max_hp == health + 4 and "lunge" in ione.powers, "a level brings health and a technique")


func test_shelter() -> void:
	var b := field_with("mixed", 1, [foe("rusher", 20, 17.7)])
	var brask := member(b, "Brask")
	var sio := member(b, "Sio")
	var hit := func(target: Member) -> void: b._swing(b.creatures[0], target, 100.0, Vector2.ZERO, Vector2.ZERO)
	hit.call(sio)
	check(sio.hp < sio.max_hp and brask.hp == brask.max_hp, "nobody helps unless they defend")
	brask.defending = true
	var hp := sio.hp
	hit.call(sio)
	check(sio.hp == hp and brask.hp < brask.max_hp, "a defending Bulwark takes a neighbour's hit")
	hit.call(sio)
	check(sio.hp < hp, "but only one each round")
	brask.sheltered = false
	hp = member(b, "Wren").hp
	hit.call(member(b, "Wren"))
	check(member(b, "Wren").hp < hp, "the far side is out of its reach")
	check(Party.are_neighbours("front", "left") and not Party.are_neighbours("left", "right"), "neighbours")


func test_challenge_and_shove() -> void:
	var b := field_with("mixed", 4, [foe("rusher", 17, 20, 90), foe("rusher", 20, 17.5), foe("apex", 23, 20, 270)])
	var brask := member(b, "Brask")
	hunt(b)
	brask.order = {type = "power", id = "challenge"}
	b._use_power(brask)
	check(b.creatures.all(func(c: Creature) -> bool: return c.taunted_by == brask), "all three are challenged")
	var side := b.creatures[0]
	check(not b._is_in_place(side), "the one at the side has to come round")
	b._creature_turn(side)
	for i in 200:
		if b._acting != null:
			b._continue_creature(0.05)
	check(b.party.zone_facing(side.pos) == "front", "and does")
	check(side.taunted_by == null, "for one turn")
	var front := b.creatures[1]
	front.pos = Vector2(20, 17.5)
	side.pos = Vector2(5, 5)
	brask.order = {type = "power", id = "shove", target = front}
	b._use_power(brask)
	check(absf(front.pos.y - 13.5) < 0.2, "a shove sends it back 4 m (%.1f)" % front.pos.y)
	b.creatures[2].pos = Vector2(20, 17)
	var energy := brask.energy
	brask.order = {type = "power", id = "shove", target = b.creatures[2]}
	b._use_power(brask)
	check(b.creatures[2].pos == Vector2(20, 17) and brask.energy == energy, "an Apex doesn't budge, which costs nothing")


func test_light_feet() -> void:
	var b := field_with("hunters", 1, [foe("rusher", 20, 5)])
	hunt(b)
	var light := b.party.members.filter(func(m: Member) -> bool: return m.character.job == "skirmisher")
	b.set_movers(6)
	check(not light.any(func(m: Member) -> bool: return m.forfeited), "Skirmishers can act after an 11 m move")
	check(b.party.members.any(func(m: Member) -> bool: return m.forfeited), "others can't")
	b.set_movers(8)
	check(light.all(func(m: Member) -> bool: return m.forfeited), "a full move costs them too")
	b.set_movers(0)
	var c := b.creatures[0]
	c.pos = Vector2(20, 17.7)
	var vex: Member = light[0]
	vex.zone = "rear"
	vex.order = {type = "zone", zone = "right"}
	b._member_turn(vex)
	check(vex.zone == "right" and vex in b._waiting, "changing zone leaves it ready to attack")


func test_lunge_opportunist_and_pin() -> void:
	var b := field_with("hunters", 4, [foe("rusher", 20, 17.7)])
	hunt(b)
	var c := b.creatures[0]
	c.hp = 1000
	c.max_hp = 1000
	b.rules.max_hit = 100
	b.rules.min_hit = 100
	var vex := member(b, "Vex")
	vex.zone = "center"
	check(not b.assess_attack(vex, c).ok and b.assess_attack(vex, c, b.data.powers.lunge).ok, "a lunge reaches from the center")
	vex.order = {type = "power", id = "lunge", target = c}
	b._use_power(vex)
	check(c.hp < 1000 and vex.energy == vex.max_energy - 2, "and hits")
	vex.zone = "front"
	vex.weapon = {range = "close", damage = [10, 10]}
	var expected := 10 + vex.damage_bonus
	for behind: bool in [false, true]:
		c.facing = 0.0 if behind else PI
		c.hp = 1000
		vex.energy = 10
		vex.order = {type = "power", id = "opportunist", target = c}
		b._use_power(vex)
		check(c.hp == 1000 - (expected * (2 if behind else 1) - 1), "opportunist, %s" % ["behind" if behind else "in front"])
		check(vex.energy == (7 if behind else 10), "which only costs energy when it works")
	var ash := member(b, "Ash")
	ash.order = {type = "power", id = "pin", target = c}
	b._use_power(ash)
	check(c.slowed == 0.5, "a pinned creature is slowed")
	b._creature_turn(c)
	check(b._allowance == c.move / 2 and c.slowed == 1.0, "for one move")


func test_steady_and_living_cover() -> void:
	var b := field([{rect = [17, 12, 6, 0.8], height = 1.1}], [foe("shooter", 20, 11)])
	var c := b.creatures[0]
	var still: float = b.assess_attack(member(b, "Wren"), c).chance
	b.moved = 1.0
	check(is_equal_approx(b.assess_attack(member(b, "Wren"), c).chance, still - 20), "holding still beats a step of cover")
	var open := field([], [foe("shooter", 20, 11), foe("rusher", 20, 17.7)])
	var shooter := open.creatures[0]
	var covered: float = open.assess_strike(shooter, member(open, "Sio")).chance
	member(open, "Brask").zone = "rear"
	check(is_equal_approx(open.assess_strike(shooter, member(open, "Sio")).chance, covered + 20), "a Korr in front gives cover")
	member(open, "Brask").zone = "front"
	var front: float = open.assess_strike(shooter, member(open, "Ione")).chance
	member(open, "Brask").hp = 0
	check(is_equal_approx(open.assess_strike(shooter, member(open, "Ione")).chance, front), "but not to its own zone")


func test_overwatch() -> void:
	# A wall hides the rusher until it comes round the end.
	var b := field_with("wall", 2, [foe("rusher", 12, 10, 90)], [{rect = [0, 14, 17, 1], height = 4}])
	hunt(b)
	var c := b.creatures[0]
	c.hp = 200
	b.rules.max_hit = 100
	b.rules.min_hit = 100
	var pell := member(b, "Pell")
	pell.order = {type = "power", id = "overwatch"}
	b._use_power(pell)
	check(pell.watching and pell.watched.is_empty(), "nothing in view yet")
	c.last_known = b.party.pos
	c.path = b.terrain.find_path(c.pos, Vector2(20, 17), c.radius)
	b._acting = c
	b._allowance = 30.0
	var shot_at := Vector2.ZERO
	for i in 100:
		if b._acting != null and shot_at == Vector2.ZERO:
			b._continue_creature(0.05)
			if c.hp < 200:
				shot_at = c.pos
	check(shot_at != Vector2.ZERO and shot_at.y < 16, "it is shot on the way (%s)" % shot_at)
	check(not pell.watching and not c.path.is_empty(), "once, and it keeps coming")
	pell.order = {type = "power", id = "overwatch"}
	pell.energy = 10
	b._use_power(pell)
	check(c in pell.watched, "one already in view doesn't set it off")


func test_decoy() -> void:
	var wall := [{rect = [0, 14, 30, 1], height = 4}]
	var b := field_with("wall", 2, [foe("rusher", 10, 6, 0), foe("rusher", 13, 6, 0), foe("flanker", 16, 6, 0)], wall)
	b.party.pos = Vector2(34, 20)
	b.party.noise = 0
	var sarn := member(b, "Sarn")
	var place := Vector2(34, 8)
	check(b.assess_area(sarn, "decoy", place).ok, "it can be thrown past the wall's end")
	b._decoy({noise = 40.0}, place)
	check(b.creatures[0].state == Creature.State.AWARE and b.creatures[2].state == Creature.State.IDLE,
			"it wakes creatures, but not flankers")
	var start := b.creatures[0].pos.distance_to(place)
	for i in 60:
		if b.mode == Battle.Mode.EXPLORE:
			b.tick(0.05)
	var left := b.creatures[0].pos.distance_to(place)
	check(left < start - 10.0, "and they go to look (%.1f m closer)" % (start - left))
	var seen := field_with("wall", 2, [foe("rusher", 20, 10)])
	hunt(seen)
	seen.creatures[0].last_known = seen.party.pos
	seen._decoy({noise = 40.0}, Vector2(5, 5))
	check(seen.creatures[0].last_known == seen.party.pos, "one that sees the party isn't fooled")


func test_widen_and_strength() -> void:
	var b := field_with("wall", 4, [foe("rusher", 20, 10), foe("rusher", 24.5, 10)])
	var sarn := member(b, "Sarn")
	sarn.energy = 20
	check(b.assess_area(sarn, "frag", Vector2(20, 10)).creatures.size() == 1, "a normal blast catches one")
	var wide := b.assess_area(sarn, "frag", Vector2(20, 10), true)
	check(wide.creatures.size() == 2 and wide.power.cost == 8, "a widened one both, for 3 more energy")
	check(b.data.powers.frag.cost == 5, "the original stays as it was")
	check(b.power_for(member(b, "Hale"), "frag", true).cost == 5, "only Channelers can widen")
	check(is_equal_approx(sarn.character.power_strength(b.data.powers.frag), 1.0 + sarn.character.skill("force") / 200.0),
			"Force makes powers stronger")


func test_keen_ears() -> void:
	for deaf: bool in [false, true]:
		var b := field_with("hunters", 1, [foe("prowler", 20, 38, 0)])
		b.party.deafened = 100.0 if deaf else 0.0
		b._make_aware(b.creatures[0])
		for i in 600:
			if b.mode == Battle.Mode.EXPLORE:
				b.tick(0.05)
		check(b.in_combat() and b.ambushed == deaf, "Vesh hear a prowler coming, %s" % ["but not when deafened" if deaf else "so no ambush"])
	var round_corner := field_with("hunters", 1, [foe("prowler", 17.5, 13, 90)], [{rect = [10, 15, 9, 1], height = 4}])
	round_corner._make_aware(round_corner.creatures[0])
	for i in 600:
		if round_corner.mode == Battle.Mode.EXPLORE:
			round_corner.steer(Vector2(0, 1) if round_corner.party.pos.y > 14 else Vector2.ZERO, 0, false, 0.05)
			round_corner.tick(0.05)
	check(round_corner.in_combat() and not round_corner.ambushed, "nor can one waiting round a corner")


## Plays the Luring room with one party and adds up what happened.
func fight_the_pack(party: String, battle_seed: int, totals: Dictionary) -> void:
	var data := GameData.new()
	var b := Battle.new(data, battle_seed, data.make_party(party, 4))
	b.effect.connect(func(kind: String, info: Dictionary) -> void:
		if kind == "hit" and info.target is Creature:
			totals["area" if info.area else "weapon"] += info.amount)
	# The wall waits in the hall beside the door. The hunters walk in.
	b.party.pos = Vector2(42, 12) if party == "hunters" else Vector2(46, 22.5)
	b.party.facing = 0.0 if party == "hunters" else -PI / 2
	var pack := b.creatures.filter(func(c: Creature) -> bool: return c.group == "Luring")
	for c: Creature in pack:
		b._make_aware(c)
	for i in 20000:
		match b.mode:
			Battle.Mode.ORDERS:
				Pilot.orders(b, party)
				b.confirm_orders()
				totals.rounds += 1
			Battle.Mode.STEER:
				var goal := Pilot.destination(b)
				for step in 40:
					walk_to(b, goal, true, 0.05)
				Pilot.face(b)
				totals.moved += b.moved
				b.end_party_move()
			_:
				b.tick(0.05)
		if b.party.living().is_empty() or not pack.any(func(c: Creature) -> bool: return c.is_up()):
			break
	totals.wins += 0 if pack.any(func(c: Creature) -> bool: return c.is_up()) else 1
	for m in b.party.members:
		totals.hurt += m.max_hp - m.hp


## What step 3 is for: two parties play the same fight differently.
func test_two_parties_play_differently() -> void:
	var results: Dictionary = {}
	for party: String in ["wall", "hunters"]:
		var totals := {wins = 0, rounds = 0, moved = 0.0, area = 0.0, weapon = 0.0, hurt = 0.0}
		for battle_seed in range(1, 11):
			fight_the_pack(party, battle_seed, totals)
		totals.area_share = totals.area / (totals.area + totals.weapon)
		print("  %s: won %d of 10, %.1f rounds, moved %.0f m, %d%% area damage, lost %d health per fight" % [party,
				totals.wins, totals.rounds / 10.0, totals.moved / 10, totals.area_share * 100, totals.hurt / 10])
		check(totals.wins >= 8, "%s can win" % party)
		results[party] = totals
	check(results.wall.area_share > 0.6 and results.hunters.area_share < 0.5, "one relies on area powers, the other doesn't")
	check(results.hunters.moved > 20.0 and results.wall.moved == 0.0, "and only one keeps moving")
