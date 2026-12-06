extends Area2D

@export_file("*.tscn") var next_scene_path: String
@export var spawn_name_in_next_scene: String = "FromLeft"

var _changing: bool = false

func _on_body_entered(body: Node) -> void:
	if _changing:
		return
	# ตรวจว่าชนกับผู้เล่น (ปรับเงื่อนไขให้ตรงกับโหนด Player ของคุณ)
	if body.name == "Player" or body.is_in_group("player"):
		_changing = true
		Global.next_spawn = spawn_name_in_next_scene
		get_tree().change_scene_to_file(next_scene_path)
