extends CharacterBody2D

@export var npc_name: String = "ป้าศรี"
@export var prompt_text: String = "คุย"
@export var prompt_offset: Vector2 = Vector2(0.0, -240.0)
@export_multiline var lines: Array[String] = [
	"สวัสดีจ้ะ มารอรถไฟเหรอ?",
	"ช่วงนี้คนเยอะหน่อยนะ ระวังของด้วยล่ะ"
]

@onready var area_2d: Area2D = get_node_or_null("Area2D")

var _line_index: int = 0
var _is_open: bool = false


func _ready() -> void:
	if area_2d != null:
		if not area_2d.body_entered.is_connected(_on_area_2d_body_entered):
			area_2d.body_entered.connect(_on_area_2d_body_entered)
		if not area_2d.body_exited.is_connected(_on_area_2d_body_exited):
			area_2d.body_exited.connect(_on_area_2d_body_exited)


func _on_area_2d_body_entered(body: Node2D) -> void:
	if body != null and body.is_in_group("player") and body.has_method("set_nearby_npc"):
		body.set_nearby_npc(self)


func _on_area_2d_body_exited(body: Node2D) -> void:
	if body != null and body.is_in_group("player") and body.has_method("clear_nearby_npc"):
		body.clear_nearby_npc(self)
	_close_dialogue()


func interact() -> void:
	if lines.is_empty():
		return
	if not _is_open:
		_is_open = true
		_line_index = 0
		_show_line(lines[_line_index])
	else:
		_line_index += 1
		if _line_index < lines.size():
			_show_line(lines[_line_index])
		else:
			_close_dialogue()


func _show_line(text: String) -> void:
	var scene_root := get_tree().current_scene
	var obs_layer := scene_root.get_node_or_null("ObservationLayer") if scene_root != null else null
	if obs_layer != null:
		var box := obs_layer.get_node_or_null("ObservationBox")
		var speaker := obs_layer.get_node_or_null("ObservationBox/Margin/VBox/SpeakerLabel")
		var line_lbl := obs_layer.get_node_or_null("ObservationBox/Margin/VBox/LineLabel")
		if box is CanvasItem:
			box.visible = true
		if speaker is Label:
			speaker.text = npc_name
		if line_lbl is Label:
			line_lbl.text = text
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("set_dialogue_active"):
		gs.set_dialogue_active(true)


func _close_dialogue() -> void:
	_is_open = false
	_line_index = 0
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("set_dialogue_active"):
		gs.set_dialogue_active(false)
	var scene_root := get_tree().current_scene
	var obs_layer := scene_root.get_node_or_null("ObservationLayer") if scene_root != null else null
	if obs_layer != null:
		var box := obs_layer.get_node_or_null("ObservationBox")
		if box is CanvasItem:
			box.visible = false
