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
		start = {room = "test", pos = [20, 20], facing_degrees = 0},
		rooms = [{name = "test", size = [40, 40], boxes = boxes, creatures = creatures}]}
	return Battle.new(data, 7)


## The real arena, with the party in one of its rooms.
func in_room(room_name: String, battle_seed: int) -> Battle:
	var b := Battle.new(GameData.new(), battle_seed)
	b.enter_room(room_name)
	return b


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
	check(near.members.size() == 3, "a near blast catches the front zone only")
	var hit := {target = member(b, "Brask"), visible = 3}
	var power := {damage = [23, 23]}
	b._area_damage(power, hit, b.rules.friendly_fire)
	check(member(b, "Brask").hp == 60 - 16, "friendly fire is 80% after armour")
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
	check(range(8).all(func(i: int) -> bool: return by_speed[i].forfeited == (i < 4)), "the slowest give up turns")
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
	check(b.party.members.filter(func(m: Member) -> bool: return m.defending).size() == 4, "the other four act")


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
			var could := b.targeting.pick_target(c) != null
			b.confirm_orders()
			run(b)
			if could:
				engaged = true
				moved += before.distance_to(c.pos)
		check(engaged and moved < 0.01, "%s stays once in reach (moved %.1f m)" % [kind, moved])


## A battle in progress where everyone in the party defends and can't go down.
func siege(creatures: Array, boxes: Array = []) -> Battle:
	var b := field(boxes, creatures)
	for m in b.party.members:
		m.hp = 10000
		m.max_hp = 10000
	for c in b.creatures:
		b._make_aware(c)
	b.start_combat()
	return b


func play_round(b: Battle) -> void:
	for m in b.party.members:
		m.order = {type = "defend"}
	b.confirm_orders()
	run(b)


func test_enemies_keep_their_target() -> void:
	for kind: String in ["rusher", "shooter"]:
		var b := siege([foe(kind, 20, 17.7 if kind == "rusher" else 10.0)])
		var c := b.creatures[0]
		play_round(b)
		var first := c.target
		check(first != null, "%s: attacks someone" % kind)
		var changes := 0
		for i in 8:
			play_round(b)
			changes += 1 if c.target != first else 0
		check(changes == 0, "%s: stays with its target" % kind)
		first.hp = 0
		play_round(b)
		check(c.target != null and c.target != first and c.target.is_up(), "%s: picks another when it goes down" % kind)
	var turned := siege([foe("rusher", 20, 17.7)])
	play_round(turned)
	turned.party.facing = PI
	play_round(turned)
	check(turned.creatures[0].target == member(turned, "Wren"), "and when it is out of reach")


func test_only_lures_make_shooters_pick_the_closest() -> void:
	var zones: Dictionary = {}
	var lured_zones: Dictionary = {}
	for battle_seed in range(1, 21):
		var b := siege([foe("shooter", 20, 10)])
		var c := b.creatures[0]
		b.rng.seed = battle_seed
		c.target = null
		play_round(b)
		zones[c.target.zone] = true
		c.target = member(b, "Wren")
		b.targeting.throw_lure(Vector2(20, 11))
		play_round(b)
		lured_zones[c.target.zone] = true
	check(zones.size() > 1, "a shooter picks from every zone it can hit: %s" % [zones.keys()])
	check(lured_zones.keys() == ["front"], "at a lure it drops its target for the closest: %s" % [lured_zones.keys()])


func test_challenge() -> void:
	var b := siege([foe("rusher", 20, 17.7), foe("rusher", 20, 2)])
	var near := b.creatures[0]
	var wren := member(b, "Wren")
	play_round(b)
	b.creatures[1].pos = Vector2(20, 2)
	check(b.targeting.challenge(wren, b.living_creatures()) == 1, "only those within 8 m are challenged")
	for i in 2:
		play_round(b)
	check(near.target == wren and b.party.zone_facing(near.pos) == "rear", "it walks round to the challenger")
	check(near.challenges.is_empty(), "the challenge ends with its turn")
	for i in 3:
		play_round(b)
	check(near.target == wren, "it stays on the challenger")
	b.targeting.challenge(member(b, "Brask"), b.living_creatures())
	b.targeting.update(near)
	check(near.draw.member == member(b, "Brask"), "a new challenge takes over")
	b.targeting.end_turn(near)
	member(b, "Brask").hp = 0
	b.targeting.update(near)
	check(near.draw == null, "nobody stays on a challenger who is down")


