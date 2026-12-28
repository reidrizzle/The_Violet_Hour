class_name StationWalkableScene
extends Node2D
## Shared base controller for walkable station exterior and interior scenes:
## handles spawn overrides, floating [E] prompts, Thai typewriter dialogue, doorway transitions,
## and global GameClock day/night lighting synchronization.

const UI_PROMPT_TICK: AudioStream = preload("res://assets/audio/sfx/ui_prompt_tick.wav")
const UI_ADVANCE_SFX: AudioStream = preload("res://assets/audio/sfx/ui_advance.wav")
const DOOR_ENTER_SFX: AudioStream = preload("res://assets/audio/sfx/door_wood_enter.wav")
const TYPEWRITER_CHARS_PER_SEC: float = 46.0

@export_group("Day / Night Sync")
@export var sync_day_night_lighting: bool = true
@export var use_shared_palette: bool = true
@export var is_indoor_scene: bool = false
@export var always_dark_flashlight_allowed: bool = false
@export var day_tint: Color = Color(1.0, 1.0, 1.0, 1.0)
@export var dusk_tint: Color = Color(0.74, 0.58, 0.68, 1.0)
@export var night_outdoor_tint: Color = Color(0.32, 0.36, 0.52, 1.0)
@export var night_indoor_tint: Color = Color(0.32, 0.32, 0.44, 1.0)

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
var _last_logged_npc: Node = null
var _prompt_alpha: float = 0.0

var _is_observing: bool = false
var _obs_lines: PackedStringArray = PackedStringArray()
var _obs_index: int = 0
var _obs_char_progress: float = 0.0

var _scene_modulate: CanvasModulate = null
var _game_clock: Node = null


func _ready() -> void:
	if Engine.has_singleton("SceneRouter") or has_node("/root/SceneRouter"):
		var router := get_node("/root/SceneRouter")
		if router != null:
			router.consume_spawn_for(player)

	if world_prompt != null:
		world_prompt.visible = false
		world_prompt.modulate.a = 0.0
		var unshaded := CanvasItemMaterial.new()
		unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		_apply_material_recursive(world_prompt, unshaded)
	if observation_panel != null:
		observation_panel.visible = false

	_setup_global_time_sync()
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("set_dark_zone"):
		gs.set_dark_zone(always_dark_flashlight_allowed)
	_on_scene_ready()


func _on_scene_ready() -> void:
	pass


func _process(delta: float) -> void:
	_hover_time += delta
	_apply_global_lighting()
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
	var gs := get_node_or_null("/root/GameState")
	if gs != null and bool(gs.camera_raised) and not _is_observing:
		var mouse_shoot := event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
		var shoot_pressed := _is_action_interact_pressed(event) or mouse_shoot
		if shoot_pressed:
			_trigger_camera_capture()
			get_viewport().set_input_as_handled()
			return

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


func _trigger_camera_capture() -> void:
	var gs := get_node_or_null("/root/GameState")
	var gui := get_node_or_null("/root/GlobalUi")
	if gs == null:
		return

	if _active_hotspot != null and _active_hotspot.reward_type == "memory" and _active_hotspot.active:
		if _active_hotspot.is_locked():
			if gui != null and gui.has_method("show_status_toast"):
				gui.show_status_toast(_active_hotspot.get_locked_reason())
			_play_ui_sfx(UI_PROMPT_TICK, -11.0, 0.85)
			return
		var reward_msg := _active_hotspot.grant_reward()
		_trigger_camera_shutter_flash()
		if not reward_msg.is_empty() and gui != null and gui.has_method("show_status_toast"):
			gui.show_status_toast(reward_msg)
		if not _active_hotspot.observation_lines.is_empty():
			_open_observation(_active_hotspot)
		return

	var ok: bool = gs.consume_free_frame({
		"scene": name,
		"day": int(gs.current_day),
		"time": gs.get_time_string(),
		"x": int(round(player.global_position.x)) if player != null else 0,
	})
	if ok:
		_trigger_camera_shutter_flash()
		if gui != null and gui.has_method("show_status_toast"):
			gui.show_status_toast("ถ่ายภาพอิสระ (%d / 25 เฟรม)" % int(gs.used_free_frames))


