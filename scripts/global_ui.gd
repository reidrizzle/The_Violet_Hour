extends Node

@onready var inventory_ui: Node = get_node_or_null("InventoryUI")
@onready var camera_bag_ui: Node = get_node_or_null("CameraBagUI")
@onready var codex_ui: Node = get_node_or_null("CodexUI")
@onready var ask_dialogue_ui: Node = get_node_or_null("AskDialogueUI")
@onready var story_interfaces_ui: Node = get_node_or_null("StoryInterfacesUI")
@onready var pause_menu: Node = get_node_or_null("PauseMenu")
@onready var settings_ui: Node = get_node_or_null("SettingsUI")

var _toast_layer: CanvasLayer
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_tween: Tween = null


func _ready() -> void:
	_build_toast_ui()
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_signal("status_message_requested"):
		if not gs.status_message_requested.is_connected(show_status_toast):
			gs.status_message_requested.connect(show_status_toast)


func _build_toast_ui() -> void:
	_toast_layer = CanvasLayer.new()
	_toast_layer.layer = 50
	_toast_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_toast_layer)

	var top_center := Control.new()
	top_center.anchor_left = 0.5
	top_center.anchor_right = 0.5
	top_center.anchor_top = 0.0
	top_center.anchor_bottom = 0.0
	top_center.offset_left = -180.0
	top_center.offset_right = 180.0
	top_center.offset_top = 12.0
	top_center.offset_bottom = 44.0
	top_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_layer.add_child(top_center)

	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_toast_panel.visible = false
	_toast_panel.modulate.a = 0.0
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override("panel", VioletUITheme.make_panel_style(VioletUITheme.COL_BG_DARK, VioletUITheme.COL_BORDER_BRASS, 1, 2, 4))
	top_center.add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	VioletUITheme.style_label(_toast_label, 12, VioletUITheme.COL_TEXT_GOLD)
	_toast_panel.add_child(_toast_label)


func show_status_toast(message: String) -> void:
	if _toast_panel == null or _toast_label == null or message.is_empty():
		return
	_toast_label.text = message
	_toast_panel.visible = true
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()

	var gs := get_node_or_null("/root/GameState")
	var fade_t := VioletUITheme.get_anim_duration(0.16, gs)
	_toast_panel.modulate.a = 0.0
	_toast_tween = create_tween()
	_toast_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, fade_t)
	_toast_tween.tween_interval(2.0)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, fade_t)
	_toast_tween.finished.connect(func() -> void:
		if _toast_panel != null:
			_toast_panel.visible = false
	)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.is_echo():
		return

	var key_event := event as InputEventKey
	var is_tab := (InputMap.has_action("toggle_inventory") and event.is_action_pressed("toggle_inventory")) or key_event.keycode == KEY_TAB or key_event.physical_keycode == KEY_TAB
	var is_c := (InputMap.has_action("toggle_camera_bag") and event.is_action_pressed("toggle_camera_bag")) or key_event.keycode == KEY_C or key_event.physical_keycode == KEY_C
	var is_j := (InputMap.has_action("toggle_evidence") and event.is_action_pressed("toggle_evidence")) or key_event.keycode == KEY_J or key_event.physical_keycode == KEY_J
	var is_k := (InputMap.has_action("toggle_book_memory") and event.is_action_pressed("toggle_book_memory")) or key_event.keycode == KEY_K or key_event.physical_keycode == KEY_K
	var is_f := (InputMap.has_action("toggle_flashlight") and event.is_action_pressed("toggle_flashlight")) or key_event.keycode == KEY_F or key_event.physical_keycode == KEY_F
	var is_esc := event.is_action_pressed("ui_cancel") or key_event.keycode == KEY_ESCAPE

	if is_f:
		var gs := get_node_or_null("/root/GameState")
		if gs != null and gs.has_method("toggle_flashlight"):
			gs.toggle_flashlight()
			get_viewport().set_input_as_handled()
		return

	if _any_transitioning():
		if is_tab or is_c or is_j or is_k or is_esc:
			get_viewport().set_input_as_handled()
		return

	if is_tab:
		var gs := get_node_or_null("/root/GameState")
		if gs != null and "dialogue_active" in gs and bool(gs.dialogue_active):
			return
		_toggle_exclusive(inventory_ui)
		get_viewport().set_input_as_handled()
	elif is_c:
		_toggle_exclusive(camera_bag_ui)
		get_viewport().set_input_as_handled()
	elif is_j:
		_toggle_exclusive(codex_ui)
		get_viewport().set_input_as_handled()
	elif is_k:
		if codex_ui != null and codex_ui.has_method("open_tab"):
			var already_open := _is_ui_open(codex_ui)
			_close_all()
			if not already_open:
				codex_ui.open_tab(0)
			get_viewport().set_input_as_handled()
	elif is_esc:
		if settings_ui != null and settings_ui.has_method("is_open") and bool(settings_ui.is_open()):
			settings_ui.close()
			get_viewport().set_input_as_handled()
			return
		var cur := get_tree().current_scene
		if cur != null and cur.name == "TitleScreen":
			if _is_ui_open(codex_ui):
				_close_all()
				get_viewport().set_input_as_handled()
			return
		if _is_ui_open(inventory_ui) or _is_ui_open(camera_bag_ui) or _is_ui_open(codex_ui):
			_close_all()
			get_viewport().set_input_as_handled()
		elif pause_menu != null and pause_menu.has_method("toggle"):
			pause_menu.toggle()
			get_viewport().set_input_as_handled()