func test_priority_of_draws() -> void:
	var b := siege([foe("rusher", 20, 14), foe("shooter", 22, 14), foe("rusher", 18, 14)])
	var c := b.creatures[0]
	b.creatures[2].living = false
	var kesh := member(b, "Kesh")
	kesh.scented = true
	b._begin_round()
	check(c.draw.kind == "scent" and c.draw.member == kesh, "the scent draws those who rush")
	check(b.creatures[1].draw == null, "but not those who shoot")
	check(b.creatures[2].draw == null, "or machines")
	b.targeting.throw_lure(Vector2(24, 10))
	b.targeting.challenge(member(b, "Marl"), b.living_creatures())
	b.targeting.update(c)
	check(c.draw.kind == "challenge", "a challenge beats a lure")
	b.targeting.end_turn(c)
	b.targeting.update(c)
	check(c.draw.kind == "lure", "after it the lure wins, not the challenger")
	b.targeting.end_turn(b.creatures[1])
	b.targeting.update(b.creatures[1])
	check(b.creatures[1].draw.kind == "lure", "lures draw shooters too")
	b.targeting.update(b.creatures[2])
	check(b.creatures[2].draw.kind == "challenge", "but a machine is only drawn by the challenge")
	for i in 3:
		b._begin_round()
		check(c.draw.kind == "lure", "the lure works in round %d after the throw" % (i + 1))
	b._begin_round()
	check(c.draw.kind == "scent", "then the scent draws it again")
	kesh.hp = 0
	b.targeting.update(c)
	check(c.draw == null, "but only while the scented character stands")
	b.targeting.throw_lure(Vector2(20, 8))
	c.rounds_lost = 1
	b.targeting.update(c)
	check(c.draw == null, "those who are searching ignore lures")


func test_closest_of_equal_draws() -> void:
	var b := siege([foe("rusher", 20, 10)])
	var c := b.creatures[0]
	b.targeting.throw_lure(Vector2(26, 10))
	b.targeting.throw_lure(Vector2(17, 10))
	b.targeting.update(c)
	check(c.draw.spot == Vector2(17, 10), "goes to the closest lure")
	c.pos = Vector2(25, 10)
	b.targeting.update(c)
	check(c.draw.spot == Vector2(17, 10), "and doesn't change its mind on the way")
	b.targeting.throw_lure(Vector2(33, 10))
	b.targeting.update(c)
	check(c.draw.spot == Vector2(26, 10), "until a new lure makes it look again")
	b.targeting.throw_lure(Vector2(25, 11))
	b.targeting.update(c)
	check(c.draw.spot == Vector2(25, 11), "which it goes to if it is closest")
	c.pos = Vector2(20, 14)
	b.targeting.challenge(member(b, "Wren"), b.living_creatures())
	b.targeting.challenge(member(b, "Ione"), b.living_creatures())
	b.targeting.challenge(member(b, "Sio"), b.living_creatures())
	b.targeting.update(c)
	check(c.draw.member == member(b, "Ione"), "the closest challenger wins")


func test_enemies_at_a_lure() -> void:
	var foes: Array = []
	for i in 6:
		foes.append(foe("rusher", 15 + i * 2, 12))
	var b := siege(foes)
	b.targeting.throw_lure(Vector2(20, 9))
	for i in 3:
		play_round(b)
	var clump := b.assess_area(member(b, "Wren"), "frag", Vector2(20, 9))
	check(clump.creatures.size() == 6, "the pack gathers at a distant lure (%d of 6)" % clump.creatures.size())
	check(b.party.members.all(func(m: Member) -> bool: return m.hp == m.max_hp), "and can't hurt anyone from there")
	for i in 4:
		play_round(b)
	check(b.party.members.any(func(m: Member) -> bool: return m.hp < m.max_hp), "once it runs out they attack again")

	var close := siege([foe("rusher", 20, 12), foe("shooter", 24, 12)])
	close.targeting.throw_lure(Vector2(20, 17.7))
	for i in 3:
		play_round(close)
	check(close.creatures.all(func(c: Creature) -> bool: return c.pos.distance_to(Vector2(20, 17.7)) < 2), "both go to a lure nearby")
	check(close.creatures.all(func(c: Creature) -> bool: return c.target != null), "and attack whoever is in reach")


func test_scent_brings_rushers_round() -> void:
	var b := siege([foe("rusher", 20, 12)])
	member(b, "Wren").scented = true
	for i in 3:
		play_round(b)
	check(b.creatures[0].target == member(b, "Wren"), "a rusher goes round to the scented character")
	var center := siege([foe("rusher", 20, 12)])
	member(center, "Sio").scented = true
	for i in 3:
		play_round(center)
	check(center.creatures[0].target != null and center.creatures[0].target != member(center, "Sio"),
			"it attacks someone else when the scented one is out of reach")
	member(center, "Wren").hp = 0
	for i in 3:
		play_round(center)
	check(center.creatures[0].target == member(center, "Sio"), "and comes in through a side with nobody standing")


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


