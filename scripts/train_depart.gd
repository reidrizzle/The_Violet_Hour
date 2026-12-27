extends Node2D

@export var wait_before_start: float = 0.6     # เวลารอก่อนเริ่มออกตัว (วินาที)
@export var start_speed: float = 15.0          # ความเร็วช่วงแรกที่เริ่มขยับ
@export var acceleration: float = 220.0        # อัตราเร่ง (ยิ่งมากยิ่งเร็วขึ้นไว)
@export var max_speed: float = 750.0           # ความเร็วสูงสุดตอนแล่นผ่าน
@export var offscreen_x: float = 2400.0        # พิกัดขอบขวาของฉากที่รถไฟต้องวิ่งเลยไป
@export var extra_tail_margin: float = 120.0   # เผื่อระยะเพิ่มด้านหลังท้ายขบวนอีกนิด
@export var hide_until_scheduled: bool = true  # ซ่อนรอจนกว่าจะถูกสั่ง launch_train()

@export_group("Schedule (Hours 0-24)")
@export var auto_schedule: bool = true
@export var schedule_hours: PackedFloat32Array = PackedFloat32Array([8.5, 17.5]) # 08:30 และ 17:30
@export var window_minutes: float = 3.0

@onready var train_sound: AudioStreamPlayer2D = get_node_or_null("TrainSound")

var _elapsed: float = 0.0
var _current_speed: float = 0.0
var _started: bool = false
var _finished: bool = true
var _total_train_width: float = 0.0
var _initial_x: float = 0.0
var _last_day_key: int = -1
var _triggered_slots: Dictionary = {}


func _ready() -> void:
	_initial_x = position.x
	_total_train_width = _calculate_train_width()
	if hide_until_scheduled:
		visible = false
		_finished = true
	else:
		launch_train()


func launch_train(custom_start_x: float = INF) -> void:
	position.x = custom_start_x if not is_inf(custom_start_x) else _initial_x
	_elapsed = 0.0
	_current_speed = 0.0
	_started = false
	_finished = false
	visible = true

	if train_sound and train_sound.playing:
		train_sound.stop()


func is_running() -> bool:
	return visible and not _finished


func _process(delta: float) -> void:
	if auto_schedule:
		_check_clock_schedule()

	if _finished or not visible:
		return

	var step_dt := minf(delta, 0.05)
	_elapsed += step_dt
	if _elapsed < wait_before_start:
		return

	if not _started:
		_started = true
		_current_speed = start_speed
		if train_sound and train_sound.stream and not train_sound.playing:
			train_sound.play()

	_current_speed = minf(_current_speed + acceleration * step_dt, max_speed)
	position.x += _current_speed * step_dt

	var left_edge_x := position.x - _total_train_width - extra_tail_margin
	if left_edge_x >= offscreen_x:
		_finished = true
		visible = false
		if train_sound and train_sound.playing:
			train_sound.stop()


func _check_clock_schedule() -> void:
	var clock := get_node_or_null("/root/GameClock")
	if clock == null or not ("game_seconds" in clock):
		return

	var total_sec: float = float(clock.game_seconds)
	var day_idx: int = int(total_sec / 86400.0)
	if day_idx != _last_day_key:
		_last_day_key = day_idx
		_triggered_slots.clear()

	var current_hour: float = fposmod(total_sec / 3600.0, 24.0)
	var win_hours: float = maxf(window_minutes, 0.5) / 60.0

	for i in range(schedule_hours.size()):
		var target_h: float = schedule_hours[i]
		if current_hour >= target_h and current_hour <= (target_h + win_hours):
			if not _triggered_slots.has(i):
				_triggered_slots[i] = true
				if not is_running():
					launch_train()


func _calculate_train_width() -> float:
	var min_x := INF
	var max_x := -INF

	for child in get_children():
		if child is Sprite2D and child.texture != null:
			var tex_w := float(child.texture.get_width()) * absf(child.scale.x)
			var left := float(child.position.x) - (tex_w * 0.5 if child.centered else 0.0)
			var right := left + tex_w
			min_x = minf(min_x, left)
			max_x = maxf(max_x, right)

	if min_x == INF or max_x == -INF:
		return 600.0

	return (max_x - min_x) * absf(scale.x)
