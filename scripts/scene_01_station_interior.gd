extends StationWalkableScene
## Taling Chan station interior ticket hall with afternoon light shafts and quiet indoor acoustics.

@onready var sunbeams: Node2D = $Sunbeams
@onready var breeze_bed_player: AudioStreamPlayer = $AudioAmbience/BreezeBedPlayer
@onready var distant_train_player: AudioStreamPlayer = $AudioAmbience/DistantTrainPlayer

var _beam_time: float = 0.0
var _fade_in: float = 0.0
var _rng := RandomNumberGenerator.new()
var _next_train_timer: float = 18.0


func _on_scene_ready() -> void:
	_rng.randomize()
	_next_train_timer = _rng.randf_range(16.0, 30.0)
	if breeze_bed_player != null:
		_ensure_loop_wav(breeze_bed_player.stream)
		breeze_bed_player.volume_db = -34.0
		if not breeze_bed_player.playing:
			breeze_bed_player.play()


func _on_scene_process(delta: float) -> void:
	_beam_time += delta
	if sunbeams != null:
		sunbeams.modulate.a = 0.90 + 0.08 * sin(_beam_time * 0.55)

	if _fade_in < 1.0:
		_fade_in = minf(1.0, _fade_in + delta * 1.1)
		if breeze_bed_player != null:
			breeze_bed_player.volume_db = lerpf(-34.0, -21.0, _fade_in)

	_next_train_timer -= delta
	if _next_train_timer <= 0.0:
		_next_train_timer = _rng.randf_range(32.0, 48.0)
		if distant_train_player != null and not distant_train_player.playing:
			distant_train_player.volume_db = -25.0
			distant_train_player.pitch_scale = _rng.randf_range(0.95, 1.03)
			distant_train_player.play()
