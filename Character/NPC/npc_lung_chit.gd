extends CharacterBody2D

@export var npc_name: String = "ลุงชิต"
@export var prompt_text: String = "คุย"
@export var prompt_offset: Vector2 = Vector2(0.0, -240.0)
@export_multiline var lines: Array[String] = [
	"ไก่ทอดร้อนๆ ไหมไอ้หนู ลุงเข็นขายอยู่แถวนี้แหละ",
	"เมื่อก่อนลุงเฝ้าไม้กั้นทางรถไฟอยู่นะ... เห็นรางทีไรยังนึกถึงคืนนั้นอยู่เลย"
]

@export_group("Anti-Mimic Lines")
@export var use_non_repeating_pool: bool = false
@export var non_repeating_pool: Array[String] = [
	"ต้มยำกุ้ง!",
	"ผัดกะเพราหมูกรอบ!",
	"ข้าวมันไก่ต้ม!",
	"ก๋วยเตี๋ยวเรือชามโต!"
]

@onready var area_2d: Area2D = get_node_or_null("Area2D")

var _line_index: int = 0
var _is_open: bool = false
var _last_pool_index: int = -1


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
	var active_lines := _get_active_lines()
	if active_lines.is_empty():
		return
	if not _is_open:
		_is_open = true
		_line_index = 0
		_show_line(active_lines[_line_index])
	else:
		_line_index += 1
		if _line_index < active_lines.size():
			_show_line(active_lines[_line_index])
		else:
			_close_dialogue()


func _get_active_lines() -> Array[String]:
	if not use_non_repeating_pool or non_repeating_pool.is_empty():
		return lines
	if non_repeating_pool.size() == 1:
		_last_pool_index = 0
		return [non_repeating_pool[0]]
	var chosen := randi() % non_repeating_pool.size()
	if chosen == _last_pool_index:
		chosen = (chosen + 1) % non_repeating_pool.size()
	_last_pool_index = chosen
	return [non_repeating_pool[chosen]]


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
