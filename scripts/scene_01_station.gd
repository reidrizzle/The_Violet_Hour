extends StationWalkableScene
## Continuous outdoor corridor (new_scenes 1 + 2 stitched): Taling Chan station -> crossing -> Nii Photo storefront.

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

var _beam_time: float = 0.0
var _rng := RandomNumberGenerator.new()
var _breeze_fade_in: float = 0.0
var _next_bird_timer: float = 2.4
var _next_bell_timer: float = 11.0
var _next_roof_timer: float = 6.5
var _next_train_timer: float = 8.5


func _on_scene_ready() -> void:
	_rng.randomize()
	_next_bird_timer = _rng.randf_range(3.2, 6.8)
	_next_bell_timer = _rng.randf_range(12.0, 22.0)
	_next_roof_timer = _rng.randf_range(6.0, 14.0)
	_next_train_timer = _rng.randf_range(9.5, 16.0)

	if breeze_bed_player != null:
		_ensure_loop_wav(breeze_bed_player.stream)
		breeze_bed_player.volume_db = -32.0
		if not breeze_bed_player.playing:
			breeze_bed_player.play()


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

	_next_bird_timer -= delta
	if _next_bird_timer <= 0.0:
		_next_bird_timer = _rng.randf_range(7.0, 15.0)
		_play_bird_chirp()

	_next_bell_timer -= delta
	if _next_bell_timer <= 0.0:
		_next_bell_timer = _rng.randf_range(18.0, 32.0)
		if station_bell_player != null and not station_bell_player.playing:
			station_bell_player.pitch_scale = _rng.randf_range(0.97, 1.03)
			station_bell_player.volume_db = _rng.randf_range(-20.5, -16.5)
			station_bell_player.play()

	_next_roof_timer -= delta
	if _next_roof_timer <= 0.0:
		_next_roof_timer = _rng.randf_range(10.0, 21.0)
		_play_roof_tick()

	_next_train_timer -= delta
	if _next_train_timer <= 0.0:
		_next_train_timer = _rng.randf_range(30.0, 46.0)
		if distant_train_player != null and not distant_train_player.playing:
			distant_train_player.volume_db = _rng.randf_range(-21.5, -18.5)
			distant_train_player.pitch_scale = _rng.randf_range(0.96, 1.04)
			distant_train_player.play()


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
