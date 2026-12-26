class_name MiniMap
extends Control
## The party from above, always facing up, with whatever it can see. Rings mark
## creatures it can only hear.

const RANGE := 25.0

var arena: Node3D


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.12, 0.13, 0.9))
	var battle: Battle = arena.battle
	var party := battle.party
	var unit := size.x / (RANGE * 2)
	draw_set_transform(size / 2, -party.facing, Vector2.ONE * unit)
	for b in battle.terrain.boxes:
		var color := Color("8d8572") if b.size.y > 2 else Color("c2a05a")
		draw_rect(Rect2(b.position.x - party.pos.x, b.position.z - party.pos.y, b.size.x, b.size.z), color)
	for teleporter in battle.room.teleporters:
		draw_circle(teleporter.pos - party.pos, Room.Teleporter.RADIUS, arena.TELEPORTER_COLOR)
	for m in party.members:
		var color: Color = arena.MEMBER_COLORS[m.zone] if m.is_up() else Color(0.35, 0.35, 0.35)
		draw_circle(party.member_pos(m) - party.pos, 0.33, Color.WHITE if m == arena.selected else color)
	draw_arc(Vector2.ZERO, party.radius, 0, TAU, 32, Color.WHITE, 0.12)
	var forward := Angles.to_dir(party.facing)
	draw_line(forward * party.radius, forward * (party.radius + 1.2), Color.WHITE, 0.25)
	for c in battle.living_creatures():
		if arena._seen(c):
			var at := c.pos - party.pos
			draw_circle(at, c.radius, c.color.lightened(0.2))
			draw_line(at, at + Angles.to_dir(c.facing) * (c.radius + 0.6), Color.WHITE, 0.15)
		elif battle.mode == Battle.Mode.EXPLORE and c.heard_ago < 0.5:
			var pulse := fmod(Time.get_ticks_msec() / 700.0, 1.0)
			draw_arc(c.pos - party.pos, 0.6 + pulse * 1.8, 0, TAU, 24, Color(1, 0.85, 0.3, 1 - pulse), 0.25)
