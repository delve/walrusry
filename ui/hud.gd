class_name Hud
extends CanvasLayer
## Panels around the view. Reads the battle every frame and sends clicks back
## to the arena.

const HINTS := {
	Battle.Mode.EXPLORE: "Exploring in real time. WASD to move, Q/E to turn, Shift to run.",
	Battle.Mode.ORDERS: "The clock is stopped. Click an enemy to attack it, or pick an order below.",
	Battle.Mode.RESOLVE: "The round is playing out.",
	Battle.Mode.STEER: "The party's turn to move. Walk with WASD and turn with Q/E. Take your time.",
	Battle.Mode.WON: "Every room is clear.",
	Battle.Mode.LOST: "The party is down.",
}

var arena: Node3D

var _title := Label.new()
var _hint := Label.new()
var _room := Label.new()
var _effects := Label.new()
var _restart := Button.new()
var _characters := Button.new()
var _new_party := Button.new()
var _main := Button.new()
var _rolling := CheckButton.new()
var _speed := Button.new()
var _view := Button.new()
var _friendly := CheckButton.new()
var _log := RichTextLabel.new()
var _order_list := RichTextLabel.new()
var _orders := HFlowContainer.new()
var _who := Label.new()
var _zones := HBoxContainer.new()
var _move_panel: PanelContainer
var _move_label := Label.new()
var _tip := Label.new()
var _cards: Dictionary = {}
var _shown_for := ""
var _map := MiniMap.new()


func setup(p_arena: Node3D) -> void:
	arena = p_arena
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var top := _panel(root, Control.PRESET_TOP_LEFT, Vector2(12, 12))
	var top_box := VBoxContainer.new()
	top.add_child(top_box)
	_title.add_theme_font_size_override("font_size", 22)
	top_box.add_child(_title)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size.x = 330
	top_box.add_child(_hint)
	_main.custom_minimum_size.y = 40
	_main.pressed.connect(arena.press_main)
	top_box.add_child(_main)
	var row := HBoxContainer.new()
	top_box.add_child(row)
	_rolling.text = "Rolling (R)"
	_rolling.toggled.connect(func(on: bool) -> void: arena.battle.set_rolling(on))
	row.add_child(_rolling)
	_speed.pressed.connect(func() -> void:
		arena.speed_index = (arena.speed_index + 1) % arena.SPEEDS.size())
	row.add_child(_speed)
	_view.pressed.connect(func() -> void: arena.overhead = not arena.overhead)
	row.add_child(_view)
	_friendly.text = "Blasts hurt the party (80%)"
	_friendly.toggled.connect(func(on: bool) -> void:
		arena.battle.rules.friendly_fire = 0.8 if on else 0.0)
	top_box.add_child(_friendly)
	_restart.text = "Reset all rooms"
	_restart.pressed.connect(func() -> void: arena.restart())
	var party_row := HBoxContainer.new()
	top_box.add_child(party_row)
	_characters.pressed.connect(arena.show_characters)
	party_row.add_child(_characters)
	_new_party.text = "New party"
	_new_party.pressed.connect(arena.make_new_party)
	party_row.add_child(_new_party)
	party_row.add_child(_restart)
	_effects.add_theme_color_override("font_color", Color("ffd23f"))
	top_box.add_child(_effects)
	_room.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_room.custom_minimum_size.x = 330
	top_box.add_child(_room)

	var side := _panel(root, Control.PRESET_TOP_RIGHT, Vector2(-12, 12))
	var side_box := VBoxContainer.new()
	side.add_child(side_box)
	_map.arena = arena
	_map.custom_minimum_size = Vector2(230, 230)
	_map.clip_contents = true
	side_box.add_child(_map)
	_order_list.custom_minimum_size = Vector2(230, 130)
	_order_list.bbcode_enabled = true
	_order_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side_box.add_child(_order_list)

	var bottom := VBoxContainer.new()
	root.add_child(bottom)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 12)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log.custom_minimum_size = Vector2(0, 96)
	_log.scroll_following = true
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log.add_theme_constant_override("outline_size", 6)
	_log.add_theme_color_override("font_outline_color", Color.BLACK)
	bottom.add_child(_log)

	_move_panel = PanelContainer.new()
	_move_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bottom.add_child(_move_panel)
	var move_row := HBoxContainer.new()
	_move_panel.add_child(move_row)
	for preset: Array in [["Hold", 0.0], ["Walk", 0.4], ["Run", 1.0]]:
		move_row.add_child(_button(preset[0], func() -> void:
			arena.battle.set_movers(floori(preset[1] * arena.battle.party.living().size()))))
	move_row.add_child(_button("−", func() -> void: arena.battle.set_movers(arena.battle.movers - 1)))
	move_row.add_child(_button("+", func() -> void: arena.battle.set_movers(arena.battle.movers + 1)))
	move_row.add_child(_move_label)

	var order_panel := PanelContainer.new()
	bottom.add_child(order_panel)
	var order_row := HBoxContainer.new()
	order_panel.add_child(order_row)
	_who.custom_minimum_size.x = 60
	order_row.add_child(_who)
	_orders.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	order_row.add_child(_orders)
	order_row.add_child(VSeparator.new())
	order_row.add_child(_zones)

	var cards := HBoxContainer.new()
	cards.name = "Cards"
	bottom.add_child(cards)

	# Nothing takes keyboard focus, so Space always means the main action.
	for control: Control in [_main, _rolling, _speed, _view, _friendly, _restart, _characters, _new_party]:
		control.focus_mode = Control.FOCUS_NONE

	_tip.add_theme_constant_override("outline_size", 8)
	_tip.add_theme_color_override("font_outline_color", Color.BLACK)
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_tip)


