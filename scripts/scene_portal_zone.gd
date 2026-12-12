class_name ScenePortalZone
extends Area2D
## Bidirectional seamless edge/doorway transition zone with spawn immunity guard.

@export_file("*.tscn") var target_scene_path: String = ""
@export var target_spawn_pos: Vector2 = Vector2.ZERO
@export var target_face_right: bool = true
@export var portal_sfx: AudioStream = null
## Required walk direction along X (-1 = walking left, 1 = walking right, 0 = any)
@export_range(-1, 1, 1) var required_walk_dir_x: int = 0

var _trigger_cooldown: float = 0.0


func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _trigger_cooldown > 0.0:
		_trigger_cooldown = maxf(0.0, _trigger_cooldown - delta)
	if target_scene_path.is_empty() or _trigger_cooldown > 0.0:
		return
	for body in get_overlapping_bodies():
		if _try_activate(body):
			return


func _on_body_entered(body: Node) -> void:
	_try_activate(body)


func _try_activate(body: Node) -> bool:
	if target_scene_path.is_empty() or _trigger_cooldown > 0.0:
		return false
	var player := body as PlayerController
	if player == null:
		return false
	if not player.can_trigger_portal():
		return false
	if required_walk_dir_x < 0 and player.velocity.x >= -15.0 and player.facing_right:
		return false
	if required_walk_dir_x > 0 and player.velocity.x <= 15.0 and not player.facing_right:
		return false

	var router := get_node_or_null("/root/SceneRouter")
	if router == null or router.is_transitioning:
		return false

	_trigger_cooldown = 1.0
	player.controls_enabled = false
	router.transition_to_scene(target_scene_path, target_spawn_pos, target_face_right, portal_sfx)
	return true
