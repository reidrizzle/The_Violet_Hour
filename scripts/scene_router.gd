extends Node
## Persistent scene transition manager handling fade curtains and doorway spawn overrides.

var has_spawn_override: bool = false
var next_spawn_pos: Vector2 = Vector2.ZERO
var next_facing_right: bool = true
var is_transitioning: bool = false

var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _transition_sfx: AudioStreamPlayer


func _ready() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 100
	add_child(_fade_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.03, 0.02, 0.02, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_layer.add_child(_fade_rect)

	_transition_sfx = AudioStreamPlayer.new()
	_transition_sfx.bus = &"SFX"
	add_child(_transition_sfx)


func transition_to_scene(target_scene: String, spawn_pos: Vector2, face_right: bool = true, door_sfx: AudioStream = null) -> void:
	if is_transitioning or target_scene.is_empty():
		return
	is_transitioning = true
	has_spawn_override = true
	next_spawn_pos = spawn_pos
	next_facing_right = face_right

	if door_sfx != null:
		_transition_sfx.stream = door_sfx
		_transition_sfx.volume_db = -8.0
		_transition_sfx.play()

	var tw_out := create_tween()
	tw_out.tween_property(_fade_rect, "color:a", 1.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw_out.finished

	var err := get_tree().change_scene_to_file(target_scene)
	if err != OK:
		push_error("SceneRouter failed to load scene: %s (err=%d)" % [target_scene, err])
		_fade_rect.color.a = 0.0
		has_spawn_override = false
		is_transitioning = false
		return

	await get_tree().process_frame
	var tw_in := create_tween()
	tw_in.tween_property(_fade_rect, "color:a", 0.0, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw_in.finished
	is_transitioning = false


func consume_spawn_for(player: PlayerController) -> bool:
	if not has_spawn_override or player == null:
		return false
	has_spawn_override = false
	player.global_position = next_spawn_pos
	player.facing_right = next_facing_right
	if player.facing_root != null:
		player.facing_root.scale.x = 1.0 if next_facing_right else -1.0
		player.facing_root.reset_physics_interpolation()
	if player.camera_2d != null:
		var ahead := player.camera_look_ahead_x if next_facing_right else -player.camera_look_ahead_x
		player._cam_offset_x = ahead
		player.camera_2d.offset = Vector2.ZERO
		player.camera_2d.position = Vector2(ahead, player.camera_base_offset_y)
	return true
