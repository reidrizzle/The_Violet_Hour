extends Node

# 1 วันในเกม (24 ชม.) เท่ากับกี่นาทีในชีวิตจริง (เช่น 24.0 = 1 วันในเกมใช้เวลา 24 นาทีจริง)
@export var real_minutes_per_day: float = 24.0
@export var start_hour: float = 17.5 # เริ่มต้น 17:30 (ช่วงเย็นใกล้ค่ำ)

var game_seconds: float = 0.0

func _ready() -> void:
	game_seconds = start_hour * 3600.0

func _process(delta: float) -> void:
	var real_seconds_per_day: float = maxf(real_minutes_per_day * 60.0, 0.001)
	var time_scale: float = 86400.0 / real_seconds_per_day

	game_seconds = fmod(game_seconds + delta * time_scale, 86400.0)

func get_time_string() -> String:
	var h: int = int(game_seconds / 3600.0) % 24
	var m: int = int(game_seconds / 60.0) % 60
	return "%02d:%02d" % [h, m]
