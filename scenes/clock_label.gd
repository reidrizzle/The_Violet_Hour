extends Label

var _clock: Node


func _ready() -> void:
	_resolve_clock()
	_apply_style()
	_refresh_text()


func _apply_style() -> void:
	add_theme_color_override("font_color", Color(0.95, 0.91, 0.84, 0.96))
	add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.03, 0.95))
	add_theme_constant_override("outline_size", 4)
	add_theme_color_override("font_shadow_color", Color(0.02, 0.01, 0.02, 0.7))
	add_theme_constant_override("shadow_offset_x", 2)
	add_theme_constant_override("shadow_offset_y", 2)


func _process(_delta: float) -> void:
	if _clock == null:
		_resolve_clock()
	_refresh_text()
	_sync_visibility()


func _sync_visibility() -> void:
	var global_ui := get_node_or_null("/root/GlobalUi")
	if global_ui == null:
		visible = true
		return
	for modal_name in ["inventory_ui", "camera_bag_ui", "codex_ui"]:
		var modal: Node = global_ui.get(modal_name)
		if modal != null and modal.has_method("is_open") and bool(modal.is_open()):
			visible = false
			return
	visible = true


func _resolve_clock() -> void:
	_clock = get_node_or_null("/root/GameClock")
	if _clock == null and get_tree() != null and get_tree().current_scene != null:
		_clock = get_tree().current_scene.find_child("GameClock", true, false)


func _refresh_text() -> void:
	if _clock != null and _clock.has_method("get_time_string"):
		text = str(_clock.call("get_time_string"))
