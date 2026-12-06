extends Node2D

@export var wait_before_start: float = 0.6     # เวลารอก่อนเริ่มออกตัว (วินาที)
@export var start_speed: float = 15.0          # ความเร็วช่วงแรกที่เริ่มขยับ
@export var acceleration: float = 220.0        # อัตราเร่ง (ยิ่งมากยิ่งเร็วขึ้นไว)
@export var max_speed: float = 750.0           # ความเร็วสูงสุดตอนแล่นผ่าน
@export var offscreen_x: float = 2400.0        # พิกัดขอบขวาของฉากที่รถไฟต้องวิ่งเลยไป
@export var extra_tail_margin: float = 120.0   # เผื่อระยะเพิ่มด้านหลังท้ายขบวนอีกนิด

@onready var train_sound: AudioStreamPlayer2D = get_node_or_null("TrainSound")

var _elapsed: float = 0.0
var _current_speed: float = 0.0
var _started: bool = false
var _finished: bool = false
var _total_train_width: float = 0.0

func _ready() -> void:
	_total_train_width = _calculate_train_width()

func _process(delta: float) -> void:
	if _finished or not visible:
		return

	_elapsed += delta
	if _elapsed < wait_before_start:
		return

	if not _started:
		_started = true
		_current_speed = start_speed
		if train_sound and train_sound.stream and not train_sound.playing:
			train_sound.play()

	# ค่อยๆ เร่งความเร็วไปทางขวา (+x)
	_current_speed = min(_current_speed + acceleration * delta, max_speed)
	position.x += _current_speed * delta

	# รอจนท้ายขบวนพ้นขอบขวา (offscreen_x) จริงๆ ก่อนค่อยซ่อน
	var left_edge_x := position.x - _total_train_width - extra_tail_margin
	if left_edge_x >= offscreen_x:
		_finished = true
		visible = false
		if train_sound and train_sound.playing:
			train_sound.stop()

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
