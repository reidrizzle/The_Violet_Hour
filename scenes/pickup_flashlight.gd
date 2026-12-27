class_name PickupFlashlight
extends Node2D

@export var item_id: String = "flashlight"
@export var item_name: String = "ไฟฉาย"
@export_multiline var item_desc: String = "ไฟฉายสำหรับส่องดูในที่มืด"
@export var item_icon: Texture2D
@export var interact_action: String = "interact"
@export var interaction_radius: float = 220.0
@export var vertical_tolerance: float = 260.0
@export var pickup_sfx: AudioStream

var _collected: bool = false


func _ready() -> void:
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null and game_state.has_method("has_item"):
		if bool(game_state.call("has_item", item_id)):
			_collected = true
			visible = false
			queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if _collected or not visible:
		return
	if event.is_action_pressed(interact_action):
		var player: Node2D = _find_player()
		var in_range: bool = player != null and _is_player_in_range(player)
		print("[PickupFlashlight] pressed ", interact_action, " | player=", player, " | in_range=", in_range)
		if in_range:
			_collect()
			get_viewport().set_input_as_handled()


func _find_player() -> Node2D:
	var p: Node = get_tree().get_first_node_in_group("player")
	if p is Node2D:
		return p as Node2D
	if get_tree().current_scene != null:
		var stage_player: Node = get_tree().current_scene.get_node_or_null("Stage/Player")
		if stage_player is Node2D:
			return stage_player as Node2D
	return null


func _is_player_in_range(player: Node2D) -> bool:
	if absf(player.global_position.y - global_position.y) > vertical_tolerance:
		return false
	return absf(player.global_position.x - global_position.x) <= interaction_radius


func _collect() -> void:
	_collected = true
	visible = false
	print("[PickupFlashlight] collected: ", item_id)

	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null:
		var payload := {
			"id": item_id,
			"name": item_name,
			"desc": item_desc,
			"icon": item_icon
		}
		if game_state.has_method("add_item"):
			game_state.call("add_item", payload)
		elif game_state.has_method("unlock_item"):
			game_state.call("unlock_item", item_id)
		elif game_state.has_method("collect_item"):
			game_state.call("collect_item", item_id)
	var global_ui := get_node_or_null("/root/GlobalUi")
	if global_ui != null and global_ui.has_method("show_status_toast"):
		global_ui.show_status_toast("ได้รับไฟฉาย — กด [F] เพื่อเปิด/ปิดในที่มืด")

	if pickup_sfx != null:
		var sfx := AudioStreamPlayer.new()
		sfx.stream = pickup_sfx
		if get_tree().current_scene != null:
			get_tree().current_scene.add_child(sfx)
		else:
			add_child(sfx)
		sfx.play()
		sfx.finished.connect(sfx.queue_free)

	queue_free()
