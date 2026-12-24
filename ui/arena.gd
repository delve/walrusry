extends Node3D
## The playable arena: draws the battle, reads input and hosts the HUD.
## All rules live in core/battle.gd.

const MEMBER_COLORS := {
	"front": Color("e0a458"), "left": Color("7fb069"), "right": Color("5fa8a0"),
	"rear": Color("b089c9"), "center": Color("e6e1c5"),
}
const SPEEDS: Array[float] = [1.0, 2.0, 4.0]

var battle: Battle
var selected: Member
## Power being aimed, or "" while picking an attack target.
var aiming := ""
## Channelers: widen the next area power.
var widening := false
var overhead := false
var speed_index := 0
var hovered: Creature
var aim_point := Vector2.ZERO
## Who the aimed area would touch, as Battle.assess_area() returns it, or empty.
var aimed_area: Dictionary = {}

var _camera := Camera3D.new()
var _look := 0.0
var _zoom := 20.0
## 1 while the camera glides between views, falling to 0.
var _glide := 0.0
var _was_overhead := false
## Creatures in view this frame.
var _visible_now: Dictionary = {}
var _hud: Hud
var _screen: CharacterScreen
var _bodies := Node3D.new()
var _creature_nodes: Dictionary = {}
var _member_nodes: Dictionary = {}
var _party_node := Node3D.new()
var _area_mesh := MeshInstance3D.new()
var _target_ring: MeshInstance3D
var _highlight: StandardMaterial3D


func _ready() -> void:
	_build_light()
	add_child(_camera)
	_camera.fov = 75
	add_child(_bodies)
	add_child(_area_mesh)
	_area_mesh.material_override = _flat(Color(1.0, 0.55, 0.15, 0.35))
	_highlight = _flat(Color(1.0, 0.75, 0.1, 0.55))
	_hud = Hud.new()
	add_child(_hud)
	_hud.setup(self)
	_screen = CharacterScreen.new()
	add_child(_screen)
	_screen.setup(GameData.new())
	_screen.visible = false
	_screen.finished.connect(_on_screen_finished)
	restart()
	make_new_party()


## Back to character creation. The rooms reset once the new party starts.
func make_new_party() -> void:
	aiming = ""
	_screen.open_new()


func show_characters() -> void:
	if battle.mode == Battle.Mode.EXPLORE and not _screen.visible:
		aiming = ""
		for m in battle.party.members:
			m.character.zone = m.zone
		_screen.open_party(_characters(), battle.party.members.find(selected))


func _on_screen_finished() -> void:
	if _screen.creating:
		restart(_screen.characters)
	else:
		for m in battle.party.members:
			m.refresh()


func _characters() -> Array[Character]:
	var characters: Array[Character] = []
	for m in battle.party.members:
		characters.append(m.character)
	return characters


## Resets every room. The same characters go on, with all they have learned,
## unless others are given.
func restart(characters: Array[Character] = []) -> void:
	if characters.is_empty() and battle != null:
		for m in battle.party.members:
			m.character.zone = m.zone
		characters = _characters()
	for child in _bodies.get_children():
		child.queue_free()
	_creature_nodes.clear()
	_member_nodes.clear()
	var had := battle != null
	var friendly_fire: float = battle.rules.friendly_fire if had else 0.8
	battle = Battle.new(GameData.new(), 0, characters)
	battle.rules.friendly_fire = friendly_fire
	battle.logged.connect(_hud.add_line)
	battle.effect.connect(_on_effect)
	selected = battle.party.members[0]
	aiming = ""
	hovered = null
	_look = 0.0
	_build_terrain()
	_build_party()
	for c in battle.creatures:
		_build_creature(c)
	_hud.battle_changed()


