extends Area2D

@export_file("*.tscn") var next_scene_path: String = ""
@export var next_spawn_pos: Vector2 = Vector2.ZERO
@export var next_facing_right: bool = true
@export var door_sfx: AudioStream = null


func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	print("EXIT BODY:", body.name)
	if SceneRouter.is_transitioning:
		return

	if body.name == "Player" or body.is_in_group("player"):
		if next_scene_path.is_empty():
			push_warning("Exit area has no next_scene_path set.")
			return

		SceneRouter.transition_to_scene(
			next_scene_path,
			next_spawn_pos,
			next_facing_right,
			door_sfx
		)


func _on_area_shape_entered(_area_rid: RID, _area: Area2D, _area_shape_index: int, _local_shape_index: int) -> void:
	pass
