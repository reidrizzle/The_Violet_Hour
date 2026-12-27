extends Area2D

@export_file("*.tscn") var next_scene_path: String

func _on_body_entered(body: Node2D) -> void:
	if body.name == "Player" and next_scene_path != "":
		get_tree().call_deferred("change_scene_to_file", next_scene_path)
