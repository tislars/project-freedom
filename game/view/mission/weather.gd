class_name Weather
extends Polygon2D
## Rain or fog on the map (ADR-096), in one draw call. A still picture: it only changes when one of yours goes somewhere, so a waiting screen isn't drawn (ADR-086).
## In the fog it is clear as far as yours see.

const MOST := 12  ## As many eyes as weather.gdshader has room for.

var eyes: Array[SoldierView] = []  ## Yours who can look.

var _day: Day
var _sheet := ShaderMaterial.new()
var _places := PackedVector2Array()


func _init(day: Day, view: LevelView) -> void:
	_day = day
	var is_night := view.time == "night"
	_sheet.shader = preload("res://view/mission/weather.gdshader")
	_sheet.set_shader_parameter("paper", preload("res://view/mission/paper.png"))
	_sheet.set_shader_parameter("is_fog", day.sight < Day.FAR)
	_sheet.set_shader_parameter("mist", Color("4e5054") if is_night else Color("dedccb"))
	_sheet.set_shader_parameter("drops", Color("a9b7c4") if is_night else Color("2e3d4c"))
	_sheet.set_shader_parameter("far", (day.sight + 0.5) * Level.WIDE * LevelProjection.METRE / 100.0 if day.sight < Day.FAR else 0.0)
	_sheet.set_shader_parameter("flat_", GroundInk.FLAT)
	material = _sheet


func cover(all: Rect2) -> void:
	polygon = PackedVector2Array([all.position, Vector2(all.end.x, all.position.y), all.end, Vector2(all.position.x, all.end.y)])


func _process(_delta: float) -> void:
	if _day.sight == Day.FAR:
		return
	var now := PackedVector2Array()
	for one in eyes:
		if is_instance_valid(one) and now.size() < MOST:
			now.append(LevelProjection.to_picture(one.ground))
	if now != _places:
		_places = now
		_sheet.set_shader_parameter("count", now.size())
		_sheet.set_shader_parameter("eyes", now + _none(MOST - now.size()))


static func _none(count: int) -> PackedVector2Array:
	var list := PackedVector2Array()
	list.resize(count)
	return list