func trigger_interact() -> void:
	if _is_observing:
		_advance_observation()
		return
	if player != null and "nearby_npc" in player and player.nearby_npc != null and is_instance_valid(player.nearby_npc):
		var npc_node := player.nearby_npc
		if npc_node.has_method("interact"):
			npc_node.interact()
		elif npc_node.has_method("start_dialogue"):
			npc_node.start_dialogue()
		return
	if _active_hotspot == null:
		return
	if _active_hotspot.is_locked():
		var gui := get_node_or_null("/root/GlobalUi")
		if gui != null and gui.has_method("show_status_toast"):
			gui.show_status_toast(_active_hotspot.get_locked_reason())
		_play_ui_sfx(UI_PROMPT_TICK, -11.0, 0.85)
		return
	if _active_hotspot.is_door_transition():
		_enter_door_hotspot(_active_hotspot)
	elif not _on_custom_hotspot_triggered(_active_hotspot):
		if _active_hotspot.reward_type == "memory":
			var gs := get_node_or_null("/root/GameState")
			if gs == null or not bool(gs.camera_raised):
				var global_ui := get_node_or_null("/root/GlobalUi")
				if global_ui != null and global_ui.has_method("show_status_toast"):
					global_ui.show_status_toast("กด [Q] ยกกล้องค้าง แล้วกด [E] หรือคลิกซ้ายเพื่อถ่ายภาพ")
				_play_ui_sfx(UI_PROMPT_TICK, -11.0, 0.95)
				return
		var reward_msg := _active_hotspot.grant_reward()
		if not reward_msg.is_empty():
			var global_ui := get_node_or_null("/root/GlobalUi")
			if global_ui != null and global_ui.has_method("show_status_toast"):
				global_ui.show_status_toast(reward_msg)
			if _active_hotspot.reward_type == "memory":
				_trigger_camera_shutter_flash()
			_play_ui_sfx(_active_hotspot.inspect_sfx if _active_hotspot.inspect_sfx != null else UI_ADVANCE_SFX, -8.5, 1.05)
		if not _active_hotspot.observation_lines.is_empty():
			_open_observation(_active_hotspot)


func _apply_material_recursive(node: Node, mat: Material) -> void:
	if node is CanvasItem:
		(node as CanvasItem).material = mat
		(node as CanvasItem).use_parent_material = false
	for child in node.get_children():
		_apply_material_recursive(child, mat)


