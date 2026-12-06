extends Area2D

@export_file("*.tscn") var next_scene_path: String = ""
@export var next_spawn_pos: Vector2 = Vector2.ZERO
@export var next_facing_right: bool = true
@export var door_sfx: AudioStream = null


func _on_body_entered(body: Node) -> void:
	if SceneRouter.is_transitioning:
		return

	if body is PlayerController or body.name == "Player" or body.is_in_group("player"):
		if next_scene_path.is_empty():
			push_warning("Area2D: next_scene_path is empty")
			return

		SceneRouter.transition_to_scene(
			next_scene_path,
			next_spawn_pos,
			next_facing_right,
			door_sfx
		)