func _any_transitioning() -> bool:
	for node in [inventory_ui, camera_bag_ui, codex_ui, pause_menu]:
		if node != null and node.has_method("is_transitioning") and bool(node.is_transitioning()):
			return true
	return false


func _close_all() -> void:
	_set_ui_open(inventory_ui, false)
	_set_ui_open(camera_bag_ui, false)
	_set_ui_open(codex_ui, false)


func _toggle_exclusive(target: Node) -> void:
	if target == null:
		return
	var will_open := not _is_ui_open(target)
	_close_all()
	if will_open:
		_set_ui_open(target, true)


func _is_ui_open(ui_node: Node) -> bool:
	if ui_node == null:
		return false
	if ui_node.has_method("is_open"):
		return bool(ui_node.is_open())
	return false


func _set_ui_open(ui_node: Node, should_open: bool) -> void:
	if ui_node == null:
		return
	if should_open and ui_node.has_method("open"):
		ui_node.open()
	elif not should_open and ui_node.has_method("close"):
		ui_node.close()


func start_ask_encounter(config: Dictionary) -> void:
	_close_all()
	if ask_dialogue_ui != null and ask_dialogue_ui.has_method("start_encounter"):
		ask_dialogue_ui.start_encounter(config)


func open_i1_film_lab() -> void:
	_close_all()
	if story_interfaces_ui != null and story_interfaces_ui.has_method("open_i1_film_lab"):
		story_interfaces_ui.open_i1_film_lab()


func open_i2_dinner_checkpoint(is_sink_second_chance: bool = false) -> void:
	_close_all()
	if story_interfaces_ui != null and story_interfaces_ui.has_method("open_i2_dinner_checkpoint"):
		story_interfaces_ui.open_i2_dinner_checkpoint(is_sink_second_chance)


func open_i3_handwriting_minigame() -> void:
	_close_all()
	if story_interfaces_ui != null and story_interfaces_ui.has_method("open_i3_handwriting_minigame"):
		story_interfaces_ui.open_i3_handwriting_minigame()


func show_ending(ending_data: Dictionary) -> void:
	_close_all()
	if story_interfaces_ui != null and story_interfaces_ui.has_method("show_ending"):
		story_interfaces_ui.show_ending(ending_data)


func open_settings() -> void:
	if settings_ui != null and settings_ui.has_method("open"):
		settings_ui.open()