func battle_changed() -> void:
	_log.clear()
	_shown_for = ""
	var holder := find_child("Cards", true, false)
	for child in holder.get_children():
		child.queue_free()
	_cards.clear()
	for m: Member in arena.battle.party.members:
		var card := MemberCard.new()
		card.setup(m, arena)
		holder.add_child(card)
		_cards[m] = card


func add_line(text: String) -> void:
	_log.append_text(text + "\n")


func flash(m: Member) -> void:
	_cards[m].flash()


func refresh() -> void:
	var battle: Battle = arena.battle
	_title.text = {
		Battle.Mode.EXPLORE: "Exploring", Battle.Mode.WON: "Victory", Battle.Mode.LOST: "Defeat",
	}.get(battle.mode, "Round %d" % battle.round_number)
	_hint.text = HINTS[battle.mode]
	if battle.is_calm() and battle.mode == Battle.Mode.ORDERS:
		_hint.text = "The enemies are leaving. If you let them go, combat ends soon."
	if battle.ambushed:
		_title.text = "Ambush!"
		_hint.text = "The fastest enemies get a free turn."
	var room: Dictionary = arena.current_room()
	_room.visible = not room.is_empty()
	if _room.visible:
		_room.text = "%s: %s" % [room.name, room.hint]
	_effects.text = _describe_effects(battle.party)
	_effects.visible = _effects.text != ""
	_main.disabled = false
	match battle.mode:
		Battle.Mode.EXPLORE: _main.text = "Attack first (Space)"
		Battle.Mode.ORDERS:
			_main.text = "Resume the round (Space)" if battle.interrupting else "Play the round (Space)"
			if battle.interrupting:
				_hint.text = "Interrupted. Change the orders of anyone still to act."
		Battle.Mode.STEER: _main.text = "Finish moving, %.1f m left (Space)" % (battle.move_budget() - battle.moved)
		Battle.Mode.RESOLVE:
			if battle.rolling:
				_hint.text = _hint.text if battle.ambushed else "Rolling combat. Move freely: distance costs the slowest characters their turns."
				_main.text = "Stop for orders next round (Space)"
			elif battle.interrupt_wanted:
				_main.text = "Interrupting..."
				_main.disabled = true
			else:
				_main.text = "Interrupt (Space)"
				_main.disabled = not battle.can_interrupt()
		_: _main.text = "Restart the arena (Space)"
	var points := battle.party.members.any(func(m: Member) -> bool:
		return m.character.attribute_points + m.character.skill_points > 0)
	_characters.text = "Spend points (K)" if points else "Characters (K)"
	_characters.disabled = battle.mode != Battle.Mode.EXPLORE
	_rolling.set_pressed_no_signal(battle.rolling)
	_friendly.set_pressed_no_signal(battle.rules.friendly_fire > 0)
	_speed.text = "Speed x%d (T)" % arena.SPEEDS[arena.speed_index]
	_view.text = "First person (Tab)" if arena.overhead else "Overhead (Tab)"
	_move_panel.visible = battle.mode == Battle.Mode.ORDERS and not battle.interrupting
	_move_label.text = _describe_move(battle)
	_refresh_orders(battle)
	_order_list.text = _describe_turns(battle)
	_map.queue_redraw()
	for card: MemberCard in _cards.values():
		card.refresh()
	_refresh_tip(battle)


func _describe_effects(party: Party) -> String:
	var lines: Array[String] = []
	if party.deafened > 0:
		lines.append("Deafened for %d s: you can't hear enemies" % ceili(party.deafened))
	if party.revealing > 0:
		lines.append("Scan for %d s: nothing is invisible" % ceili(party.revealing))
	return "\n".join(lines)


func _describe_move(battle: Battle) -> String:
	if battle.movers == 0:
		return "  The party holds its ground. "
	var names := battle.party.living().filter(func(m: Member) -> bool: return m.forfeited)
	return "  Move up to %.1f m. Lose their turn: %s " % [battle.move_budget(),
			", ".join(names.map(func(m: Member) -> String: return m.name))]


func _describe_turns(battle: Battle) -> String:
	if not battle.in_combat():
		return ""
	var lines: Array[String] = ["[b]Turns to come[/b]"]
	var turns := battle.queue
	if battle.mode == Battle.Mode.ORDERS and not battle.interrupting:
		turns = battle.turn_order()
	for who: Object in turns:
		if who is Party:
			lines.append("[color=white]Party moves[/color]")
		elif who is Member and who.is_up() and not who.gone:
			lines.append("[color=%s]%s[/color]" % ["gray" if who.forfeited else "lightgreen", who.name])
		elif who is Creature and who.is_up():
			lines.append("[color=salmon]%s[/color]" % battle.display_name(who))
	return "  ".join(lines)


