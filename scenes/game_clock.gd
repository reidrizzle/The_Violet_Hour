extends Node

signal time_period_changed(night_mode: bool, instant: bool)

@export_range(0.0, 23.99, 0.05) var start_hour: float = 17.5
@export var seconds_per_real_sec: float = 60.0
@export_range(0.0, 24.0, 0.1) var night_start_hour: float = 19.8
@export_range(0.0, 24.0, 0.1) var day_start_hour: float = 5.5

@export_group("Shared Lighting Palette")
@export var shared_day_tint: Color = Color(1.0, 1.0, 1.0, 1.0)
@export var shared_dusk_tint: Color = Color(0.74, 0.58, 0.68, 1.0)
@export var shared_night_outdoor_tint: Color = Color(0.32, 0.36, 0.52, 1.0)
@export var shared_night_indoor_tint: Color = Color(0.32, 0.32, 0.44, 1.0)

var game_seconds: float = 0.0:
	set(value):
		game_seconds = maxf(0.0, value)
		current_hour = fposmod(game_seconds / 3600.0, 24.0)

var current_hour: float = 17.5
var _last_night_state: bool = false


func _ready() -> void:
	game_seconds = fposmod(start_hour, 24.0) * 3600.0
	_last_night_state = is_night_time()
	time_period_changed.emit(_last_night_state, true)


func _process(delta: float) -> void:
	if seconds_per_real_sec > 0.0 and delta > 0.0:
		advance_seconds(delta * seconds_per_real_sec)


func advance_seconds(sec: float) -> void:
	if sec <= 0.0:
		return
	game_seconds += sec
	_sync_night_state(false)


func set_hour(hour: float, instant_audio: bool = true) -> void:
	game_seconds = fposmod(hour, 24.0) * 3600.0
	_sync_night_state(instant_audio)


func get_current_hour() -> float:
	return current_hour


func is_night_time() -> bool:
	if is_equal_approx(night_start_hour, day_start_hour):
		return false
	if night_start_hour > day_start_hour:
		return current_hour >= night_start_hour or current_hour < day_start_hour
	return current_hour >= night_start_hour and current_hour < day_start_hour


func get_time_string() -> String:
	var total_minutes := int(floor(current_hour * 60.0)) % (24 * 60)
	var hh := int(float(total_minutes) / 60.0)
	var mm := total_minutes % 60
	return "%02d:%02d" % [hh, mm]


func get_formatted_time() -> String:
	return get_time_string()


func get_lighting_tint(is_indoor: bool) -> Color:
	var target_night := shared_night_indoor_tint if is_indoor else shared_night_outdoor_tint
	var is_night := is_night_time()

	if current_hour >= 6.3 and current_hour < 17.0:
		return shared_day_tint
	elif current_hour >= 17.0 and current_hour < 18.0:
		var t := (current_hour - 17.0) / 1.0
		return shared_day_tint.lerp(shared_dusk_tint, t)
	elif current_hour >= 18.0 and current_hour < 19.2:
		var t := (current_hour - 18.0) / 1.2
		return shared_dusk_tint.lerp(target_night, t)
	elif current_hour >= 19.2 or is_night:
		return target_night
	elif current_hour >= 5.0 and current_hour < 6.3:
		var t := (current_hour - 5.0) / 1.3
		return target_night.lerp(shared_day_tint, t)
	else:
		return target_night


func _sync_night_state(instant: bool) -> void:
	var now_night := is_night_time()
	if now_night != _last_night_state or instant:
		_last_night_state = now_night
		time_period_changed.emit(now_night, instant)
