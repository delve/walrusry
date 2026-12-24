class_name CharacterScreen
extends CanvasLayer
## Makes a party before play, and spends points between fights.

signal finished

const COMPACT := 14

var characters: Array[Character] = []
## Making a new party, instead of looking at the one in play.
var creating := true

var _data: GameData
var _chosen := 0
var _level := 4
## Points spent before the screen opened can't be taken back while playing.
var _spent_floor: Dictionary = {}
var _party_name := "mixed"

var _title := Label.new()
var _party_text := Label.new()
var _presets := HBoxContainer.new()
var _list := VBoxContainer.new()
var _sheet := VBoxContainer.new()
var _done := Button.new()


func setup(data: GameData) -> void:
	_data = data
	layer = 5
	var back := ColorRect.new()
	back.color = Color(0.09, 0.11, 0.12)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	margin.add_child(page)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	page.add_child(top)
	_title.add_theme_font_size_override("font_size", 26)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	top.add_child(_presets)
	_done.custom_minimum_size = Vector2(170, 40)
	_done.pressed.connect(_finish)
	top.add_child(_done)
	_party_text.add_theme_color_override("font_color", Color("b8c4c8"))
	page.add_child(_party_text)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 24)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(columns)
	_list.custom_minimum_size.x = 270
	columns.add_child(_list)
	_sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sheet.add_theme_constant_override("separation", 10)
	columns.add_child(_sheet)


func open_new() -> void:
	creating = true
	characters = _data.make_party(_party_name, _level)
	_open()


func open_party(party: Array[Character], chosen: int) -> void:
	creating = false
	characters = party
	_chosen = chosen
	_open()


func _open() -> void:
	_spent_floor.clear()
	if not creating:
		for c in characters:
			var before := {}
			for id: String in _data.progression.attributes:
				before[id] = c.attribute(id)
			for id: String in _data.skills:
				before[id] = c.skill(id)
			_spent_floor[c] = before
	visible = true
	_refresh()


func _finish() -> void:
	for c in characters:
		if c.name.strip_edges() == "":
			c.name = _data.classes[c.job].name
	visible = false
	finished.emit()


func _refresh() -> void:
	_title.text = "Make your party" if creating else "Characters"
	_done.text = "Start" if creating else "Back to the game"
	_party_text.visible = creating
	_party_text.text = "%s: %s  Change anyone below." % [
			_data.parties[_party_name].name, _data.parties[_party_name].text]
	_clear(_presets)
	if creating:
		for id: String in _data.parties:
			var button := _button(_data.parties[id].name, _load_party.bind(id))
			button.toggle_mode = true
			button.set_pressed_no_signal(id == _party_name)
			_presets.add_child(button)
		var levels := _choices(range(1, _data.progression.level_xp.size() + 1).map(
				func(n: int) -> String: return "Level %d" % n), _level - 1,
				func(i: int) -> void:
					_level = i + 1
					_load_party(_party_name))
		_presets.add_child(levels)
	_refresh_list()
	_refresh_sheet()


func _load_party(id: String) -> void:
	_party_name = id
	characters = _data.make_party(id, _level)
	_refresh()


func _refresh_list() -> void:
	_clear(_list)
	for i in characters.size():
		var c := characters[i]
		var points := "   +%d to spend" % (c.attribute_points + c.skill_points) \
				if c.attribute_points + c.skill_points > 0 else ""
		var button := _button("%s%s\n%s %s, %s" % [c.name, points, _data.origins[c.origin].name,
				_data.classes[c.job].name, c.zone], _choose.bind(i))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode = true
		button.set_pressed_no_signal(i == _chosen)
		if points != "":
			button.add_theme_color_override("font_color", Color("ffd23f"))
		_list.add_child(button)


func _choose(index: int) -> void:
	_chosen = index
	_refresh_list()
	_refresh_sheet()


func _refresh_sheet() -> void:
	_clear(_sheet)
	var c := characters[_chosen]
	_sheet.add_child(_identity(c))
	var numbers := Label.new()
	numbers.text = "Health %d    Energy %d    Speed %d    Accuracy %d    Defence %d close, %d ranged    Armour %d" % [
			c.max_health(), c.max_energy(), c.speed(), c.accuracy(), c.defence(false), c.defence(true), c.armour()]
	if c.melee_bonus() > 0 and _data.weapons[c.weapon].range in ["close", "reach"]:
		numbers.text += "    Damage +%d" % c.melee_bonus()
	_sheet.add_child(numbers)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 30)
	_sheet.add_child(columns)
	columns.add_child(_attributes(c))
	columns.add_child(_skills(c))
	_sheet.add_child(_abilities(c))


func _identity(c: Character) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	if not creating:
		var label := Label.new()
		var next := c.next_level_xp()
		label.add_theme_font_size_override("font_size", 20)
		label.text = "%s, level %d %s %s    %s" % [c.name, c.level, _data.origins[c.origin].name,
				_data.classes[c.job].name, "%d of %d experience" % [c.xp, next] if next > 0 else "top level"]
		row.add_child(label)
		return row
	var name_edit := LineEdit.new()
	name_edit.text = c.name
	name_edit.max_length = 12
	name_edit.custom_minimum_size.x = 150
	name_edit.text_changed.connect(func(text: String) -> void:
		c.name = text
		_refresh_list())
	row.add_child(name_edit)
	row.add_child(_picker(_data.origins, c.origin, func(id: String) -> void: c.remake(id, c.job)))
	row.add_child(_picker(_data.classes, c.job, func(id: String) -> void: c.remake(c.origin, id)))
	var weapons := {}
	for id: String in _data.weapons:
		if _data.weapons[id].get("for_party", false):
			weapons[id] = _data.weapons[id]
	row.add_child(_picker(weapons, c.weapon, func(id: String) -> void: c.weapon = id))
	var zones := {}
	for zone in Party.ZONES:
		zones[zone] = {name = zone.capitalize()}
	row.add_child(_picker(zones, c.zone, _move_to_zone.bind(c)))
	return row