func _process(delta: float) -> void:
	if _screen.visible:
		return
	_steer(delta)
	var was := battle.mode
	# Small steps keep movement the same at every playback speed.
	var remaining := delta * (SPEEDS[speed_index] if battle.in_combat() else 1.0)
	while remaining > 0.0:
		battle.tick(minf(remaining, 1.0 / 30.0))
		remaining -= 1.0 / 30.0
		if battle.mode != was:
			break
	if battle.mode != was:
		_on_mode_changed()
	_visible_now.clear()
	for c in battle.living_creatures():
		if battle.senses.anyone_sees(c):
			_visible_now[c] = true
	_place_bodies(delta)
	_place_camera(delta)
	_update_aim()
	_hud.refresh()


func _on_mode_changed() -> void:
	aiming = ""
	if battle.mode == Battle.Mode.ORDERS:
		select_next(true)


# --- Input -------------------------------------------------------------------


func _steer(delta: float) -> void:
	var walk := Vector2(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_W)) - float(Input.is_key_pressed(KEY_S)))
	var turn := float(Input.is_key_pressed(KEY_E)) - float(Input.is_key_pressed(KEY_Q))
	if battle.mode == Battle.Mode.ORDERS:
		_look = wrapf(_look + turn * 2.4 * delta, -PI, PI)
		return
	if walk != Vector2.ZERO or turn != 0.0:
		_face_camera()
	battle.steer(walk, turn, Input.is_key_pressed(KEY_SHIFT), delta)


## The party turns to where the camera looks, never the other way round.
func _face_camera() -> void:
	if _look != 0.0 and battle.can_steer():
		battle.party.facing = wrapf(battle.party.facing + _look, -PI, PI)
		_look = 0.0


## Cones and lines are aimed with the camera itself, straight down its middle.
func aims_with_camera() -> bool:
	return aiming != "" and battle.data.powers[aiming].shape in ["cone", "line"]


## While aiming with the camera the mouse turns it freely. This runs before the
## HUD sees the event, because the hidden pointer may rest on a button.
func _input(event: InputEvent) -> void:
	if _screen.visible or not aims_with_camera():
		return
	if event is InputEventMouseMotion:
		_look = wrapf(_look + event.relative.x * 0.004, -PI, PI)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_click()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			aiming = ""
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		aiming = ""


func _unhandled_input(event: InputEvent) -> void:
	if _screen.visible:
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		_turn_by(event.relative.x * 0.005)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_click()
			MOUSE_BUTTON_WHEEL_UP:
				_zoom = maxf(8.0, _zoom - 2.0)
			MOUSE_BUTTON_WHEEL_DOWN:
				_zoom = minf(45.0, _zoom + 2.0)
	elif event is InputEventKey and event.pressed and not event.echo:
		_key(event.keycode)


func _turn_by(angle: float) -> void:
	if battle.can_steer():
		_face_camera()
		battle.party.facing = wrapf(battle.party.facing + angle, -PI, PI)
	else:
		_look = wrapf(_look + angle, -PI, PI)


func _key(key: Key) -> void:
	if key >= KEY_1 and key <= KEY_8:
		select(battle.party.members[key - KEY_1])
		return
	match key:
		KEY_SPACE: press_main()
		KEY_TAB: overhead = not overhead
		KEY_R: battle.set_rolling(not battle.rolling)
		KEY_T: speed_index = (speed_index + 1) % SPEEDS.size()
		KEY_F: give_order({type = "attack", target = null})
		KEY_G: give_order({type = "defend"})
		KEY_C: use_first_power()
		KEY_K: show_characters()
		KEY_V: toggle_wide()
		KEY_BRACKETLEFT: battle.set_movers(battle.movers - 1)
		KEY_BRACKETRIGHT: battle.set_movers(battle.movers + 1)
		KEY_ESCAPE: aiming = ""
		KEY_BACKSPACE:
			if battle.mode in [Battle.Mode.WON, Battle.Mode.LOST]:
				restart()


## The one big button: what it does depends on the moment.
func press_main() -> void:
	match battle.mode:
		Battle.Mode.EXPLORE:
			battle.start_combat()
			_on_mode_changed()
		Battle.Mode.ORDERS:
			battle.confirm_orders()
			aiming = ""
		Battle.Mode.RESOLVE:
			if battle.rolling:
				battle.set_rolling(false)
			else:
				battle.interrupt()
		Battle.Mode.STEER:
			battle.end_party_move()
		_:
			restart()


