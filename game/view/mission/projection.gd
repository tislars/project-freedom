class_name LevelProjection
extends RefCounted
## The fixed camera (docs/LEVELS.md): from the ground of a level, in centimetres, to its picture, and back.
## The picture is measured in pixels of the drawn level, METRE for every metre. The level's north-west corner is at 0, 0.

const METRE := 96.0
const TURN := deg_to_rad(35.0)
const TILT := deg_to_rad(50.0)
const HEX_WIDE := 160
const HEX_DOWN := 139


## Where a point on the ground lands, `height` centimetres above it.
static func to_picture(ground: Vector2, height: float = 0.0) -> Vector2:
	var right := ground.x * cos(TURN) - ground.y * sin(TURN)
	var down := (ground.x * sin(TURN) + ground.y * cos(TURN)) * sin(TILT) - height * cos(TILT)
	return Vector2(right, down) * METRE / 100.0


## The point on the ground that is seen there.
static func to_ground(picture: Vector2) -> Vector2:
	var right := picture.x * 100.0 / METRE
	var away := picture.y * 100.0 / METRE / sin(TILT)
	return Vector2(right * cos(TURN) + away * sin(TURN), away * cos(TURN) - right * sin(TURN))


static func hex_centre(hex: Vector2i) -> Vector2:
	return Vector2(80 + HEX_WIDE * hex.x + 80 * posmod(hex.y, 2), 80 + HEX_DOWN * hex.y)


## The hex whose centre is nearest. It can lie outside the level.
static func hex_at(ground: Vector2) -> Vector2i:
	var best := Vector2i.ZERO
	var nearest := INF
	var row := roundi((ground.y - 80.0) / HEX_DOWN)
	for r in range(row - 1, row + 2):
		var hex := Vector2i(roundi((ground.x - 80.0 - 80.0 * posmod(r, 2)) / HEX_WIDE), r)
		var far := ground.distance_squared_to(hex_centre(hex))
		if far < nearest:
			nearest = far
			best = hex
	return best


## The direction (0 east, 1 south-east, up to 5 north-east) that comes closest to the way from one point to another.
static func direction(from: Vector2, to: Vector2) -> int:
	return posmod(roundi((to - from).angle() / (TAU / 6.0)), 6)
