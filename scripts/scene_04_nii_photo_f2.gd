extends StationWalkableScene
## Floor 2 darkroom lab and bedroom (`new_scenes/4.jpeg`) linking Floor 1 and Floor 3 stairs.

@onready var window_shaft: Polygon2D = $RoomGlow/WindowSunlightShaft
@onready var breeze_bed_player: AudioStreamPlayer = $AudioAmbience/BreezeBedPlayer

var _glow_time: float = 0.0
var _fade_in: float = 0.0


func _on_scene_ready() -> void:
	if breeze_bed_player != null:
		_ensure_loop_wav(breeze_bed_player.stream)
		breeze_bed_player.volume_db = -36.0
		if not breeze_bed_player.playing:
			breeze_bed_player.play()


func _on_scene_process(delta: float) -> void:
	_glow_time += delta
	if window_shaft != null:
		window_shaft.color.a = 0.042 + 0.012 * sin(_glow_time * 0.65)

	if _fade_in < 1.0:
		_fade_in = minf(1.0, _fade_in + delta * 1.1)
		if breeze_bed_player != null:
			breeze_bed_player.volume_db = lerpf(-36.0, -24.0, _fade_in)