## Back away from the guards step by step, letting them catch up, then fight on
## well past their leash: none of them may walk out on it.
func test_guards_finish_a_fight() -> void:
	for battle_seed in range(1, 9):
		var b := in_room("Guards", battle_seed)
		b.party.pos = Vector2(30, 23)
		b.party.facing = 0
		var guards := b.creatures
		for c: Creature in guards:
			b._make_aware(c)
		b.start_combat()
		var stand := Vector2(30, 52)
		var left := 0
		var farthest := 0.0
		for i in 22:
			for m in b.party.members:
				m.order = {type = "defend"}
				m.hp = m.max_hp
			b.set_movers(2 if i % 2 == 0 and i > 1 and b.party.pos.distance_to(stand) > 1 else 0)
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
			var b := in_room("Luring", battle_seed)
			b.party.pos = Vector2(30, 22)
			b.party.facing = 0.0 if turn_based else PI
			for c in b.creatures:
				b._make_aware(c)
			var route: Array[Vector2] = [Vector2(30, 31), Vector2(40, 32.5)]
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
						var arrived := b.party.pos.distance_to(Vector2(40, 32.5)) < 1
						b.set_movers(0 if arrived else 8)
						b.confirm_orders()
						if waited > 7:
							break
					_:
						b.tick(0.05)
				best = maxi(best, b.creatures.filter(func(c: Creature) -> bool:
						return c.pos.y > 29).size())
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
	b.party.pass_time(41)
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
	var b := Battle.new(GameData.new(), 1)
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var wrong := 0
	for i in 20000:
		var t := b.rooms[i % b.rooms.size()].terrain
		var from := Vector3(random.randf_range(0.1, t.size.x - 0.1), 1.5, random.randf_range(0.1, t.size.y - 0.1))
		var to := from + Vector3(random.randf_range(-25, 25), random.randf_range(-1.2, 0.2), random.randf_range(-25, 25))
		var slow := not t.boxes.any(func(box: AABB) -> bool: return box.intersects_segment(from, to) != null)
		if slow != t.line_clear(from, to):
			wrong += 1
	check(wrong == 0, "%d of 20000 lines differ" % wrong)


## How far away a Fenn trained to hide its smell will be noticed.
const TRAINED_SCENT := 20.0


## Every room must be playable: nobody starts in a wall, everyone can be reached,
## and nobody notices the party as it arrives.
func test_rooms() -> void:
	var hub := Battle.new(GameData.new(), 1)
	check(hub.room.name == "Hub" and hub.rooms.size() == 11, "a hub and ten rooms")
	check(hub.creatures.is_empty(), "nothing lives in the hub")
	check(hub.room.teleporters.size() == 10, "it leads to all ten")
	for teleporter in hub.room.teleporters:
		var b := in_room(teleporter.to, 1)
		check(b.room.name == teleporter.to, "%s can be entered" % teleporter.to)
		check(b.room.way_from(hub.room).to == "Hub", "%s leads back to the hub" % b.room.name)
		for c in b.creatures:
			var who := "%s in %s" % [c.name, b.room.name]
			check(not b.terrain.hits_circle(c.pos, c.radius), "%s starts clear of walls" % who)
			var path := b.terrain.find_path(b.party.pos, c.pos, c.radius)
			check(not path.is_empty() and path[-1].distance_to(c.pos) < 0.1, "%s can be reached" % who)
		for i in 200:
			b.tick(0.05)
		check(b.mode == Battle.Mode.EXPLORE and not b._any_hunting(), "arriving in %s wakes nobody" % b.room.name)


## Rooms leave space to come from well outside a trained Fenn's scent, cross into
## it on foot, and go past beyond its edge.
func test_rooms_are_big_enough_for_scent() -> void:
	for room in Battle.new(GameData.new(), 1).rooms:
		if room.creatures.all(func(c: Creature) -> bool: return c.is_dummy()):
			continue
		var gap := func(place: Vector2) -> float:
			return room.creatures.map(func(c: Creature) -> float: return c.pos.distance_to(place)).min()
		var arrival: float = gap.call(room.teleporters[0].arrival())
		check(arrival >= TRAINED_SCENT + 8, "%s: arrives %.0f m from the nearest enemy" % [room.name, arrival])
		var outside := 0
		var total := 0
		for x in range(1, int(room.terrain.size.x)):
			for y in range(1, int(room.terrain.size.y)):
				if not room.terrain.hits_circle(Vector2(x, y), 0.4):
					total += 1
					outside += 1 if gap.call(Vector2(x, y)) > TRAINED_SCENT else 0
		var share := float(outside) / total
		print("  %s: arrives at %.0f m, %.0f%% of the floor is out of scent" % [room.name, arrival, share * 100])
		check(share > 0.3 and share < 0.8, "%s has plenty of floor on both sides of the edge" % room.name)


