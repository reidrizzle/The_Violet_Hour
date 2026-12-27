extends StationWalkableScene

const BIRD_CALLS: Array[AudioStream] = [
	preload("res://assets/audio/sfx/bird_chirp_01.wav"),
	preload("res://assets/audio/sfx/bird_chirp_02.wav"),
	preload("res://assets/audio/sfx/bird_chirp_03.wav"),
]

const ROOF_TICKS: Array[AudioStream] = [
	preload("res://assets/audio/sfx/tin_roof_tick_01.wav"),
	preload("res://assets/audio/sfx/tin_roof_tick_02.wav"),
]

@onready var sunbeams: Node2D = $Sunbeams
@onready var crossing_signal_l: Polygon2D = $EveningGlows/CrossingSignalGlowL
@onready var crossing_signal_r: Polygon2D = $EveningGlows/CrossingSignalGlowR
@onready var red_window_glow: Polygon2D = $EveningGlows/NiiPhotoRedWindowGlow
@onready var breeze_bed_player: AudioStreamPlayer = $AudioAmbience/BreezeBedPlayer
@onready var bird_call_player: AudioStreamPlayer2D = $AudioAmbience/BirdCallPlayer
@onready var station_bell_player: AudioStreamPlayer2D = $AudioAmbience/StationBellPlayer
@onready var roof_tick_player: AudioStreamPlayer2D = $AudioAmbience/RoofTickPlayer
@onready var distant_train_player: AudioStreamPlayer = $AudioAmbience/DistantTrainPlayer
@onready var audio_ambience: Node = $AudioAmbience

var _beam_time: float = 0.0
var _rng := RandomNumberGenerator.new()
var _breeze_fade_in: float = 0.0
var _next_bird_timer: float = 2.4
var _next_roof_timer: float = 6.5
var _train_sound_started: bool = false


func _on_scene_ready() -> void:
	_rng.randomize()
	_next_bird_timer = _rng.randf_range(3.2, 6.8)
	_next_roof_timer = _rng.randf_range(6.0, 14.0)

	if station_bell_player != null:
		station_bell_player.stop()
	if distant_train_player != null:
		distant_train_player.stop()

	if breeze_bed_player != null:
		_ensure_loop_wav(breeze_bed_player.stream)
		breeze_bed_player.volume_db = -32.0
		if not breeze_bed_player.playing:
			breeze_bed_player.play()

	var gs := get_node_or_null("/root/GameState")
	if gs != null and str(gs.climax_stage) == "A":
		call_deferred("_start_climax_a")


func _on_custom_hotspot_triggered(spot: InspectHotspot) -> bool:
	if super._on_custom_hotspot_triggered(spot):
		return true
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return false

	if spot.hotspot_id == "convex_mirror" and gs.has_item("O1") and not gs.get_flag("ritual_step1"):
		gs.set_flag("ritual_step1", true)
		var gui := get_node_or_null("/root/GlobalUi")
		if gui != null and gui.has_method("show_status_toast"):
			gui.show_status_toast("ขั้นที่ 1: วางกระทงขอขมาเจ้าที่ที่ทางสามแพร่งสำเร็จ!")
		return true
	return false


var _climax_a_round: int = 0


func _start_climax_a() -> void:
	_climax_a_round = 1
	_run_climax_a_round()


func _run_climax_a_round() -> void:
	var gui := get_node_or_null("/root/GlobalUi")
	var gs := get_node_or_null("/root/GameState")
	if gui == null or gs == null:
		return

	var ask_ui: Node = gui.get("ask_dialogue_ui")
	if ask_ui != null and not ask_ui.encounter_finished.is_connected(_on_climax_a_round_done):
		ask_ui.encounter_finished.connect(_on_climax_a_round_done)

	if _climax_a_round == 1:
		gui.start_ask_encounter({
			"speaker": "เสียงเรียก",
			"line": "[ก๊อก ก๊อก] พี่ปั้น... รอหนูก่อน หนูวาดเสร็จแล้ว...",
			"repeat_line": "[ก๊อก ก๊อก] พี่ปั้น... รอหนูก่อน หนูวาดเสร็จแล้ว...",
			"is_ghost": true,
			"climax_a": true,
		})
	elif _climax_a_round == 2:
		gs.add_ghost_step(1)
		gui.start_ask_encounter({
			"speaker": "ป้าศรี",
			"line": "ใครเรียกชื่ออย่าเพิ่งตอบรับ...",
			"repeat_line": "ใครเรียกชื่ออย่าเพิ่งตอบรับ...",
			"is_ghost": true,
			"climax_a": true,
		})
	elif _climax_a_round == 3:
		gs.add_ghost_step(1)
		gui.start_ask_encounter({
			"speaker": "ลุงชิต",
			"line": "No, this is Meow-Meow — ลุงขวางไม้กั้นไว้แล้ว รีบตอบลุงเร็ว!",
			"is_ghost": false,
			"new_lines": ["ฉันชื่อต้มยำกุ้ง!", "ไม่ใช่ ชื่อผัดกะเพรา!"],
			"climax_a": true,
		})


