extends CanvasLayer

signal item_equipped(slot_number: int, item_data: Dictionary)
signal item_unequipped(slot_number: int)

const TEX_INVENTORY_BG: Texture2D = preload("res://assets/ui/inventory.png")
const SFX_OPEN: AudioStream = preload("res://assets/audio/sfx/cloth_camera_01.wav")
const SFX_CLOSE: AudioStream = preload("res://assets/audio/sfx/cloth_camera_02.wav")
const SFX_TICK: AudioStream = preload("res://assets/audio/sfx/ui_prompt_tick.wav")

const MAX_SLOTS: int = 8
const BOARD_SIZE: Vector2 = Vector2(680.0, 382.0)
const SLIDE_OFFSET_Y: float = 48.0

@export var handle_toggle_input_locally: bool = false

var _is_open_state: bool = false
var _is_transitioning: bool = false
var _hidden_by_dialogue: bool = false
var _selected_slot_index: int = 0
var _active_hand_slot: int = 0
var _tween: Tween = null

var _dimmer: ColorRect
var _root_container: Control
var _board_rect: TextureRect
var _status_panel: PanelContainer
var _sanity_label: Label
var _sanity_bar: ProgressBar
var _flashlight_badge: Label

var _preview_icon: TextureRect
var _item_name_lbl: Label
var _item_desc_lbl: Label
var _use_btn: Button

var _slot_buttons: Array[Button] = []
var _slot_icons: Array[TextureRect] = []
var _slot_counts: Array[Label] = []
var _hand_buttons: Array[Button] = []
var _hand_icons: Array[TextureRect] = []
var _sfx_player: AudioStreamPlayer


func _ready() -> void:
	layer = 20
	_build_ui()
	_connect_game_state()
	_apply_accessibility()
	_refresh_slots()

	_is_open_state = false
	_dimmer.visible = false
	_root_container.visible = false
	_root_container.modulate.a = 0.0