func _refresh_orders(battle: Battle) -> void:
	var m: Member = arena.selected
	var live: bool = arena.can_command()
	var key := "%s %s %s %s %s %d %s %s" % [m.name, live, m.zone, arena.aiming, battle.mode, int(m.energy),
			arena.widening, m.powers]
	if key == _shown_for:
		return
	_shown_for = key
	_who.text = m.name
	for box: Container in [_orders, _zones]:
		for child in box.get_children():
			child.queue_free()
	_add_order("Attack best target (F)", live, func() -> void: arena.give_order({type = "attack", target = null}))
	_add_order("Defend (G)", live, func() -> void: arena.give_order({type = "defend"}))
	for i in m.powers.size():
		var id: String = m.powers[i]
		var power := battle.power_for(m, id, arena.widening)
		var can_explore: bool = battle.mode == Battle.Mode.EXPLORE and arena.works_exploring(id)
		var shortcut := " (C)" if i == 0 else " (V)" if id == "widen" else ""
		var text := "%s %s%d%s" % [power.name, "+" if id == "widen" else "", power.cost, shortcut]
		var button := _add_order(text, (live or can_explore) and m.energy >= power.cost, func() -> void: arena.choose_power(id))
		button.toggle_mode = true
		button.set_pressed_no_signal(arena.aiming == id or (id == "widen" and arena.widening))
		button.tooltip_text = "%s\nCosts %d energy." % [power.text, power.cost]
	var caption := Label.new()
	caption.text = "Zone:"
	_zones.add_child(caption)
	for zone in Party.ZONES:
		var button := _button(zone.capitalize(), func() -> void: arena.choose_zone(zone))
		button.disabled = zone == m.zone or not (live or battle.mode == Battle.Mode.EXPLORE)
		_zones.add_child(button)


func _add_order(text: String, enabled: bool, action: Callable) -> Button:
	var button := _button(text, action)
	button.disabled = not enabled
	_orders.add_child(button)
	return button


func _refresh_tip(battle: Battle) -> void:
	_tip.text = ""
	if not arena.can_command() and arena.aiming == "":
		return
	var m: Member = arena.selected
	if arena.aims_at_enemy():
		_tip.text = _describe_target(battle, m)
	elif arena.aiming != "":
		if battle.data.powers[arena.aiming].shape == "heal":
			_tip.text = "Click a party card to heal"
		else:
			var area: Dictionary = arena.aimed_area
			if area.is_empty():
				return
			_tip.text = area.reason
			if area.ok and area.power.shape == "decoy":
				_tip.text = "Make a noise here"
			elif area.ok:
				_tip.text = "Hits %d" % area.creatures.filter(
						func(h: Dictionary) -> bool: return arena.is_aimed_at(h.target)).size()
				if not area.members.is_empty() and battle.rules.friendly_fire > 0:
					_tip.text += "\nAlso hits " + ", ".join(area.members.map(
							func(h: Dictionary) -> String: return h.target.name))
	elif arena.hovered != null:
		var odds := battle.assess_attack(m, arena.hovered)
		_tip.text = "%s\n" % arena.hovered.name
		_tip.text += "%d%% to hit" % odds.chance if odds.ok else odds.reason
		if odds.ok and odds.visible < 3:
			_tip.text += " (in cover)"
		_tip.text += "\n%.1f m away" % odds.distance
	_tip.position = _tip.get_viewport().get_mouse_position() + Vector2(18, 14)
	if arena.aims_with_camera():
		_tip.text += "\nMouse to turn, click to choose, right click to cancel"
		_tip.position = get_viewport().get_visible_rect().size * 0.5 + Vector2(24, 24)


func _describe_target(battle: Battle, m: Member) -> String:
	var power: Dictionary = battle.data.powers[arena.aiming]
	if arena.hovered == null:
		return "%s: click an enemy" % power.name
	var odds := battle.assess_attack(m, arena.hovered, power)
	var text := "%s: %s\n" % [power.name, arena.hovered.name]
	if power.shape == "shove":
		return text + ("Too heavy" if arena.hovered.heavy else "Always works" if odds.ok else odds.reason)
	text += "%d%% to hit" % odds.chance if odds.ok else odds.reason
	if odds.ok and power.has("behind_damage"):
		text += "\nDouble damage from behind" if odds.behind else "\nNot behind it yet"
	return text


func _panel(root: Control, preset: Control.LayoutPreset, offset: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	root.add_child(panel)
	if preset == Control.PRESET_TOP_RIGHT:
		panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.set_anchors_preset(preset)
	panel.offset_left = offset.x
	panel.offset_right = offset.x
	panel.offset_top = offset.y
	panel.offset_bottom = offset.y
	return panel


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	return button
