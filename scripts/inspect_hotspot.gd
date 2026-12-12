class_name InspectHotspot
extends Node2D
## Walk-up interactable hotspot supporting Thai observation lines or doorway transitions.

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


func horizontal_distance_to(world_pos: Vector2) -> float:
	if absf(world_pos.y - global_position.y) > 135.0:
		return INF
	return absf(world_pos.x - global_position.x)


func is_door_transition() -> bool:
	return not target_scene_path.is_empty()
