class_name InspectHotspot
extends Node2D
## Walk-up interactable hotspot supporting Thai observation lines, doorway transitions,
## and collectible items / film rolls / memory photo spots / handwriting samples.

@export var hotspot_id: String = ""
@export var active: bool = true
@export var prompt_label: String = "สำรวจ"
@export var interaction_radius: float = 135.0
@export var prompt_offset: Vector2 = Vector2(0.0, -220.0)
@export var observation_lines: PackedStringArray = PackedStringArray()
@export var inspect_sfx: AudioStream

@export_group("Doorway Transition")
@export_file("*.tscn") var target_scene_path: String = ""
@export var target_spawn_pos: Vector2 = Vector2.ZERO
@export var target_face_right: bool = true

@export_group("Collectible / Codex Reward")
@export var reward_type: String = "" ## "", "item", "film_roll", "memory", "handwriting", "evidence"
@export var reward_id: String = ""
@export var reward_name: String = ""
@export_multiline var reward_desc: String = ""
@export var reward_icon: Texture2D = null
@export var one_time_pickup: bool = false
@export var show_world_sprite: bool = false
@export var world_sprite_offset: Vector2 = Vector2(0.0, -48.0)
@export var world_sprite_scale: Vector2 = Vector2(0.14, 0.14)

var _world_sprite: Sprite2D = null


@export_group("Day & Item Lock (Pacing)")
@export var min_day_required: int = 1
@export var required_item_id: String = ""
@export var locked_message: String = ""


func is_locked() -> bool:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return false
	if int(gs.current_day) < min_day_required:
		return true
	if not required_item_id.is_empty() and not gs.has_item(required_item_id):
		return true
	return false


func get_locked_reason() -> String:
	if not locked_message.is_empty():
		return locked_message
	var gs := get_node_or_null("/root/GameState")
	if gs != null and int(gs.current_day) < min_day_required:
		return "ยังไม่สามารถเข้าถึงได้ในวันนี้ (เปิดวันที่ %d)" % min_day_required
	if not required_item_id.is_empty():
		return "ล็อกอยู่ — ต้องใช้ %s" % required_item_id
	return "ยังไม่สามารถใช้งานได้ในตอนนี้"


func _ready() -> void:
	if one_time_pickup and not reward_id.is_empty() and _is_already_collected():
		active = false
		visible = false
		return
	if show_world_sprite:
		_spawn_world_sprite()


func _spawn_world_sprite() -> void:
	var tex: Texture2D = reward_icon
	if tex == null:
		var gs := get_node_or_null("/root/GameState")
		if gs != null and gs.has_method("_load_default_icon_for_id"):
			tex = gs.call("_load_default_icon_for_id", reward_id) as Texture2D
	if tex == null:
		return
	_world_sprite = Sprite2D.new()
	_world_sprite.texture = tex
	_world_sprite.position = world_sprite_offset
	_world_sprite.scale = world_sprite_scale
	_world_sprite.z_index = 2
	add_child(_world_sprite)


func _is_already_collected() -> bool:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return false
	match reward_type:
		"item", "film_roll":
			return gs.has_method("has_item") and bool(gs.has_item(reward_id))
		"memory":
			return gs.has_method("has_book_memory") and bool(gs.has_book_memory(reward_id))
		"handwriting":
			return gs.has_method("has_handwriting") and bool(gs.has_handwriting(reward_id))
		"evidence":
			return gs.has_method("has_evidence") and bool(gs.has_evidence(reward_id))
	return false


func grant_reward() -> String:
	if reward_type.is_empty() or reward_id.is_empty():
		return ""
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return ""

	var msg := ""
	match reward_type:
		"item":
			if not gs.has_item(reward_id):
				var ok: bool = gs.add_item({
					"id": reward_id,
					"name": reward_name if not reward_name.is_empty() else reward_id,
					"desc": reward_desc,
					"icon": reward_icon,
				})
				if ok:
					msg = "ได้รับไอเทม: %s" % (reward_name if not reward_name.is_empty() else reward_id)
		"film_roll":
			if gs.collect_film_roll(reward_id):
				msg = "เก็บม้วนฟิล์ม %s ลงกล่องฟิล์มแล้ว" % reward_id
		"memory":
			if gs.unlock_memory_by_id(reward_id):
				msg = "บันทึกความทรงจำ %s ลงสมุดบันทึก [J]" % reward_id
		"handwriting":
			if gs.add_handwriting(reward_id):
				msg = "เก็บลายมือตัวอย่าง %s ลงสมุดบันทึก [J]" % (reward_name if not reward_name.is_empty() else reward_id)
		"evidence":
			if not gs.has_evidence(reward_id):
				gs.unlock_evidence_by_id(reward_id)
				msg = "ปลดล็อกหลักฐาน %s ลงสมุดบันทึก [J]" % reward_id

	if one_time_pickup and not msg.is_empty():
		active = false
		visible = false

	return msg


func horizontal_distance_to(world_pos: Vector2) -> float:
	if absf(world_pos.y - global_position.y) > 160.0:
		return INF
	return absf(world_pos.x - global_position.x)


func is_door_transition() -> bool:
	return not target_scene_path.is_empty()
