extends StationWalkableScene
## Floor 3 red darkroom altar hall (`new_scenes/5.jpeg`) with breaker box, answering machine, and sketchbook.

@onready var red_glow: Polygon2D = $RoomGlow/AltarRedGlow
@onready var rain_bed_player: AudioStreamPlayer = $AudioAmbience/RainBedPlayer

var _glow_time: float = 0.0
var _fade_in: float = 0.0


func _on_scene_ready() -> void:
	if rain_bed_player != null:
		_ensure_loop_wav(rain_bed_player.stream)
		rain_bed_player.volume_db = -36.0
		if not rain_bed_player.playing:
			rain_bed_player.play()


func _on_scene_process(delta: float) -> void:
	_glow_time += delta
	if red_glow != null:
		red_glow.modulate.a = 0.85 + 0.18 * sin(_glow_time * 1.45)

	if _fade_in < 1.0:
		_fade_in = minf(1.0, _fade_in + delta * 1.1)
		if rain_bed_player != null:
			rain_bed_player.volume_db = lerpf(-36.0, -24.5, _fade_in)
