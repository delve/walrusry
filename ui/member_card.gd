class_name MemberCard
extends PanelContainer

var member: Member
var arena: Node3D

var _name := Label.new()
var _health := ProgressBar.new()
var _energy := ProgressBar.new()
var _order := Label.new()
var _class := Label.new()


func setup(m: Member, p_arena: Node3D) -> void:
	member = m
	arena = p_arena
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	box.add_child(_name)
	_class.add_theme_font_size_override("font_size", 12)
	_class.clip_text = true
	box.add_child(_class)
	for bar: ProgressBar in [_health, _energy]:
		bar.show_percentage = false
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(bar)
	_health.custom_minimum_size.y = 12
	_energy.custom_minimum_size.y = 6
	_health.add_theme_stylebox_override("fill", _fill(Color("c8553d")))
	_energy.add_theme_stylebox_override("fill", _fill(Color("4a90c2")))
	_order.add_theme_font_size_override("font_size", 13)
	_order.clip_text = true
	box.add_child(_order)


func refresh() -> void:
	var battle: Battle = arena.battle
	_name.text = "%d %s · %s" % [battle.party.members.find(member) + 1, member.name, member.zone]
	_name.add_theme_color_override("font_color",
			Color("ff6b5e") if arena.is_aimed_at(member)
			else Color("ffd23f") if member == arena.selected else Color.WHITE)
	var c := member.character
	var points := c.attribute_points + c.skill_points
	_class.text = "%s %d%s" % [battle.data.classes[c.job].name, c.level, "  +%d points" % points if points > 0 else ""]
	_class.add_theme_color_override("font_color", Color("ffd23f") if points > 0 else Color("b8c4c8"))
	_health.max_value = member.max_hp
	_health.value = member.hp
	_energy.max_value = maxf(1.0, member.max_energy)
	_energy.value = member.energy
	_order.text = _describe(battle)
	self_modulate = Color.WHITE if member.is_up() else Color(1, 1, 1, 0.4)


func flash() -> void:
	modulate = Color(1.0, 0.35, 0.3)
	create_tween().tween_property(self, "modulate", Color.WHITE, 0.4)


func _describe(battle: Battle) -> String:
	if not member.is_up():
		return "Down"
	if not battle.in_combat():
		return "%d/%d" % [ceili(member.hp), member.max_hp]
	if member.forfeited:
		return "Moving"
	if battle.ambushed:
		return "Ambushed"
	if member.gone:
		return "Watching" if member.watching else "Defending" if member.defending else "Done"
	match member.order.type:
		"defend": return "Defend"
		"zone": return "To %s" % member.order.zone
		"power": return battle.data.powers[member.order.id].name
	var target: Creature = member.order.get("target")
	return "Attack %s" % (target.name if target != null and target.is_up() else "(best)")


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		arena.pick_member(member)
		accept_event()


func _fill(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	return style