func _build_ui() -> void:
	for child in get_children():
		child.queue_free()

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = &"SFX"
	_sfx_player.volume_db = -12.0
	add_child(_sfx_player)

	_dimmer = ColorRect.new()
	_dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dimmer.color = Color(0.02, 0.015, 0.025, 0.48)
	_dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dimmer)

	_root_container = Control.new()
	_root_container.name = "InventoryRoot"
	_root_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root_container)

	# Top status strip (Sanity + Flashlight + Shortcuts)
	_status_panel = PanelContainer.new()
	_status_panel.anchor_left = 0.5
	_status_panel.anchor_right = 0.5
	_status_panel.offset_left = -330.0
	_status_panel.offset_right = 330.0
	_status_panel.offset_top = 8.0
	_status_panel.offset_bottom = 36.0
	_status_panel.add_theme_stylebox_override("panel", VioletUITheme.make_panel_style(VioletUITheme.COL_BG_DARK, VioletUITheme.COL_BORDER_BRASS, 1, 2, 3))
	_root_container.add_child(_status_panel)

	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 10)
	_status_panel.add_child(status_row)

	_sanity_label = Label.new()
	_sanity_label.text = "สติ 100%"
	status_row.add_child(_sanity_label)

	_sanity_bar = ProgressBar.new()
	_sanity_bar.min_value = 0.0
	_sanity_bar.max_value = 100.0
	_sanity_bar.value = 100.0
	_sanity_bar.show_percentage = false
	_sanity_bar.custom_minimum_size = Vector2(90, 8)
	_sanity_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = Color(0.12, 0.09, 0.12, 0.9)
	var sb_fill := StyleBoxFlat.new()
	sb_fill.bg_color = Color(0.68, 0.56, 0.78, 1.0)
	_sanity_bar.add_theme_stylebox_override("background", sb_bg)
	_sanity_bar.add_theme_stylebox_override("fill", sb_fill)
	status_row.add_child(_sanity_bar)

	_flashlight_badge = Label.new()
	_flashlight_badge.text = "[F] ไฟฉาย"
	_flashlight_badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_flashlight_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_row.add_child(_flashlight_badge)

	var hint_lbl := Label.new()
	hint_lbl.text = "[C] กระเป๋ากล้อง  [J] สมุดบันทึก  [Tab] ปิด"
	VioletUITheme.style_label(hint_lbl, 11, VioletUITheme.COL_TEXT_MUTED)
	status_row.add_child(hint_lbl)

	# Centered pixel-art Inventory Board (assets/ui/inventory.png)
	var board_holder := Control.new()
	board_holder.anchor_left = 0.5
	board_holder.anchor_right = 0.5
	board_holder.anchor_top = 0.5
	board_holder.anchor_bottom = 0.5
	board_holder.offset_left = -BOARD_SIZE.x * 0.5
	board_holder.offset_right = BOARD_SIZE.x * 0.5
	board_holder.offset_top = -BOARD_SIZE.y * 0.5 + 14.0
	board_holder.offset_bottom = BOARD_SIZE.y * 0.5 + 14.0
	_root_container.add_child(board_holder)

	_board_rect = TextureRect.new()
	_board_rect.texture = TEX_INVENTORY_BG
	_board_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_board_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_board_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_board_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	board_holder.add_child(_board_rect)

	# Left: ITEM preview inside frame (x: 56..140, y: 92..176)
	_preview_icon = TextureRect.new()
	_preview_icon.position = Vector2(60.0, 96.0)
	_preview_icon.size = Vector2(76.0, 76.0)
	_preview_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board_rect.add_child(_preview_icon)

	# Left: DESCRIPTION box (x: 44..152, y: 230..344 - below drawn "DESCRIPTION" header)
	var desc_vbox := VBoxContainer.new()
	desc_vbox.position = Vector2(44.0, 230.0)
	desc_vbox.size = Vector2(108.0, 112.0)
	desc_vbox.add_theme_constant_override("separation", 3)
	_board_rect.add_child(desc_vbox)

	_item_name_lbl = Label.new()
	_item_name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_vbox.add_child(_item_name_lbl)

	_item_desc_lbl = Label.new()
	_item_desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_item_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_vbox.add_child(_item_desc_lbl)

	_use_btn = Button.new()
	_use_btn.text = "ใช้งาน"
	_use_btn.custom_minimum_size = Vector2(96, 22)
	VioletUITheme.apply_button_styles(_use_btn, VioletUITheme.COL_BG_ACTIVE, VioletUITheme.COL_BORDER_BRASS)
	_use_btn.pressed.connect(_on_use_pressed)
	desc_vbox.add_child(_use_btn)

	# Center: 8-Slot Inventory Grid aligned over the center slots (6 cols)
	var item_grid := GridContainer.new()
	item_grid.position = Vector2(198.0, 78.0)
	item_grid.columns = 6
	item_grid.add_theme_constant_override("h_separation", 6)
	item_grid.add_theme_constant_override("v_separation", 8)
	_board_rect.add_child(item_grid)

	for i in range(MAX_SLOTS):
		var btn := Button.new()
		btn.name = "Slot%d" % (i + 1)
		btn.custom_minimum_size = Vector2(39.0, 41.0)
		btn.focus_mode = Control.FOCUS_ALL
		btn.clip_contents = true
		btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		btn.add_theme_stylebox_override("hover", VioletUITheme.make_panel_style(Color(0.95, 0.84, 0.56, 0.14), VioletUITheme.COL_BORDER_BRASS, 1, 2, 0))
		btn.add_theme_stylebox_override("focus", VioletUITheme.make_panel_style(Color(0.95, 0.84, 0.56, 0.16), VioletUITheme.COL_BORDER_FOCUS, 2, 2, 0))
		btn.add_theme_stylebox_override("pressed", VioletUITheme.make_panel_style(Color(0.95, 0.84, 0.56, 0.24), VioletUITheme.COL_BORDER_FOCUS, 2, 2, 0))
		btn.pressed.connect(_on_slot_activated.bind(i))
		btn.focus_entered.connect(_on_slot_focused.bind(i))
		item_grid.add_child(btn)

		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
		btn.add_child(icon)

		var count_lbl := Label.new()
		count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		count_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 2)
		count_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		VioletUITheme.style_label(count_lbl, 10, VioletUITheme.COL_TEXT_GOLD)
		btn.add_child(count_lbl)

		_slot_buttons.append(btn)
		_slot_icons.append(icon)
		_slot_counts.append(count_lbl)

	# Right: HAND SLOTS 1..8 (2x4 grid aligned over right hand slots)
	var hand_grid := GridContainer.new()
	hand_grid.position = Vector2(514.0, 104.0)
	hand_grid.columns = 2
	hand_grid.add_theme_constant_override("h_separation", 18)
	hand_grid.add_theme_constant_override("v_separation", 14)
	_board_rect.add_child(hand_grid)

	# Visual order on inventory.png: col0 = [1, 3, 5, 7]? Actually image shows:
	# Row 0: 1 | 5, Row 1: 2 | 4? Let's map cleanly 1..8 by slot index
	for i in range(MAX_SLOTS):
		var h_btn := Button.new()
		h_btn.custom_minimum_size = Vector2(48.0, 48.0)
		h_btn.flat = true
		h_btn.focus_mode = Control.FOCUS_ALL
		VioletUITheme.apply_button_styles(h_btn, Color(0.05, 0.04, 0.04, 0.25), Color(0.8, 0.7, 0.5, 0.35))
		h_btn.pressed.connect(hold_hand_slot.bind(i + 1))
		hand_grid.add_child(h_btn)

		var h_icon := TextureRect.new()
		h_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		h_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
		h_btn.add_child(h_icon)

		_hand_buttons.append(h_btn)
		_hand_icons.append(h_icon)

	for i in range(MAX_SLOTS):
		_slot_buttons[i].focus_neighbor_left = _slot_buttons[(i - 1 + MAX_SLOTS) % MAX_SLOTS].get_path()
		_slot_buttons[i].focus_neighbor_right = _slot_buttons[(i + 1) % MAX_SLOTS].get_path()
		_slot_buttons[i].focus_neighbor_bottom = _use_btn.get_path()
	_use_btn.focus_neighbor_top = _slot_buttons[0].get_path()