func test_teleporters() -> void:
	var b := Battle.new(GameData.new(), 1)
	var arrivals := [0]
	b.entered_room.connect(func() -> void: arrivals[0] += 1)
	var step_on := func() -> void:
		b.party.pos = b.room.teleporters[0].pos
		b.tick(0.05)
	step_on.call()
	check(b.room.name == "Sneaking" and b.creatures.size() == 3, "stepping on a pad leads to its room")
	for i in 100:
		b.tick(0.05)
	check(arrivals[0] == 1, "the party stays there")
	b.creatures[0].hp = 0
	b._make_aware(b.creatures[1])
	b.creatures[1].pos = Vector2(5, 5)
	var brask := b.party.members[0]
	var dov := member(b, "Dov")
	brask.order = {type = "attack", target = b.creatures[1]}
	brask.hp = 5
	brask.zone = "rear"
	dov.energy = 0
	b.party.deafened = 20
	b.party.revealing = 20
	step_on.call()
	check(b.room.name == "Hub" and b.party.pos.distance_to(Vector2(8, 5)) < 0.1, "and comes back out where it went in")
	check(brask.order.target == null, "nobody aims at a creature in another room")
	check(brask.hp == brask.max_hp and dov.energy == dov.max_energy and brask.zone == "front", "coming back restores the party")
	check(b.party.deafened == 0 and b.party.revealing == 0, "and ends its effects")
	step_on.call()
	check(b.creatures.size() == 3 and b.creatures.all(func(c: Creature) -> bool:
			return c.pos == c.home and c.hp == c.max_hp and c.state == Creature.State.IDLE),
			"everyone in the room is back, the dead included")
	b.start_combat()
	b.party.pos = b.room.teleporters[0].pos
	for i in 5:
		b.confirm_orders()
		run(b)
	b.tick(0.05)
	check(b.mode == Battle.Mode.EXPLORE and b.room.name == "Sneaking", "a fight on a pad doesn't set it off, nor does its end")


func test_clearing_a_room() -> void:
	var b := in_room("Apex", 1)
	b.start_combat()
	b.confirm_orders()
	b.creatures[0].hp = 0
	run(b)
	check(b.mode == Battle.Mode.EXPLORE and b.round_number == 1, "clearing a room ends the fight at once")


## Whatever is loud, smelly or alarming in one room stays there, at any range.
func test_nothing_leaves_a_room() -> void:
	var b := in_room("Luring", 1)
	b.rules.alert_radius = 1000.0
	b.rules.draws.lure.radius = 1000.0
	b.rules.noise.fight = 1000.0
	b.rules.noise.still = 1000.0
	member(b, "Wren").scented = true
	b._notice_all()
	b.start_combat()
	for i in 4:
		b.targeting.throw_lure(Vector2(30, 32))
		b.party.noise = 1000.0
		play_round(b)
	check(b.creatures.all(func(c: Creature) -> bool: return c.draw != null and c.draw.kind == "lure"),
			"the whole room goes for the lure")
	for room in b.rooms:
		if room != b.room:
			check(room.creatures.all(func(c: Creature) -> bool:
				return c.state == Creature.State.IDLE and c.draw == null and c.pos == c.home),
				"%s doesn't notice" % room.name)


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
	var b := in_room("Cover", 11)
	var c := b.creatures[0]
	c.state = Creature.State.AWARE
	var seen := 0
	var unfair := 0
	for i in 20000:
		c.pos = Vector2(b.rng.randf_range(10, 50), b.rng.randf_range(8, 48))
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
		var b := in_room(["Sneaking", "Cover", "Luring", "Flankers", "Quiet hunters", "Apex"][battle_seed - 1], battle_seed)
		b.party.pos = Vector2(30, 33.5)
		for c in b.creatures:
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
			elif b.mode == Battle.Mode.LOST:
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
		var b := in_room("Luring", battle_seed)
		# Outside, beside the mouth of the passage.
		b.party.pos = Vector2(34, 32.5)
		for c in b.creatures:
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