func _on_climax_a_round_done(_result: String) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or str(gs.climax_stage) != "A":
		return
	_climax_a_round += 1
	if _climax_a_round <= 3:
		call_deferred("_run_climax_a_round")
	else:
		var gui := get_node_or_null("/root/GlobalUi")
		if gui != null:
			var ask_ui: Node = gui.get("ask_dialogue_ui")
			if ask_ui != null and ask_ui.encounter_finished.is_connected(_on_climax_a_round_done):
				ask_ui.encounter_finished.disconnect(_on_climax_a_round_done)
		gs.reset_ghost_steps()
		gs.climax_stage = "B"
		gs.status_message_requested.emit("ผ่านช่วง A! ลุงชิตกดไม้กั้นไว้ได้ — พาแม่ขึ้นบันไดชั้น 2 (ช่วง B)")
		var router := get_node_or_null("/root/SceneRouter")
		if router != null:
			router.transition_to_scene("res://scenes/scene_04_nii_photo_f2.tscn", Vector2(290.0, 1215.0), true)


func _on_scene_process(delta: float) -> void:
	_beam_time += delta
	if sunbeams != null:
		sunbeams.modulate.a = 0.90 + 0.10 * sin(_beam_time * 0.62)

	if crossing_signal_l != null and crossing_signal_r != null:
		var sig := sin(_beam_time * 3.1)
		crossing_signal_l.color.a = 0.06 + 0.24 * maxf(0.0, sig)
		crossing_signal_r.color.a = 0.06 + 0.24 * maxf(0.0, -sig)

	if red_window_glow != null:
		red_window_glow.modulate.a = 0.85 + 0.20 * sin(_beam_time * 1.45)

	if _breeze_fade_in < 1.0:
		_breeze_fade_in = minf(1.0, _breeze_fade_in + delta * 0.95)
		if breeze_bed_player != null:
			breeze_bed_player.volume_db = lerpf(-32.0, -14.5, _breeze_fade_in)

	# เสียงนก: ดังเฉพาะช่วงเช้า - เย็น (เช่น 05:30 - 17:30)
	if _is_bird_time():
		_next_bird_timer -= delta
		if _next_bird_timer <= 0.0:
			_next_bird_timer = _rng.randf_range(7.0, 15.0)
			_play_bird_chirp()
	else:
		if bird_call_player != null and bird_call_player.playing:
			bird_call_player.stop()

	# เสียงหลังคาสังกะสี
	_next_roof_timer -= delta
	if _next_roof_timer <= 0.0:
		_next_roof_timer = _rng.randf_range(10.0, 21.0)
		_play_roof_tick()


# เรียกเมื่อรถไฟเริ่มเข้ามา/วิ่งผ่าน
func start_train_audio() -> void:
	if _train_sound_started:
		return
	_train_sound_started = true

	if station_bell_player != null and not station_bell_player.playing:
		station_bell_player.pitch_scale = _rng.randf_range(0.97, 1.03)
		station_bell_player.volume_db = _rng.randf_range(-19.5, -15.5)
		station_bell_player.play()

	if distant_train_player != null and not distant_train_player.playing:
		distant_train_player.volume_db = _rng.randf_range(-20.0, -17.0)
		distant_train_player.pitch_scale = _rng.randf_range(0.96, 1.04)
		distant_train_player.play()


# เรียกเมื่อรถไฟวิ่งพ้นไปแล้ว
func stop_train_audio() -> void:
	_train_sound_started = false
	if station_bell_player != null:
		station_bell_player.stop()
	if distant_train_player != null:
		distant_train_player.stop()


func _is_bird_time() -> bool:
	if audio_ambience != null and "is_night" in audio_ambience:
		if bool(audio_ambience.get("is_night")):
			return false
	# หาก game_clock มีชั่วโมงแบบ float (0.0 - 24.0) สามารถปรับช่วงเวลาละเอียดขึ้นได้
	var clock: Node = audio_ambience.get("game_clock") if audio_ambience != null and "game_clock" in audio_ambience else null
	if clock != null and "current_hour" in clock:
		var h: float = float(clock.get("current_hour"))
		return h >= 5.5 and h <= 17.5
	return true


func _play_bird_chirp() -> void:
	if bird_call_player == null or BIRD_CALLS.is_empty():
		return
	var canopy_xs: Array[float] = [1050.0, 1650.0, 2240.0, 3150.0, 4350.0]
	var canopy_x: float = canopy_xs[_rng.randi_range(0, canopy_xs.size() - 1)]
	bird_call_player.position = Vector2(canopy_x + _rng.randf_range(-90.0, 90.0), _rng.randf_range(440.0, 620.0))
	bird_call_player.stream = BIRD_CALLS[_rng.randi_range(0, BIRD_CALLS.size() - 1)]
	bird_call_player.pitch_scale = _rng.randf_range(0.93, 1.09)
	bird_call_player.volume_db = _rng.randf_range(-17.5, -13.0)
	bird_call_player.play()


func _play_roof_tick() -> void:
	if roof_tick_player == null or ROOF_TICKS.is_empty():
		return
	roof_tick_player.position = Vector2(_rng.randf_range(420.0, 2000.0), _rng.randf_range(290.0, 360.0))
	roof_tick_player.stream = ROOF_TICKS[_rng.randi_range(0, ROOF_TICKS.size() - 1)]
	roof_tick_player.pitch_scale = _rng.randf_range(0.88, 1.15)
	roof_tick_player.volume_db = _rng.randf_range(-22.0, -17.5)
	roof_tick_player.play()