func _connect_game_state() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	if gs.has_signal("inventory_changed") and not gs.inventory_changed.is_connected(_refresh_slots):
		gs.inventory_changed.connect(_refresh_slots)
	if gs.has_signal("sanity_changed") and not gs.sanity_changed.is_connected(_on_sanity_changed):
		gs.sanity_changed.connect(_on_sanity_changed)
	if gs.has_signal("flashlight_changed") and not gs.flashlight_changed.is_connected(_on_flashlight_changed):
		gs.flashlight_changed.connect(_on_flashlight_changed)
	if gs.has_signal("dialogue_active_changed") and not gs.dialogue_active_changed.is_connected(_on_dialogue_active_changed):
		gs.dialogue_active_changed.connect(_on_dialogue_active_changed)
	if gs.has_signal("accessibility_changed") and not gs.accessibility_changed.is_connected(_apply_accessibility):
		gs.accessibility_changed.connect(_apply_accessibility)


func _apply_accessibility() -> void:
	var gs := get_node_or_null("/root/GameState")
	var t_scale := 1.0
	var opacity := 0.96
	if gs != null:
		if "ui_text_scale" in gs:
			t_scale = float(gs.ui_text_scale)
		if "ui_panel_opacity" in gs:
			opacity = float(gs.ui_panel_opacity)
	if _board_rect != null:
		_board_rect.modulate.a = opacity
	if _status_panel != null:
		_status_panel.self_modulate.a = opacity
	VioletUITheme.style_label(_item_name_lbl, 11, VioletUITheme.COL_TEXT_GOLD, t_scale)
	VioletUITheme.style_label(_item_desc_lbl, 10, VioletUITheme.COL_TEXT_MAIN, t_scale)
	VioletUITheme.style_label(_sanity_label, 11, VioletUITheme.COL_TEXT_MAIN, t_scale)
	VioletUITheme.style_label(_flashlight_badge, 11, VioletUITheme.COL_TEXT_MUTED, t_scale)


func _unhandled_input(event: InputEvent) -> void:
	if _is_transitioning or _hidden_by_dialogue:
		return
	var global_ui := get_node_or_null("/root/GlobalUi")
	if global_ui != null:
		for modal_name in ["camera_bag_ui", "codex_ui"]:
			var modal: Node = global_ui.get(modal_name)
			if modal != null and modal.has_method("is_open") and bool(modal.is_open()):
				return
	if event is InputEventKey and event.pressed and not event.echo:
		var slot_pressed := _get_number_key_slot((event as InputEventKey).keycode)
		if slot_pressed > 0:
			hold_hand_slot(slot_pressed)
			get_viewport().set_input_as_handled()
			return
	if handle_toggle_input_locally:
		if event.is_action_pressed("toggle_inventory") or (event.is_action_pressed("ui_cancel") and _is_open_state):
			toggle()
			get_viewport().set_input_as_handled()