func _trigger_camera_shutter_flash() -> void:
	var shutter_sfx: AudioStream = preload("res://assets/audio/sfx/cloth_camera_01.wav")
	_play_ui_sfx(shutter_sfx, -7.0, 1.35)
	var flash_layer := CanvasLayer.new()
	flash_layer.layer = 50
	add_child(flash_layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.color = Color(1.0, 0.98, 0.92, 0.55)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_layer.add_child(rect)
	var tw := create_tween()
	tw.tween_property(rect, "color:a", 0.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.finished.connect(flash_layer.queue_free)


func _on_custom_hotspot_triggered(spot: InspectHotspot) -> bool:
	if spot is GhostApparition:
		(spot as GhostApparition).trigger_ghost_interaction()
		return true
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
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("set_dialogue_active"):
		gs.set_dialogue_active(false)
	if player != null:
		player.controls_enabled = true
	_play_ui_sfx(UI_ADVANCE_SFX, -11.0, 0.92)


func _open_observation(spot: InspectHotspot) -> void:
	if spot == null or spot.observation_lines.is_empty():
		return
	_is_observing = true
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("set_dialogue_active"):
		gs.set_dialogue_active(true)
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
	if player == null or world_prompt == null:
		return
	if _is_observing:
		_active_hotspot = null
		world_prompt.visible = false
		return

	var current_nearby: Node = player.nearby_npc if "nearby_npc" in player else null
	if current_nearby != _last_logged_npc:
		_last_logged_npc = current_nearby
		print("[StationWalkableScene] nearby_npc -> ", current_nearby, " | label_node=", world_prompt_label)

	var npc: Node2D = null
	if current_nearby != null and is_instance_valid(current_nearby):
		var candidate := current_nearby as Node2D
		var is_dialog_open := "_is_open" in candidate and bool(candidate.get("_is_open"))
		if candidate != null and not is_dialog_open:
			npc = candidate

	if npc != null:
		_active_hotspot = null
		var npc_action := "คุย"
		if "prompt_text" in npc and str(npc.get("prompt_text")) != "":
			npc_action = str(npc.get("prompt_text"))
		var npc_label := "[E] %s" % npc_action

		if world_prompt_label != null and world_prompt_label.text != npc_label:
			world_prompt_label.text = npc_label
			_play_ui_sfx(UI_PROMPT_TICK, -15.0, 1.0)

		var npc_offset := Vector2(0.0, -220.0)
		if "prompt_offset" in npc and npc.get("prompt_offset") is Vector2:
			npc_offset = npc.get("prompt_offset")

		_prompt_alpha = minf(1.0, _prompt_alpha + delta * 7.5)
		var hover_y := sin(_hover_time * 2.4) * 2.0
		world_prompt.global_position = npc.global_position + npc_offset + Vector2(0.0, hover_y)
		if world_prompt_panel != null:
			var min_sz := world_prompt_panel.get_combined_minimum_size()
			world_prompt_panel.size = min_sz
			world_prompt_panel.position = Vector2(-min_sz.x * 0.5, -min_sz.y * 0.5)
		world_prompt.visible = true
		world_prompt.modulate.a = _prompt_alpha
		return

	if interactables == null:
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


func _setup_global_time_sync() -> void:
	_game_clock = get_node_or_null("/root/GameClock")
	if not sync_day_night_lighting:
		return

	_scene_modulate = get_node_or_null("DayNightModulate") as CanvasModulate
	if _scene_modulate == null:
		_scene_modulate = CanvasModulate.new()
		_scene_modulate.name = "DayNightModulate"
		add_child(_scene_modulate)

	_apply_global_lighting()


func _get_effective_tints() -> Dictionary:
	var out := {
		"day": day_tint,
		"dusk": dusk_tint,
		"night_out": night_outdoor_tint,
		"night_in": night_indoor_tint,
	}
	if use_shared_palette and _game_clock != null:
		if "shared_day_tint" in _game_clock:
			out["day"] = _game_clock.shared_day_tint
		if "shared_dusk_tint" in _game_clock:
			out["dusk"] = _game_clock.shared_dusk_tint
		if "shared_night_outdoor_tint" in _game_clock:
			out["night_out"] = _game_clock.shared_night_outdoor_tint
		if "shared_night_indoor_tint" in _game_clock:
			out["night_in"] = _game_clock.shared_night_indoor_tint
	return out


func _apply_global_lighting() -> void:
	if not sync_day_night_lighting or _scene_modulate == null:
		return
	if _game_clock == null:
		_game_clock = get_node_or_null("/root/GameClock")
	if _game_clock == null:
		return

	if use_shared_palette and _game_clock.has_method("get_lighting_tint"):
		_scene_modulate.color = _game_clock.call("get_lighting_tint", is_indoor_scene)
		return

	var hour: float = float(_game_clock.call("get_current_hour")) if _game_clock.has_method("get_current_hour") else 12.0
	var is_night: bool = bool(_game_clock.call("is_night_time")) if _game_clock.has_method("is_night_time") else false
	var tints := _get_effective_tints()
	var c_day: Color = tints["day"]
	var c_dusk: Color = tints["dusk"]
	var target_night: Color = tints["night_in"] if is_indoor_scene else tints["night_out"]

	if hour >= 6.3 and hour < 17.0:
		_scene_modulate.color = c_day
	elif hour >= 17.0 and hour < 18.0:
		var t := (hour - 17.0) / 1.0
		_scene_modulate.color = c_day.lerp(c_dusk, t)
	elif hour >= 18.0 and hour < 19.2:
		var t := (hour - 18.0) / 1.2
		_scene_modulate.color = c_dusk.lerp(target_night, t)
	elif hour >= 19.2 or is_night:
		_scene_modulate.color = target_night
	elif hour >= 5.0 and hour < 6.3:
		var t := (hour - 5.0) / 1.3
		_scene_modulate.color = target_night.lerp(c_day, t)
	else:
		_scene_modulate.color = target_night
