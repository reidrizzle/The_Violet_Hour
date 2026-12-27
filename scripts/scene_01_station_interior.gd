extends StationWalkableScene
## Taling Chan station interior ticket hall with afternoon light shafts and quiet indoor acoustics.

@export_group("Train Schedule (Hours 0-24)")
@export var schedule_hours: PackedFloat32Array = PackedFloat32Array([8.5, 17.5]) # 08:30 และ 17:30
@export var schedule_window_minutes: float = 3.0 # ระยะเวลาที่ถือว่าอยู่ในรอบรถไฟนั้น (นาทีในเกม)

@onready var sunbeams: Node2D = $Sunbeams
@onready var breeze_bed_player: AudioStreamPlayer = $AudioAmbience/BreezeBedPlayer
@onready var distant_train_player: AudioStreamPlayer = $AudioAmbience/DistantTrainPlayer

var _beam_time: float = 0.0
var _fade_in: float = 0.0
var _rng := RandomNumberGenerator.new()
var _last_day_key: int = -1
var _triggered_slots: Dictionary = {}


func _on_scene_ready() -> void:
	_rng.randomize()
	if _game_clock == null:
		_game_clock = get_node_or_null("/root/GameClock")

	if breeze_bed_player != null:
		_ensure_loop_wav(breeze_bed_player.stream)
		breeze_bed_player.volume_db = -34.0
		if not breeze_bed_player.playing:
			breeze_bed_player.play()


func _on_scene_process(delta: float) -> void:
	if _game_clock == null:
		_game_clock = get_node_or_null("/root/GameClock")

	_beam_time += delta
	if sunbeams != null:
		var is_night := _is_night_now()
		var base_alpha := 0.12 if is_night else 0.90
		var wave_amp := 0.03 if is_night else 0.08
		sunbeams.modulate.a = clampf(base_alpha + wave_amp * sin(_beam_time * 0.55), 0.0, 1.0)

	if _fade_in < 1.0:
		_fade_in = minf(1.0, _fade_in + delta * 1.1)
		if breeze_bed_player != null:
			breeze_bed_player.volume_db = lerpf(-34.0, -21.0, _fade_in)

	_check_scheduled_train()


func _check_scheduled_train() -> void:
	if _game_clock == null or not ("game_seconds" in _game_clock):
		return

	var total_sec: float = float(_game_clock.game_seconds)
	var day_index: int = int(total_sec / 86400.0)
	if day_index != _last_day_key:
		_last_day_key = day_index
		_triggered_slots.clear()

	var current_hour: float = fposmod(total_sec / 3600.0, 24.0)
	var window_hours: float = maxf(schedule_window_minutes, 0.5) / 60.0

	for i in range(schedule_hours.size()):
		var target_h: float = schedule_hours[i]
		if current_hour >= target_h and current_hour <= (target_h + window_hours):
			if not _triggered_slots.has(i):
				_triggered_slots[i] = true
				_play_scheduled_train()


func _play_scheduled_train() -> void:
	if distant_train_player != null and not distant_train_player.playing:
		distant_train_player.volume_db = -25.0
		distant_train_player.pitch_scale = _rng.randf_range(0.95, 1.03)
		distant_train_player.play()


func _is_night_now() -> bool:
	if _game_clock != null and _game_clock.has_method("is_night_time"):
		return bool(_game_clock.call("is_night_time"))
	return false