func _get_number_key_slot(keycode: Key) -> int:
	match keycode:
		KEY_1, KEY_KP_1: return 1
		KEY_2, KEY_KP_2: return 2
		KEY_3, KEY_KP_3: return 3
		KEY_4, KEY_KP_4: return 4
		KEY_5, KEY_KP_5: return 5
		KEY_6, KEY_KP_6: return 6
		KEY_7, KEY_KP_7: return 7
		KEY_8, KEY_KP_8: return 8
		_: return 0


func toggle() -> void:
	if _is_transitioning:
		return
	if _is_open_state:
		close()
	else:
		open()


func open() -> void:
	if _is_transitioning or _is_open_state or _hidden_by_dialogue:
		return
	_is_open_state = true
	_refresh_slots()
	_animate_open(true)


func close(force: bool = false) -> void:
	if force:
		if _tween != null and _tween.is_valid():
			_tween.kill()
		_is_transitioning = false
		_is_open_state = false
		_dimmer.visible = false
		_root_container.visible = false
		_root_container.modulate.a = 0.0
		_root_container.position.y = 0.0
		return
	if _is_transitioning or not _is_open_state:
		return
	_is_open_state = false
	_animate_open(false)


func is_open() -> bool:
	return _is_open_state


func is_transitioning() -> bool:
	return _is_transitioning


func _on_dialogue_active_changed(active: bool) -> void:
	_hidden_by_dialogue = active
	if active and (_is_open_state or _is_transitioning):
		close(true)