func select(m: Member) -> void:
	selected = m
	aiming = ""
	widening = false


func select_next(from_start := false) -> void:
	var members := battle.party.members
	var first := 0 if from_start else members.find(selected) + 1
	for i in range(first, members.size()):
		if battle.can_order(members[i]) and not members[i].forfeited:
			select(members[i])
			return


func can_command() -> bool:
	if not battle.can_order(selected):
		return false
	return battle.mode == Battle.Mode.ORDERS or battle.rolling


func give_order(order: Dictionary) -> void:
	if can_command():
		battle.set_order(selected, order)
		aiming = ""
		widening = false
		select_next()


func use_first_power() -> void:
	if not selected.powers.is_empty():
		choose_power(selected.powers[0])


func toggle_wide() -> void:
	if "widen" in selected.powers:
		widening = not widening


## The power being aimed, as the selected character would use it.
func aimed_power() -> Dictionary:
	return battle.power_for(selected, aiming, widening)


## Whether the power being aimed needs one enemy to be picked.
func aims_at_enemy() -> bool:
	return aiming != "" and battle.data.powers[aiming].shape in ["strike", "shove"]


## Powers that work in real time too, not just on the character's turn.
func works_exploring(id: String) -> bool:
	return battle.data.powers[id].shape in ["heal", "reveal", "decoy"]


func choose_power(id: String) -> void:
	if battle.data.powers[id].shape == "widen":
		toggle_wide()
		return
	var instant: bool = battle.data.powers[id].shape in ["reveal", "taunt", "overwatch"]
	var affordable := selected.energy >= float(battle.power_for(selected, id, widening).cost)
	if instant and works_exploring(id) and battle.mode == Battle.Mode.EXPLORE:
		battle.use_while_exploring(selected, {type = "power", id = id})
	elif instant and affordable:
		give_order({type = "power", id = id})
	elif instant:
		return
	elif battle.mode == Battle.Mode.EXPLORE and works_exploring(id):
		aiming = "" if aiming == id else id
	elif can_command() and affordable:
		aiming = "" if aiming == id else id


## A party card was clicked: heal that ally, or select them.
func pick_member(m: Member) -> void:
	if aiming != "" and battle.data.powers[aiming].shape == "heal":
		var order := {type = "power", id = aiming, ally = m}
		if battle.mode == Battle.Mode.EXPLORE:
			battle.use_while_exploring(selected, order)
			aiming = ""
		else:
			give_order(order)
	else:
		select(m)


func choose_zone(zone: String) -> void:
	if battle.mode == Battle.Mode.EXPLORE:
		battle.rearrange(selected, zone)
	elif zone == selected.zone:
		give_order({type = "attack", target = null})
	else:
		give_order({type = "zone", zone = zone})


func _click() -> void:
	if aiming != "" and battle.mode == Battle.Mode.EXPLORE and battle.data.powers[aiming].shape == "decoy":
		if battle.assess_area(selected, aiming, aim_point).ok:
			battle.use_while_exploring(selected, {type = "power", id = aiming, at = aim_point})
			aiming = ""
		return
	if not can_command():
		return
	if aiming == "":
		if hovered != null:
			give_order({type = "attack", target = hovered})
	elif aims_at_enemy():
		if hovered != null:
			give_order({type = "power", id = aiming, target = hovered})
	elif battle.data.powers[aiming].shape != "heal":
		if battle.assess_area(selected, aiming, aim_point, widening).ok:
			give_order({type = "power", id = aiming, at = aim_point, wide = widening})


# --- Aiming ------------------------------------------------------------------


