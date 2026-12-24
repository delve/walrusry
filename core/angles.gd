class_name Angles
extends RefCounted
## Headings are radians clockwise from north (-Z), on the ground plane where
## Vector2(x, y) means world (x, z).


static func to_dir(heading: float) -> Vector2:
	return Vector2(sin(heading), -cos(heading))


static func to_right(heading: float) -> Vector2:
	return Vector2(cos(heading), sin(heading))


static func from_dir(dir: Vector2) -> float:
	return atan2(dir.x, -dir.y)


## Signed angle from heading to dir. Positive is to the right.
static func relative(heading: float, dir: Vector2) -> float:
	return wrapf(from_dir(dir) - heading, -PI, PI)
