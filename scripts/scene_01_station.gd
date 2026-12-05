extends Node2D
## First playable scene: Taling Chan station platform with swaying foliage,
## warm afternoon sunbeams, station ambience, and walkable character.

const BIRD_CALLS: Array[AudioStream] = [
	preload("res://assets/audio/sfx/bird_chirp_01.wav"),
	preload("res://assets/audio/sfx/bird_chirp_02.wav"),
	preload("res://assets/audio/sfx/bird_chirp_03.wav"),
]

const ROOF_TICKS: Array[AudioStream] = [
	preload("res://assets/audio/sfx/tin_roof_tick_01.wav"),
	preload("res://assets/audio/sfx/tin_roof_tick_02.wav"),
]

@onready var player: PlayerController = $Stage/Player
@onready var sunbeams: Node2D = $Sunbeams
@onready var controls_panel: PanelContainer = $HUD/ControlsMargin/ControlsPanel

@onready var breeze_bed_player: AudioStreamPlayer = $AudioAmbience/BreezeBedPlayer
@onready var bird_call_player: AudioStreamPlayer2D = $AudioAmbience/BirdCallPlayer
@onready var station_bell_player: AudioStreamPlayer2D = $AudioAmbience/StationBellPlayer
@onready var roof_tick_player: AudioStreamPlayer2D = $AudioAmbience/RoofTickPlayer
@onready var distant_train_player: AudioStreamPlayer = $AudioAmbience/DistantTrainPlayer

var _walk_elapsed: float = 0.0
var _hint_alpha: float = 1.0
var _beam_time: float = 0.0

var _rng := RandomNumberGenerator.new()
var _breeze_fade_in: float = 0.0
var _next_bird_timer: float = 2.4
var _next_bell_timer: float = 11.0
var _next_roof_timer: float = 6.5
var _next_train_timer: float = 8.5


func _ready() -> void:
	_rng.randomize()
	_next_bird_timer = _rng.randf_range(2.8, 6.2)
	_next_bell_timer = _rng.randf_range(10.5, 19.0)
	_next_roof_timer = _rng.randf_range(5.5, 13.0)
	_next_train_timer = _rng.randf_range(8.5, 14.5)

	if breeze_bed_player != null:
		_ensure_loop_wav(breeze_bed_player.stream)
		breeze_bed_player.volume_db = -32.0
		if not breeze_bed_player.playing:
			breeze_bed_player.play()


func _ensure_loop_wav(stream: AudioStream) -> void:
	var wav := stream as AudioStreamWAV
	if wav == null:
		return
	if wav.loop_mode != AudioStreamWAV.LOOP_FORWARD:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		var channels := 2 if wav.stereo else 1
		var bytes_per_sample := 1 if wav.format == AudioStreamWAV.FORMAT_8_BITS else 2
		var bytes_per_frame := channels * bytes_per_sample
		if bytes_per_frame > 0 and not wav.data.is_empty():
			wav.loop_end = wav.data.size() / bytes_per_frame


func _process(delta: float) -> void:
	_beam_time += delta
	if sunbeams != null:
		sunbeams.modulate.a = 0.88 + 0.12 * sin(_beam_time * 0.75)

	_update_ambience(delta)

	if player != null and player.is_moving:
		_walk_elapsed += delta

	if _walk_elapsed >= 1.8 and controls_panel != null and _hint_alpha > 0.0:
		_hint_alpha = maxf(0.0, _hint_alpha - delta * 0.55)
		controls_panel.modulate.a = _hint_alpha
		if _hint_alpha <= 0.001:
			controls_panel.visible = false


func _update_ambience(delta: float) -> void:
	if _breeze_fade_in < 1.0:
		_breeze_fade_in = minf(1.0, _breeze_fade_in + delta * 0.95)
		if breeze_bed_player != null:
			breeze_bed_player.volume_db = lerpf(-32.0, -11.0, _breeze_fade_in)

	_next_bird_timer -= delta
	if _next_bird_timer <= 0.0:
		_next_bird_timer = _rng.randf_range(6.0, 14.0)
		_play_bird_chirp()

	_next_bell_timer -= delta
	if _next_bell_timer <= 0.0:
		_next_bell_timer = _rng.randf_range(16.0, 29.0)
		if station_bell_player != null and not station_bell_player.playing:
			station_bell_player.pitch_scale = _rng.randf_range(0.97, 1.03)
			station_bell_player.volume_db = _rng.randf_range(-19.5, -15.5)
			station_bell_player.play()

	_next_roof_timer -= delta
	if _next_roof_timer <= 0.0:
		_next_roof_timer = _rng.randf_range(9.0, 19.0)
		_play_roof_tick()

	_next_train_timer -= delta
	if _next_train_timer <= 0.0:
		_next_train_timer = _rng.randf_range(28.0, 44.0)
		if distant_train_player != null and not distant_train_player.playing:
			distant_train_player.volume_db = _rng.randf_range(-20.5, -17.5)
			distant_train_player.pitch_scale = _rng.randf_range(0.96, 1.04)
			distant_train_player.play()


func _play_bird_chirp() -> void:
	if bird_call_player == null or BIRD_CALLS.is_empty():
		return
	var canopy_xs: Array[float] = [1120.0, 1680.0, 2240.0, 2580.0]
	var canopy_x: float = canopy_xs[_rng.randi_range(0, canopy_xs.size() - 1)]
	bird_call_player.position = Vector2(canopy_x + _rng.randf_range(-90.0, 90.0), _rng.randf_range(470.0, 620.0))
	bird_call_player.stream = BIRD_CALLS[_rng.randi_range(0, BIRD_CALLS.size() - 1)]
	bird_call_player.pitch_scale = _rng.randf_range(0.93, 1.09)
	bird_call_player.volume_db = _rng.randf_range(-16.0, -11.5)
	bird_call_player.play()


func _play_roof_tick() -> void:
	if roof_tick_player == null or ROOF_TICKS.is_empty():
		return
	roof_tick_player.position = Vector2(_rng.randf_range(420.0, 2320.0), _rng.randf_range(340.0, 415.0))
	roof_tick_player.stream = ROOF_TICKS[_rng.randi_range(0, ROOF_TICKS.size() - 1)]
	roof_tick_player.pitch_scale = _rng.randf_range(0.88, 1.15)
	roof_tick_player.volume_db = _rng.randf_range(-21.0, -16.5)
	roof_tick_player.play()
