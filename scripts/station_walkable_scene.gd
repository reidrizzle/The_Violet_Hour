class_name StationWalkableScene
extends Node2D
## Shared base controller for walkable station exterior and interior scenes:
## handles spawn overrides, floating [E] prompts, Thai typewriter dialogue, and doorway transitions.

const UI_PROMPT_TICK: AudioStream = preload("res://assets/audio/sfx/ui_prompt_tick.wav")
const UI_ADVANCE_SFX: AudioStream = preload("res://assets/audio/sfx/ui_advance.wav")
const DOOR_ENTER_SFX: AudioStream = preload("res://assets/audio/sfx/door_wood_enter.wav")
const TYPEWRITER_CHARS_PER_SEC: float = 46.0

@onready var player: PlayerController = $Stage/Player
@onready var controls_panel: PanelContainer = $HUD/ControlsMargin/ControlsPanel
@onready var interactables: Node2D = $Interactables
@onready var world_prompt: Node2D = $WorldPrompt
@onready var world_prompt_panel: PanelContainer = $WorldPrompt/PromptPanel
@onready var world_prompt_label: Label = $WorldPrompt/PromptPanel/Margin/Row/PromptTextLabel

@onready var observation_panel: PanelContainer = $ObservationLayer/ObservationBox
@onready var observation_line_label: Label = $ObservationLayer/ObservationBox/Margin/VBox/LineLabel
@onready var observation_hint_label: Label = $ObservationLayer/ObservationBox/Margin/VBox/ContinueHint

@onready var ui_audio_player: AudioStreamPlayer = $AudioAmbience/UIInteractPlayer
@onready var hotspot_sfx_player: AudioStreamPlayer2D = $AudioAmbience/HotspotSFXPlayer

var _walk_elapsed: float = 0.0
var _hint_alpha: float = 1.0
var _hover_time: float = 0.0
var _active_hotspot: InspectHotspot = null
var _prompt_alpha: float = 0.0

var _is_observing: bool = false
var _obs_lines: PackedStringArray = PackedStringArray()
var _obs_index: int = 0
var _obs_char_progress: float = 0.0


func _ready() -> void:
	if Engine.has_singleton("SceneRouter") or has_node("/root/SceneRouter"):
		var router := get_node("/root/SceneRouter")
		if router != null:
			router.consume_spawn_for(player)

	if world_prompt != null:
		world_prompt.visible = false
		world_prompt.modulate.a = 0.0
	if observation_panel != null:
		observation_panel.visible = false

	_on_scene_ready()


func _on_scene_ready() -> void:
	pass


func _process(delta: float) -> void:
	_hover_time += delta
	_on_scene_process(delta)
	_update_hotspot_prompt(delta)
	_update_observation_typewriter(delta)

	if player != null and player.is_moving:
		_walk_elapsed += delta

	if _walk_elapsed >= 2.2 and controls_panel != null and _hint_alpha > 0.0:
		_hint_alpha = maxf(0.0, _hint_alpha - delta * 0.55)
		controls_panel.modulate.a = _hint_alpha
		if _hint_alpha <= 0.001:
			controls_panel.visible = false


func _on_scene_process(_delta: float) -> void:
	pass


func _unhandled_input(event: InputEvent) -> void:
	if _is_action_interact_pressed(event):
		trigger_interact()
		get_viewport().set_input_as_handled()
	elif _is_observing and event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		if kev.keycode == KEY_ESCAPE:
			close_observation()
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_SPACE:
			trigger_interact()
			get_viewport().set_input_as_handled()


func _is_action_interact_pressed(event: InputEvent) -> bool:
	if InputMap.has_action("interact"):
		return event.is_action_pressed("interact")
	return event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_E


func trigger_interact() -> void:
	if _is_observing:
		_advance_observation()
		return
	if _active_hotspot == null:
		return
	if _active_hotspot.is_door_transition():
		_enter_door_hotspot(_active_hotspot)
	elif not _on_custom_hotspot_triggered(_active_hotspot):
		_open_observation(_active_hotspot)


func _on_custom_hotspot_triggered(_spot: InspectHotspot) -> bool:
	return false


func get_active_hotspot() -> InspectHotspot:
	return _active_hotspot


func is_observing() -> bool:
	return _is_observing


func _enter_door_hotspot(spot: InspectHotspot) -> void:
	if player != null:
		player.controls_enabled = false
	var door_sound := spot.inspect_sfx if spot.inspect_sfx != null else DOOR_ENTER_SFX
	var router := get_node_or_null("/root/SceneRouter")
	if router != null:
		router.transition_to_scene(spot.target_scene_path, spot.target_spawn_pos, spot.target_face_right, door_sound)
	else:
		get_tree().change_scene_to_file(spot.target_scene_path)


