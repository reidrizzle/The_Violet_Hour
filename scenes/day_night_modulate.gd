extends CanvasModulate

@export var clock_path: NodePath = NodePath("")

@export_group("เวลา (ชั่วโมง 0-24)")
@export_range(0.0, 24.0, 0.05) var dawn_start: float = 5.0
@export_range(0.0, 24.0, 0.05) var predawn_peak: float = 5.6
@export_range(0.0, 24.0, 0.05) var sunrise: float = 6.3
@export_range(0.0, 24.0, 0.05) var morning: float = 7.5
@export_range(0.0, 24.0, 0.05) var day_start: float = 9.0
@export_range(0.0, 24.0, 0.05) var day_end: float = 15.5
@export_range(0.0, 24.0, 0.05) var golden_hour: float = 17.0
@export_range(0.0, 24.0, 0.05) var sunset: float = 17.8
@export_range(0.0, 24.0, 0.05) var violet_hour: float = 18.4
@export_range(0.0, 24.0, 0.05) var dusk: float = 19.0
@export_range(0.0, 24.0, 0.05) var night_start: float = 19.8

@export_group("โทนสี")
@export var night_color: Color = Color(0.07, 0.09, 0.20, 1.0)
@export var predawn_color: Color = Color(0.16, 0.18, 0.36, 1.0)
@export var sunrise_color: Color = Color(0.95, 0.72, 0.66, 1.0)
@export var morning_color: Color = Color(0.98, 0.90, 0.82, 1.0)
@export var day_color: Color = Color(1.0, 1.0, 1.0, 1.0)
@export var golden_color: Color = Color(1.0, 0.84, 0.66, 1.0)
@export var sunset_color: Color = Color(0.98, 0.70, 0.66, 1.0)
@export var violet_color: Color = Color(0.72, 0.56, 0.82, 1.0)
@export var dusk_color: Color = Color(0.34, 0.28, 0.56, 1.0)

var _clock: Node


func _ready() -> void:
	_resolve_clock()
	_update_lighting_from_clock()


func _process(_delta: float) -> void:
	_update_lighting_from_clock()


func _update_lighting_from_clock() -> void:
	if _clock == null or not ("game_seconds" in _clock):
		_resolve_clock()
		if _clock == null or not ("game_seconds" in _clock):
			return

	var hour: float = fposmod(float(_clock.game_seconds) / 3600.0, 24.0)
	color = _get_color_for_hour(hour)


func _resolve_clock() -> void:
	var autoload_clock := get_node_or_null("/root/GameClock")
	if autoload_clock != null:
		_clock = autoload_clock
		return
	if clock_path != NodePath(""):
		_clock = get_node_or_null(clock_path)
	if _clock == null and get_tree() != null and get_tree().current_scene != null:
		_clock = get_tree().current_scene.find_child("GameClock", true, false)


func _build_sorted_keys() -> Array:
	var h0: float = clampf(dawn_start, 0.0, 24.0)
	var h1: float = maxf(clampf(predawn_peak, 0.0, 24.0), h0)
	var h2: float = maxf(clampf(sunrise, 0.0, 24.0), h1)
	var h3: float = maxf(clampf(morning, 0.0, 24.0), h2)
	var h4: float = maxf(clampf(day_start, 0.0, 24.0), h3)
	var h5: float = maxf(clampf(day_end, 0.0, 24.0), h4)
	var h6: float = maxf(clampf(golden_hour, 0.0, 24.0), h5)
	var h7: float = maxf(clampf(sunset, 0.0, 24.0), h6)
	var h8: float = maxf(clampf(violet_hour, 0.0, 24.0), h7)
	var h9: float = maxf(clampf(dusk, 0.0, 24.0), h8)
	var h10: float = maxf(clampf(night_start, 0.0, 24.0), h9)

	return [
		[0.0, night_color],
		[h0, night_color],
		[h1, predawn_color],
		[h2, sunrise_color],
		[h3, morning_color],
		[h4, day_color],
		[h5, day_color],
		[h6, golden_color],
		[h7, sunset_color],
		[h8, violet_color],
		[h9, dusk_color],
		[h10, night_color],
		[24.0, night_color],
	]


func _get_color_for_hour(h: float) -> Color:
	var keys: Array = _build_sorted_keys()

	for i in range(keys.size() - 1):
		var start_h: float = keys[i][0]
		var end_h: float = keys[i + 1][0]
		if h >= start_h and h <= end_h:
			var span: float = end_h - start_h
			if span <= 0.0001:
				return keys[i + 1][1]
			var t: float = clampf((h - start_h) / span, 0.0, 1.0)
			t = smoothstep(0.0, 1.0, t)
			return (keys[i][1] as Color).lerp(keys[i + 1][1], t)

	return night_color