func _update_aim() -> void:
	var with_camera := aims_with_camera()
	var mouse_mode := Input.MOUSE_MODE_CAPTURED if with_camera else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != mouse_mode:
		Input.mouse_mode = mouse_mode
	var mouse := get_viewport().get_mouse_position()
	var from := _camera.project_ray_origin(mouse)
	var dir := _camera.project_ray_normal(mouse)
	var showing: bool = aiming != "" and battle.data.powers[aiming].shape in ["blast", "cone", "line", "decoy"]
	hovered = null if showing else _creature_under(from, dir)
	if with_camera:
		var heading := Angles.to_dir(battle.party.facing + _look)
		aim_point = battle.party.pos + heading * battle.data.powers[aiming].range
	else:
		aim_point = _ground_under(from, dir)
	aimed_area = battle.assess_area(selected, aiming, aim_point, widening) if showing else {}
	_area_mesh.visible = showing
	if showing:
		_draw_area(aimed_area.power)
	_highlight_targets()
	var target := hovered
	if showing:
		target = null
	elif target == null and selected.order.type == "attack":
		target = selected.order.get("target")
	_target_ring.visible = target != null and target.is_up() and can_command() and _seen(target)
	if _target_ring.visible:
		_target_ring.position = Vector3(target.pos.x, 0.05, target.pos.y)
		_target_ring.scale = Vector3.ONE * (target.radius + 0.35)


## Tints everyone the aimed area would touch. Creatures the party can't see
## stay secret.
func _highlight_targets() -> void:
	for c: Creature in _creature_nodes:
		(_creature_nodes[c].get_child(0) as MeshInstance3D).material_overlay = \
				_highlight if is_aimed_at(c) else null
	for m: Member in _member_nodes:
		_member_nodes[m].material_overlay = _highlight if is_aimed_at(m) else null


func is_aimed_at(who: Combatant) -> bool:
	if aimed_area.is_empty() or not aimed_area.ok:
		return false
	if who is Member:
		return battle.rules.friendly_fire > 0 and aimed_area.members.any(
				func(h: Dictionary) -> bool: return h.target == who)
	return _seen(who) and aimed_area.creatures.any(
			func(h: Dictionary) -> bool: return h.target == who)


func _creature_under(from: Vector3, dir: Vector3) -> Creature:
	var best: Creature = null
	var best_distance := INF
	for c in battle.living_creatures():
		if not _seen(c):
			continue
		var low := Vector3(c.pos.x, 0, c.pos.y)
		var points := Geometry3D.get_closest_points_between_segments(
				from, from + dir * 80.0, low, low + Vector3.UP * c.height)
		var distance := from.distance_to(points[0])
		if points[0].distance_to(points[1]) < c.radius + 0.15 and distance < best_distance:
			best = c
			best_distance = distance
	return best


## Where the mouse meets the floor. Walls stop it, so you can't aim past them.
func _ground_under(from: Vector3, dir: Vector3) -> Vector2:
	var reach := 60.0
	if dir.y < -0.01:
		reach = minf(reach, -from.y / dir.y)
	if not overhead:
		for b in battle.terrain.boxes:
			var hit: Variant = b.intersects_segment(from, from + dir * reach)
			if hit != null:
				reach = minf(reach, from.distance_to(hit) - 0.3)
	var end := from + dir * reach
	return Vector2(end.x, end.z).clamp(Vector2.ONE * 0.1, battle.terrain.size - Vector2.ONE * 0.1)


func _draw_area(power: Dictionary) -> void:
	var from := battle.party.zone_pos(selected.zone)
	var area := aimed_area
	var color := Color(1.0, 0.55, 0.15, 0.35)
	if not area.ok:
		color = Color(0.5, 0.5, 0.5, 0.3)
	elif not area.members.is_empty() and battle.rules.friendly_fire > 0:
		color = Color(1.0, 0.15, 0.15, 0.4)
	(_area_mesh.material_override as StandardMaterial3D).albedo_color = color
	var points := PackedVector2Array()
	var aim := (aim_point - from).normalized()
	match power.shape:
		"blast", "decoy":
			for i in 33:
				points.append(aim_point + Vector2.from_angle(TAU * i / 32) * power.get("radius", 0.6))
		"cone":
			points.append(from)
			for i in 17:
				points.append(from + aim.rotated(deg_to_rad(power.angle) * (i / 16.0 - 0.5)) * power.range)
		"line":
			var side: Vector2 = aim.orthogonal() * power.width / 2
			points = [from + side, from - side, from - side + aim * power.range, from + side + aim * power.range]
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, points.size() - 1):
		for p: Vector2 in [points[0], points[i], points[i + 1]]:
			mesh.surface_add_vertex(Vector3(p.x, 0.06, p.y))
	mesh.surface_end()
	_area_mesh.mesh = mesh


