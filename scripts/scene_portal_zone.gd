class_name ScenePortalZone
extends Area2D
## Bidirectional seamless edge/doorway transition zone with spawn immunity guard.

signal player_portal_prompt_changed(active: bool, portal: ScenePortalZone)

@export_file("*.tscn") var target_scene_path: String = ""
@export var target_spawn_pos: Vector2 = Vector2.ZERO
@export var target_face_right: bool = true
@export var portal_sfx: AudioStream = null
## Required walk direction along X (-1 = walking left, 1 = walking right, 0 = any)
@export_range(-1, 1, 1) var required_walk_dir_x: int = 0
## true = ต้องกดปุ่มโต้ตอบ (เช่น E) ตอนอยู่ในโซนก่อนถึงจะเปลี่ยนฉาก / false = ชนแล้วไปทันที
@export var require_interact: bool = false
## ชื่อ Input Action ใน Input Map (ถ้าไม่มี action นี้ โค้ดจะ fallback ไปเช็กปุ่ม E ให้เอง)
@export var interact_action: StringName = &"interact"

var _trigger_cooldown: float = 0.0
var _active_player: PlayerController = null


func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)


func _physics_process(delta: float) -> void:
	if _trigger_cooldown > 0.0:
		_trigger_cooldown = maxf(0.0, _trigger_cooldown - delta)
	if target_scene_path.is_empty() or _trigger_cooldown > 0.0:
		_clear_active_player()
		return

	var found_player: PlayerController = null
	for body in get_overlapping_bodies():
		var p := body as PlayerController
		if p != null and _can_use_portal(p, false):
			found_player = p
			break

	if found_player != _active_player:
		_active_player = found_player
		player_portal_prompt_changed.emit(_active_player != null, self)

	if not require_interact and _active_player != null:
		_activate_with_player(_active_player)


func _unhandled_input(event: InputEvent) -> void:
	if not require_interact or _active_player == null or _trigger_cooldown > 0.0:
		return
	if _is_interact_just_pressed(event) and _can_use_portal(_active_player, true):
		_activate_with_player(_active_player)
		get_viewport().set_input_as_handled()


func _on_body_entered(body: Node) -> void:
	if require_interact or target_scene_path.is_empty() or _trigger_cooldown > 0.0:
		return
	var player := body as PlayerController
	if player != null and _can_use_portal(player, true):
		_activate_with_player(player)


func _on_body_exited(body: Node) -> void:
	if body == _active_player:
		_clear_active_player()


func _can_use_portal(player: PlayerController, check_direction: bool) -> bool:
	if not player.can_trigger_portal():
		return false
	if check_direction:
		if required_walk_dir_x < 0 and player.velocity.x >= -15.0 and player.facing_right:
			return false
		if required_walk_dir_x > 0 and player.velocity.x <= 15.0 and not player.facing_right:
			return false
	var router := get_node_or_null("/root/SceneRouter")
	if router == null or router.is_transitioning:
		return false
	return true


func _activate_with_player(player: PlayerController) -> void:
	var router := get_node_or_null("/root/SceneRouter")
	if router == null or router.is_transitioning:
		return

	_trigger_cooldown = 1.0
	_clear_active_player()
	player.controls_enabled = false
	router.transition_to_scene(target_scene_path, target_spawn_pos, target_face_right, portal_sfx)


func _clear_active_player() -> void:
	if _active_player != null:
		_active_player = null
		player_portal_prompt_changed.emit(false, self)


func _is_interact_just_pressed(event: InputEvent) -> bool:
	if not interact_action.is_empty() and InputMap.has_action(interact_action):
		if event.is_action_pressed(interact_action):
			return true
	return event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E