func close_observation() -> void:
	_is_observing = false
	_obs_lines = PackedStringArray()
	_obs_index = 0
	if observation_panel != null:
		observation_panel.visible = false
	if player != null:
		player.controls_enabled = true
	_play_ui_sfx(UI_ADVANCE_SFX, -11.0, 0.92)


func _open_observation(spot: InspectHotspot) -> void:
	if spot == null or spot.observation_lines.is_empty():
		return
	_is_observing = true
	_obs_lines = spot.observation_lines
	_obs_index = 0
	if player != null:
		player.controls_enabled = false
	if world_prompt != null:
		world_prompt.visible = false
	_show_observation_line(0)
	if observation_panel != null:
		observation_panel.visible = true
	_play_ui_sfx(UI_ADVANCE_SFX, -9.5, 1.0)
	if spot.inspect_sfx != null and hotspot_sfx_player != null:
		hotspot_sfx_player.position = spot.global_position + Vector2(0.0, -350.0)
		hotspot_sfx_player.stream = spot.inspect_sfx
		hotspot_sfx_player.volume_db = -9.0
		hotspot_sfx_player.play()


func _advance_observation() -> void:
	if observation_line_label == null:
		close_observation()
		return
	var full_chars := observation_line_label.get_total_character_count()
	if observation_line_label.visible_characters >= 0 and observation_line_label.visible_characters < full_chars:
		observation_line_label.visible_characters = full_chars
		_play_ui_sfx(UI_PROMPT_TICK, -13.0, 1.05)
		return
	if _obs_index + 1 < _obs_lines.size():
		_obs_index += 1
		_show_observation_line(_obs_index)
		_play_ui_sfx(UI_ADVANCE_SFX, -10.0, 1.04)
	else:
		close_observation()


func _show_observation_line(idx: int) -> void:
	if observation_line_label == null or idx < 0 or idx >= _obs_lines.size():
		return
	observation_line_label.text = _obs_lines[idx]
	observation_line_label.visible_characters = 0
	_obs_char_progress = 0.0
	if observation_hint_label != null:
		var has_more := (idx + 1) < _obs_lines.size()
		observation_hint_label.text = "[E] อ่านต่อ" if has_more else "[E] ปิด"


func _update_hotspot_prompt(delta: float) -> void:
	if player == null or interactables == null or world_prompt == null:
		return
	if _is_observing:
		world_prompt.visible = false
		return

	var nearest := _find_nearest_hotspot()
	if nearest != _active_hotspot:
		_active_hotspot = nearest
		if _active_hotspot != null:
			if world_prompt_label != null:
				world_prompt_label.text = _active_hotspot.prompt_label
			_play_ui_sfx(UI_PROMPT_TICK, -15.0, 1.0)

	if _active_hotspot != null:
		_prompt_alpha = minf(1.0, _prompt_alpha + delta * 7.5)
		var hover_y := sin(_hover_time * 2.4) * 2.0
		world_prompt.global_position = _active_hotspot.global_position + _active_hotspot.prompt_offset + Vector2(0.0, hover_y)
		if world_prompt_panel != null:
			var min_sz := world_prompt_panel.get_combined_minimum_size()
			world_prompt_panel.size = min_sz
			world_prompt_panel.position = Vector2(-min_sz.x * 0.5, -min_sz.y * 0.5)
		world_prompt.visible = true
		world_prompt.modulate.a = _prompt_alpha
	else:
		_prompt_alpha = maxf(0.0, _prompt_alpha - delta * 8.5)
		world_prompt.modulate.a = _prompt_alpha
		if _prompt_alpha <= 0.005:
			world_prompt.visible = false


func _find_nearest_hotspot() -> InspectHotspot:
	var best: InspectHotspot = null
	var best_dist := INF
	for child in interactables.get_children():
		var spot := child as InspectHotspot
		if spot == null or not spot.active:
			continue
		var d := spot.horizontal_distance_to(player.global_position)
		if d <= spot.interaction_radius and d < best_dist:
			best = spot
			best_dist = d
	return best


func _update_observation_typewriter(delta: float) -> void:
	if not _is_observing or observation_line_label == null:
		return
	var total := observation_line_label.get_total_character_count()
	if observation_line_label.visible_characters >= 0 and observation_line_label.visible_characters < total:
		_obs_char_progress += delta * TYPEWRITER_CHARS_PER_SEC
		observation_line_label.visible_characters = mini(total, int(_obs_char_progress))


func _play_ui_sfx(stream: AudioStream, vol_db: float, pitch: float) -> void:
	if ui_audio_player == null or stream == null:
		return
	ui_audio_player.stream = stream
	ui_audio_player.volume_db = vol_db
	ui_audio_player.pitch_scale = pitch
	ui_audio_player.play()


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
			wav.loop_end = int(wav.data.size() / float(bytes_per_frame))
