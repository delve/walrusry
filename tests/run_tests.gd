extends SceneTree
## Run with: godot --headless --path . --script tests/run_tests.gd

var _failures := 0
var _checks := 0


func _init() -> void:
	for method in get_method_list():
		if method.name.begins_with("test_"):
			print(method.name)
			call(method.name)
	print("%d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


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
	var low := b.assess_attack(wren, b.creatures[0])
	check(low.visible in [1, 2], "a low wall hides part of the target")
	b.terrain.boxes.clear()
	var open := b.assess_attack(wren, b.creatures[0])
	check(open.visible == 3 and is_equal_approx(open.chance - low.chance, (3 - low.visible) * 20.0),
			"each hidden point costs 20")
	b.terrain.boxes.append(AABB(Vector3(17, 0, 12), Vector3(6, 4, 1)))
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
	var gone := b.party.members.filter(func(m: Member) -> bool: return m.gone).size()
	check(gone > 0 and gone < 8, "it comes in the middle of the order")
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
	check(not waiting.is_empty() and waiting.all(func(m: Member) -> bool: return not m.forfeited),
			"characters still to come get their turns back")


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
	b.terrain.boxes.append(AABB(Vector3(0, 0, 14), Vector3(40, 4, 1)))
	b.terrain._grids.clear()
	for i in 6:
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
	check(not b.senses_party(c), "an exposed flank isn't noticed")
	b.party.pos.x = 21.5
	check(b.senses_party(c), "stepping out is noticed")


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
	check(b.mode == Battle.Mode.ORDERS and b.has_clear_line(c), "combat starts once it is in the open")


func test_combat_starts_on_sight() -> void:
	var b := field([], [foe("rusher", 20, 4, 0)])
	b.tick(0.05)
	check(b.mode == Battle.Mode.EXPLORE, "a creature that hasn't noticed you starts nothing")
	b._make_aware(b.creatures[0])
	b.tick(0.05)
	check(b.mode == Battle.Mode.ORDERS, "a hunter in view starts combat")


func test_ambush_from_behind() -> void:
	for kind: String in ["rusher", "shooter"]:
		var b := field([], [foe(kind, 20, 38, 0)])
		var c := b.creatures[0]
		b._make_aware(c)
		b.tick(0.05)
		check(b.mode == Battle.Mode.EXPLORE, "%s: far behind isn't seen" % kind)
		for i in 400:
			if b.mode == Battle.Mode.EXPLORE:
				b.tick(0.05)
		var distance := c.pos.distance_to(b.party.pos)
		var limit := 12.0 if kind == "shooter" else 6.0
		check(b.mode == Battle.Mode.ORDERS and distance <= limit and distance > limit - 1,
				"%s: combat starts just before it can strike (%.1f m)" % [kind, distance])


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
	b._noise = b.rules.noise.run
	check(b.senses_party(c), "running is heard 8 m away in the open")
	b.terrain.boxes.append(AABB(Vector3(10, 0, 14), Vector3(20, 1.1, 1)))
	check(b.senses_party(c), "a low wall doesn't muffle it")
	b.terrain.boxes.append(AABB(Vector3(10, 0, 14), Vector3(20, 4, 1)))
	check(not b.senses_party(c), "a tall wall does")
	c.pos.y = 13.4
	b.party.pos.y = 16.5
	check(b.senses_party(c), "close by, it is heard through the wall")


func test_player_can_always_look_back() -> void:
	var b := Battle.new(GameData.new(), 11)
	var c := b.creatures[0]
	c.state = Creature.State.AWARE
	var seen := 0
	var unfair := 0
	for i in 20000:
		c.pos = Vector2(b.rng.randf_range(1, 59), b.rng.randf_range(1, 43))
		b.party.pos = c.pos + Vector2.from_angle(b.rng.randf() * TAU) * b.rng.randf_range(2, 17)
		if b.terrain.hits_circle(c.pos, c.radius) or b.terrain.hits_circle(b.party.pos, 0.4):
			continue
		if b._sees(c):
			seen += 1
			var view := Vector3(b.party.pos.x, 1.75, b.party.pos.y)
			if b.terrain.visible_points(view, c.pos, c.height) == 0:
				unfair += 1
	check(seen > 1000 and unfair == 0, "seen by %d, %d of them hidden from the player" % [seen, unfair])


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
		b.party.pos = Vector2(33, 36)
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
		b.party.pos = Vector2(13, 36)
		for c in b.creatures:
			if c.group == "pack":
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
