extends StationWalkableScene
## Floor 1 of Nii Photo studio (`new_scenes/3.jpeg`) and dining room with stairs to Floor 2.

@onready var sunbeams: Node2D = $Sunbeams
@onready var breeze_bed_player: AudioStreamPlayer = $AudioAmbience/BreezeBedPlayer
@onready var distant_train_player: AudioStreamPlayer = $AudioAmbience/DistantTrainPlayer

var _beam_time: float = 0.0
var _fade_in: float = 0.0
var _rng := RandomNumberGenerator.new()
var _next_train_timer: float = 20.0


func _on_scene_ready() -> void:
	_rng.randomize()
	_next_train_timer = _rng.randf_range(18.0, 32.0)
	if breeze_bed_player != null:
		_ensure_loop_wav(breeze_bed_player.stream)
		breeze_bed_player.volume_db = -36.0
		if not breeze_bed_player.playing:
			breeze_bed_player.play()


func _on_scene_process(delta: float) -> void:
	_beam_time += delta
	if sunbeams != null:
		var hour := 12.0
		if _game_clock != null and _game_clock.has_method("get_current_hour"):
			hour = float(_game_clock.call("get_current_hour"))
		var evening_fade := 1.0 - clampf((hour - 16.5) / 1.5, 0.0, 1.0)
		var base_alpha := lerpf(0.0, 0.88, evening_fade)
		var wave_amp := lerpf(0.0, 0.10, evening_fade)
		sunbeams.modulate.a = clampf(base_alpha + wave_amp * sin(_beam_time * 0.58), 0.0, 1.0)

	if _fade_in < 1.0:
		_fade_in = minf(1.0, _fade_in + delta * 1.1)
		if breeze_bed_player != null:
			breeze_bed_player.volume_db = lerpf(-36.0, -23.0, _fade_in)

	_next_train_timer -= delta
	if _next_train_timer <= 0.0:
		_next_train_timer = _rng.randf_range(34.0, 50.0)
		if distant_train_player != null and not distant_train_player.playing:
			distant_train_player.volume_db = -26.0
			distant_train_player.pitch_scale = _rng.randf_range(0.95, 1.03)
			distant_train_player.play()


func _on_custom_hotspot_triggered(spot: InspectHotspot) -> bool:
	if super._on_custom_hotspot_triggered(spot):
		return true
	var gs := get_node_or_null("/root/GameState")
	var gui := get_node_or_null("/root/GlobalUi")
	if gs == null or gui == null:
		return false

	if spot.hotspot_id == "dining_table_rice_cooker":
		if int(gs.current_day) >= 3 and not gs.get_flag("dinner_done"):
			gui.open_i2_dinner_checkpoint(false)
			return true
		elif gs.get_flag("dinner_done") and not gs.get_flag("confess"):
			gui.open_i2_dinner_checkpoint(true)
			return true

	elif spot.hotspot_id == "smudge_spot_sm2":
		if gs.sanity < 66.0:
			gs.restore_sanity(66.0 - gs.sanity)
		gui.show_status_toast("จุดรมควัน SM2: ค่าสติฟื้นคืน (%d%%)" % int(round(gs.sanity)))
		return true

	elif spot.hotspot_id == "door_exit_to_street":
		if gs.get_flag("dinner_done") and str(gs.climax_stage) == "":
			gs.climax_stage = "A"
			gs.set_day_phase(3, "midnight", 0.0)
			gs.status_message_requested.emit("เที่ยงคืน! เสียงเคาะประตูเหล็กดังขึ้น — ไคลแมกซ์ช่วง A")
			var router := get_node_or_null("/root/SceneRouter")
			if router != null:
				router.transition_to_scene("res://scenes/scene_01_station.tscn", Vector2(3860.0, 1075.0), false)
			return true

	return false