func _animate_open(opening: bool) -> void:
	_is_transitioning = true
	if _tween != null and _tween.is_valid():
		_tween.kill()

	var gs := get_node_or_null("/root/GameState")
	var dur := VioletUITheme.get_anim_duration(0.20, gs)
	_play_sfx(SFX_OPEN if opening else SFX_CLOSE)

	if opening:
		_dimmer.visible = true
		_root_container.visible = true
		_dimmer.modulate.a = 0.0
		_root_container.modulate.a = 0.0
		_root_container.position.y = SLIDE_OFFSET_Y

		_tween = create_tween().set_parallel(true)
		_tween.tween_property(_dimmer, "modulate:a", 1.0, dur)
		_tween.tween_property(_root_container, "modulate:a", 1.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tween.tween_property(_root_container, "position:y", 0.0, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await _tween.finished
		_is_transitioning = false
		if _slot_buttons.size() > _selected_slot_index:
			_slot_buttons[_selected_slot_index].grab_focus()
	else:
		_tween = create_tween().set_parallel(true)
		_tween.tween_property(_dimmer, "modulate:a", 0.0, dur)
		_tween.tween_property(_root_container, "modulate:a", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tween.tween_property(_root_container, "position:y", SLIDE_OFFSET_Y, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await _tween.finished
		_dimmer.visible = false
		_root_container.visible = false
		_root_container.position.y = 0.0
		_is_transitioning = false


func _refresh_slots() -> void:
	var gs := get_node_or_null("/root/GameState")
	var items: Array = gs.get_all_items() if gs != null and gs.has_method("get_all_items") else []

	for i in range(MAX_SLOTS):
		if i < items.size():
			var item: Dictionary = items[i]
			var tex := item.get("icon", null) as Texture2D
			_slot_icons[i].texture = tex
			_hand_icons[i].texture = tex
			var cnt := int(item.get("count", 1))
			var item_id := str(item.get("id", ""))
			if item_id == "film_box":
				_slot_counts[i].text = "%d/4" % cnt
			elif cnt > 1:
				_slot_counts[i].text = "x%d" % cnt
			else:
				_slot_counts[i].text = ""
		else:
			_slot_icons[i].texture = null
			_hand_icons[i].texture = null
			_slot_counts[i].text = ""

	_update_status_header()
	_update_detail_panel(_selected_slot_index)


func _update_status_header() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	if "sanity" in gs and _sanity_label != null and _sanity_bar != null:
		var san := float(gs.sanity)
		_sanity_bar.value = san
		_sanity_label.text = "สติ %d%%" % int(round(san))
	if _flashlight_badge != null:
		if not gs.has_item("flashlight"):
			_flashlight_badge.text = "[F] ไฟฉาย: ยังไม่มี"
			_flashlight_badge.modulate = VioletUITheme.COL_TEXT_MUTED
		elif bool(gs.flashlight_on):
			_flashlight_badge.text = "[F] ไฟฉาย: เปิดอยู่"
			_flashlight_badge.modulate = VioletUITheme.COL_TEXT_GOLD
		elif gs.can_use_flashlight():
			_flashlight_badge.text = "[F] ไฟฉาย: พร้อมใช้"
			_flashlight_badge.modulate = VioletUITheme.COL_TEXT_MAIN
		else:
			_flashlight_badge.text = "[F] ไฟฉาย: ใช้ได้เฉพาะที่มืด"
			_flashlight_badge.modulate = VioletUITheme.COL_TEXT_MUTED


func _on_sanity_changed(_new_val: float, _delta: float) -> void:
	_update_status_header()


func _on_flashlight_changed(_is_on: bool, _allowed: bool) -> void:
	_update_status_header()


func _on_slot_focused(idx: int) -> void:
	if _selected_slot_index != idx:
		_play_sfx(SFX_TICK)
	_selected_slot_index = idx
	_update_detail_panel(idx)


func _on_slot_activated(idx: int) -> void:
	_selected_slot_index = idx
	_play_sfx(SFX_TICK)
	_update_detail_panel(idx)
	_highlight_selected_slot()


func _highlight_selected_slot() -> void:
	for i in range(_slot_buttons.size()):
		var is_sel := (i == _selected_slot_index)
		if is_sel:
			_slot_buttons[i].add_theme_stylebox_override("normal", VioletUITheme.make_panel_style(Color(0.95, 0.84, 0.56, 0.14), VioletUITheme.COL_BORDER_FOCUS, 2, 2, 0))
		else:
			_slot_buttons[i].add_theme_stylebox_override("normal", StyleBoxEmpty.new())


func _on_use_pressed() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("use_inventory_slot"):
		gs.use_inventory_slot(_selected_slot_index)
		_refresh_slots()


func _update_detail_panel(idx: int) -> void:
	var gs := get_node_or_null("/root/GameState")
	var items: Array = gs.get_all_items() if gs != null and gs.has_method("get_all_items") else []

	if idx < 0 or idx >= items.size():
		_preview_icon.texture = null
		_item_name_lbl.text = "ช่องว่าง (%d/%d)" % [idx + 1, MAX_SLOTS]
		_item_desc_lbl.text = "ไม่มีไอเทมในช่องนี้"
		_use_btn.disabled = true
		_use_btn.text = "ว่าง"
		return

	var item: Dictionary = items[idx]
	var item_id := str(item.get("id", ""))
	_preview_icon.texture = item.get("icon", null) as Texture2D
	_item_name_lbl.text = str(item.get("name", item_id))
	_item_desc_lbl.text = str(item.get("desc", ""))
	_use_btn.disabled = false

	if item_id == "herb":
		_use_btn.text = "ใช้ (+33% สติ)"
	elif item_id == "flashlight":
		_use_btn.text = "เปิด/ปิดไฟ"
	elif item_id == "film_box":
		_use_btn.text = "ดูม้วนฟิล์ม"
	else:
		_use_btn.text = "ถือ/ใช้งาน"


func hold_hand_slot(slot_number: int) -> void:
	if slot_number < 1 or slot_number > MAX_SLOTS:
		return
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return

	var items: Array = gs.get_all_items()
	var idx := slot_number - 1
	if idx < 0 or idx >= items.size():
		_active_hand_slot = 0
		item_unequipped.emit(slot_number)
		gs.set_held_item(null, 0)
		return

	var item_dict: Dictionary = items[idx]
	if str(item_dict.get("id", "")) == "herb":
		gs.use_inventory_slot(idx)
		return

	if _active_hand_slot == slot_number:
		_active_hand_slot = 0
		item_unequipped.emit(slot_number)
		gs.set_held_item(null, 0)
	else:
		_active_hand_slot = slot_number
		item_equipped.emit(slot_number, item_dict)
		gs.set_held_item(item_dict, slot_number)


func _play_sfx(stream: AudioStream) -> void:
	if _sfx_player != null and stream != null:
		_sfx_player.stream = stream
		_sfx_player.play()