## A full zone swaps places with its first character.
func _move_to_zone(zone: String, c: Character) -> void:
	var there := characters.filter(func(other: Character) -> bool: return other.zone == zone)
	if there.size() >= int(_data.rules.zone_capacity) and not c in there:
		there[0].zone = c.zone
	c.zone = zone


func _attributes(c: Character) -> Control:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 400
	box.add_child(_heading("Attributes", c.attribute_points))
	for id: String in _data.progression.attributes:
		var info: Dictionary = _data.progression.attributes[id]
		box.add_child(_stepper(info.name, str(c.attribute(id)), info.text,
				c.can_change_attribute(id, -1) and _is_above_floor(c, id, c.attribute(id)),
				c.can_change_attribute(id, 1), func(by: int) -> void: c.change_attribute(id, by)))
	return box


func _skills(c: Character) -> Control:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(_heading("Skills", c.skill_points))
	for id: String in _data.skills:
		var info: Dictionary = _data.skills[id]
		var row := _stepper(info.name, "%d / %d" % [c.skill(id), c.skill_cap(id)], info.text,
				c.can_change_skill(id, -1) and _is_above_floor(c, id, c.skill(id)),
				c.can_change_skill(id, 1), func(by: int) -> void: _train(c, id, by))
		if c.is_class_skill(id):
			(row.get_child(0) as Label).add_theme_color_override("font_color", Color("8be28b"))
		box.add_child(row)
	return box


## Hold Shift for five points at a time.
func _train(c: Character, id: String, by: int) -> void:
	for i in 5 if Input.is_key_pressed(KEY_SHIFT) else 1:
		if by > 0 or _is_above_floor(c, id, c.skill(id)):
			c.change_skill(id, by)


func _is_above_floor(c: Character, id: String, value: int) -> bool:
	return not _spent_floor.has(c) or value > int(_spent_floor[c][id])


func _heading(text: String, points: int) -> Control:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text if points == 0 else "%s, %d to spend" % [text, points]
	label.add_theme_font_size_override("font_size", 18)
	if points > 0:
		label.add_theme_color_override("font_color", Color("ffd23f"))
	row.add_child(label)
	if points > 0:
		row.add_child(_button("Spend for me", func() -> void:
			characters[_chosen].spend_the_rest()
			_refresh()))
	return row


func _stepper(title: String, value: String, text: String, can_lower: bool, can_raise: bool,
		change: Callable) -> Control:
	var row := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = title
	name_label.custom_minimum_size.x = 135
	row.add_child(name_label)
	for by: int in [-1, 1]:
		var button := _button("−" if by < 0 else "+", func() -> void:
			change.call(by)
			_refresh_list()
			_refresh_sheet())
		button.custom_minimum_size.x = 28
		button.disabled = not (can_lower if by < 0 else can_raise)
		row.add_child(button)
		if by < 0:
			var number := Label.new()
			number.text = value
			number.custom_minimum_size.x = 70 if "/" in value else 34
			number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(number)
	var help := Label.new()
	help.text = text
	help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_theme_font_size_override("font_size", COMPACT)
	help.add_theme_color_override("font_color", Color("9aa7ac"))
	row.add_child(help)
	return row


func _abilities(c: Character) -> Control:
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override("normal_font_size", COMPACT)
	text.add_theme_font_size_override("bold_font_size", COMPACT)
	var lines: Array[String] = []
	for gift: Dictionary in [_data.origins[c.origin]["trait"], _data.classes[c.job]["trait"]]:
		lines.append("[b]%s.[/b] %s" % [gift.name, gift.text])
	for technique: Dictionary in _data.classes[c.job].techniques:
		var power: Dictionary = _data.powers[technique.id]
		var known := c.level >= int(technique.level)
		lines.append("%s[b]%s[/b] (%s, %d energy). %s%s" % ["" if known else "[color=gray]", power.name,
				"technique" if known else "at level %d" % technique.level, power.cost, power.text,
				"" if known else "[/color]"])
	var learned: Array[String] = []
	var later: Array[String] = []
	for id: String in _data.powers:
		var power: Dictionary = _data.powers[id]
		if not power.has("skill"):
			continue
		if id in c.powers():
			learned.append(power.name)
		elif c.skill_cap(power.skill) >= int(power.needs):
			later.append("%s (%s %d)" % [power.name, _data.skills[power.skill].name, power.needs])
	lines.append("[b]Powers:[/b] %s." % (", ".join(learned) if not learned.is_empty() else "none yet"))
	if not later.is_empty():
		lines.append("[b]Can learn:[/b] %s." % ", ".join(later))
	text.text = "\n".join(lines)
	return text


# --- Small parts -------------------------------------------------------------


func _picker(options: Dictionary, current: String, picked: Callable) -> OptionButton:
	var ids := options.keys()
	return _choices(ids.map(func(id: String) -> String: return options[id].name), ids.find(current),
			func(i: int) -> void:
				picked.call(ids[i])
				_refresh_list()
				_refresh_sheet())


func _choices(names: Array, current: int, picked: Callable) -> OptionButton:
	var button := OptionButton.new()
	for text: String in names:
		button.add_item(text)
	button.select(current)
	button.focus_mode = Control.FOCUS_NONE
	button.item_selected.connect(picked)
	return button


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	return button


func _clear(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