# --- Drawing the world -------------------------------------------------------


func _flat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _solid(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	return m


func _mesh(mesh: Mesh, material: Material, at: Vector3, parent: Node) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node


func _build_light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.shadow_enabled = true
	sun.light_energy = 0.75
	add_child(sun)
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("8fa3b0")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c4d0d8")
	env.ambient_light_energy = 0.45
	world.environment = env
	add_child(world)


func _build_terrain() -> void:
	var size := battle.terrain.size
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = size
	var tiles := Image.create(2, 2, false, Image.FORMAT_RGB8)
	tiles.fill(Color("68706a"))
	tiles.set_pixel(0, 0, Color("727a73"))
	tiles.set_pixel(1, 1, Color("727a73"))
	var ground := _solid(Color.WHITE)
	ground.albedo_texture = ImageTexture.create_from_image(tiles)
	ground.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	ground.uv1_scale = Vector3(size.x / 4, size.y / 4, 1)
	_mesh(floor_mesh, ground, Vector3(size.x / 2, 0, size.y / 2), _bodies)
	for room in battle.rooms:
		_build_sign(room)
	for b in battle.terrain.boxes:
		var box := BoxMesh.new()
		box.size = b.size
		var color := Color("a39a86") if b.size.y > 2 else Color("c2a05a")
		_mesh(box, _solid(color), b.get_center(), _bodies)


## The room's name over its door, facing the hall.
func _build_sign(room: Dictionary) -> void:
	var middle: Vector2 = room.area.get_center()
	var north := middle.y < battle.terrain.size.y / 2
	var label := Label3D.new()
	label.text = room.name
	label.font_size = 96
	label.pixel_size = 0.006
	label.outline_size = 24
	label.position = Vector3(middle.x, 3.4, room.area.end.y + 1.05 if north else room.area.position.y - 1.05)
	label.rotation.y = 0.0 if north else PI
	_bodies.add_child(label)


func _build_party() -> void:
	_party_node = Node3D.new()
	_bodies.add_child(_party_node)
	var ring := TorusMesh.new()
	ring.inner_radius = battle.party.radius - 0.08
	ring.outer_radius = battle.party.radius
	_mesh(ring, _flat(Color.WHITE), Vector3(0, 0.05, 0), _party_node)
	var arrow := PrismMesh.new()
	arrow.size = Vector3(1.1, 0.9, 0.05)
	var tip := _mesh(arrow, _flat(Color.WHITE), Vector3(0, 0.05, -battle.party.radius - 0.6), _party_node)
	tip.rotation_degrees.x = -90
	for m in battle.party.members:
		var body := CapsuleMesh.new()
		body.radius = 0.26
		body.height = Party.BODY_HEIGHT
		_member_nodes[m] = _mesh(body, _solid(Color.WHITE), Vector3.ZERO, _bodies)
	var target := TorusMesh.new()
	target.inner_radius = 0.88
	target.outer_radius = 1.0
	_target_ring = _mesh(target, _flat(Color("ffd23f")), Vector3.ZERO, _bodies)


func _build_creature(c: Creature) -> void:
	var node := Node3D.new()
	_bodies.add_child(node)
	var body := CapsuleMesh.new()
	body.radius = c.radius
	body.height = maxf(c.height, c.radius * 2)
	_mesh(body, _solid(c.color), Vector3(0, body.height / 2, 0), node)
	var snout := BoxMesh.new()
	snout.size = Vector3(c.radius * 0.7, c.radius * 0.4, c.radius * 0.7)
	_mesh(snout, _solid(c.color.lightened(0.45)), Vector3(0, c.height * 0.75, -c.radius), node)
	var label := Label3D.new()
	label.name = "Label"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.fixed_size = true
	label.pixel_size = 0.0011
	label.font_size = 26
	label.outline_size = 10
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.position.y = c.height + 0.25
	node.add_child(label)
	node.position = Vector3(c.pos.x, 0, c.pos.y)
	_creature_nodes[c] = node


func _seen(c: Creature) -> bool:
	return _visible_now.has(c)


func current_room() -> Dictionary:
	for room in battle.rooms:
		if room.area.has_point(battle.party.pos):
			return room
	return {}


func _place_bodies(delta: float) -> void:
	var party := battle.party
	_party_node.position = Vector3(party.pos.x, 0, party.pos.y)
	_party_node.rotation.y = -party.facing
	_party_node.visible = overhead
	for m: Member in _member_nodes:
		var node: MeshInstance3D = _member_nodes[m]
		var place := party.member_pos(m)
		var height := Party.BODY_HEIGHT / 2 if m.is_up() else 0.25
		node.position = Vector3(place.x, height, place.y)
		node.rotation = Vector3(0 if m.is_up() else PI / 2, -party.facing, 0)
		node.visible = overhead
		var color: Color = MEMBER_COLORS[m.zone]
		(node.material_override as StandardMaterial3D).albedo_color = \
				Color.WHITE if m == selected else color
	for c: Creature in _creature_nodes:
		var node: Node3D = _creature_nodes[c]
		node.position = Vector3(c.pos.x, 0, c.pos.y)
		node.rotation.y = lerp_angle(node.rotation.y, -c.facing, minf(1.0, delta * 12))
		# Creatures out of sight stay hidden, also from overhead.
		node.visible = c.is_up() and _seen(c)
		if node.visible:
			var label: Label3D = node.get_node("Label")
			var state := ""
			if c.state == Creature.State.AWARE:
				state = " !" if c.rounds_lost == 0 else " ?"
			elif c.state == Creature.State.RETURNING:
				state = " leaving"
			if c.taunted_by != null:
				state += " → " + c.taunted_by.name
			if c.slowed < 1.0:
				state += " pinned"
			label.text = "%d%s" % [ceili(c.hp), state]
			if c == hovered:
				label.text = "%s %d/%d%s" % [c.name, ceili(c.hp), c.max_hp, state]
			if c.show_leash:
				label.text += "\n%.0f/%.0f m" % [c.pos.distance_to(c.home), c.pursuit.leash]
			label.render_priority = 1 if c == hovered else 0
			label.modulate = Color("ffd23f") if c == hovered else Color.WHITE


func _place_camera(delta: float) -> void:
	var p := battle.party.pos
	var heading := battle.party.facing + _look
	var goal: Transform3D
	if overhead:
		var back := -Angles.to_dir(heading) * _zoom * 0.55
		goal.origin = Vector3(p.x + back.x, _zoom, p.y + back.y)
		goal = goal.looking_at(Vector3(p.x, 0, p.y))
	else:
		goal.basis = Basis.from_euler(Vector3(-0.12, -heading, 0))
		goal.origin = Vector3(p.x, 1.75, p.y)
	if overhead != _was_overhead:
		_was_overhead = overhead
		_glide = 1.0
	_glide = move_toward(_glide, 0.0, delta * 3.0)
	# Outside a glide the camera is locked to the party, so steering has no lag.
	_camera.transform = goal if _glide == 0.0 else \
			_camera.transform.interpolate_with(goal, 1.0 - _glide * exp(-delta * 10.0))


func _on_effect(kind: String, info: Dictionary) -> void:
	match kind:
		"hit":
			var ours: bool = info.target is Member
			_float_text("-%d" % info.amount, info.at, Color("ff6b5e") if ours else Color("ffe08a"))
			if ours:
				_hud.flash(info.target)
		"miss": _float_text("miss", info.at, Color("dddddd"))
		"heal": _float_text("+%d" % info.amount, info.at, Color("8be28b"))
		"notice":
			if battle.senses.has_clear_line(info.creature) and not battle.senses.is_hidden(info.creature):
				_float_text("!", info.creature.pos, Color("ff6b5e"), false)
		"shot": _streak(info.from, info.to, 0.05, Color("fff3b0"))
		"shriek": _ring(info.at, 18.0, Color("ffe066"))
		"reveal": _ring(info.at, 14.0, Color("7fe0ff"))
		"taunt": _ring(info.at, info.power.radius, Color("ff6b5e"))
		"decoy": _ring(info.at, info.power.noise, Color("c9a0ff"))
		"overwatch": _float_text("watching", info.at, Color("7fe0ff"))
		"shove": _streak(info.from, info.to, 0.2, Color("e0a458"))
		"blast":
			var ball := SphereMesh.new()
			ball.radius = info.power.radius
			ball.height = info.power.radius * 2
			_burst(ball, Vector3(info.at.x, 0.4, info.at.y), Vector3.ZERO)
		"cone":
			var cone := CylinderMesh.new()
			cone.top_radius = 0.05
			cone.bottom_radius = info.power.range * tan(deg_to_rad(info.power.angle) / 2)
			cone.height = info.power.range
			var aim: Vector2 = (info.at - info.from).normalized()
			var middle: Vector2 = info.from + aim * info.power.range / 2
			_burst(cone, Vector3(middle.x, 1.0, middle.y), Vector3(PI / 2, -Angles.from_dir(aim), 0))
		"line":
			var aim: Vector2 = (info.at - info.from).normalized()
			_streak(info.from, info.from + aim * info.power.range, info.power.width / 2, Color("7fe0ff"))


func _burst(mesh: Mesh, at: Vector3, angles: Vector3) -> void:
	var node := _mesh(mesh, _flat(Color(1.0, 0.6, 0.2, 0.6)), at, _bodies)
	node.rotation = angles
	node.scale = Vector3.ONE * 0.3
	var tween := node.create_tween()
	tween.tween_property(node, "scale", Vector3.ONE, 0.18)
	tween.tween_property(node.material_override, "albedo_color:a", 0.0, 0.35)
	tween.tween_callback(node.queue_free)


func _ring(at: Vector2, width: float, color: Color) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.94
	ring.outer_radius = 1.0
	var node := _mesh(ring, _flat(Color(color, 0.8)), Vector3(at.x, 0.8, at.y), _bodies)
	var tween := node.create_tween()
	tween.tween_property(node, "scale", Vector3(width, 1, width), 0.7)
	tween.parallel().tween_property(node.material_override, "albedo_color:a", 0.0, 0.7)
	tween.tween_callback(node.queue_free)


func _streak(from: Vector2, to: Vector2, width: float, color: Color) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(width * 2, width * 2, from.distance_to(to))
	var middle := (from + to) / 2
	color.a = 0.85
	var node := _mesh(box, _flat(color), Vector3(middle.x, 1.25, middle.y), _bodies)
	node.rotation.y = -Angles.from_dir(to - from)
	var tween := node.create_tween()
	tween.tween_property(node.material_override, "albedo_color:a", 0.0, 0.35)
	tween.tween_callback(node.queue_free)


func _float_text(text: String, at: Vector2, color: Color, through_walls := true) -> void:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.fixed_size = true
	label.no_depth_test = through_walls
	label.pixel_size = 0.0016
	label.font_size = 36
	label.outline_size = 12
	label.modulate = color
	label.position = Vector3(at.x, 1.6, at.y)
	_bodies.add_child(label)
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", 2.6, 0.8)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.8).set_ease(Tween.EASE_IN)
	tween.tween_callback(label.queue_free)
