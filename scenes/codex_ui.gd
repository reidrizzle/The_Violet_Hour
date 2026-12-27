extends CanvasLayer

const SFX_OPEN: AudioStream = preload("res://assets/audio/sfx/ui_advance.wav")
const SFX_CLOSE: AudioStream = preload("res://assets/audio/sfx/cloth_camera_02.wav")
const SFX_TAB: AudioStream = preload("res://assets/audio/sfx/ui_prompt_tick.wav")

enum Tab { MEMORY = 0, EVIDENCE = 1, HANDWRITING = 2 }

var _is_open_state: bool = false
var _is_transitioning: bool = false
var _current_tab: int = Tab.MEMORY
var _tween: Tween = null

var _dimmer: ColorRect
var _book_panel: PanelContainer
var _tab_buttons: Array[Button] = []
var _summary_lbl: Label
var _checkpoint_banner: PanelContainer
var _checkpoint_lbl: Label
var _grid: GridContainer
var _preview_tex: TextureRect
var _detail_title: Label
var _detail_where: Label
var _detail_desc: RichTextLabel
var _close_btn: Button
var _sfx_player: AudioStreamPlayer


func _ready() -> void:
	layer = 24
	_build_ui()
	_connect_signals()
	_apply_accessibility()
	_refresh_content()
	_is_open_state = false
	_dimmer.visible = false
	_book_panel.visible = false


func _build_ui() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = &"SFX"
	_sfx_player.volume_db = -10.0
	add_child(_sfx_player)

	_dimmer = ColorRect.new()
	_dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dimmer.color = Color(0.02, 0.015, 0.025, 0.62)
	_dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dimmer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dimmer.add_child(center)

	_book_panel = PanelContainer.new()
	_book_panel.name = "BookPanel"
	_book_panel.custom_minimum_size = Vector2(730, 390)
	_book_panel.pivot_offset = Vector2(365, 195)
	_book_panel.add_theme_stylebox_override("panel", VioletUITheme.make_panel_style(VioletUITheme.COL_BG_DARK, VioletUITheme.COL_BORDER_BRASS, 2, 3, 10))
	center.add_child(_book_panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 6)
	_book_panel.add_child(root_vbox)

	# Header + Tabs
	var header_hbox := HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 6)
	root_vbox.add_child(header_hbox)

	var title_lbl := Label.new()
	title_lbl.text = "สมุดบันทึก · Codex"
	VioletUITheme.style_label(title_lbl, 15, VioletUITheme.COL_TEXT_GOLD)
	header_hbox.add_child(title_lbl)

	var tab_names := ["ความทรงจำ (M01-M10)", "หลักฐาน (E1-E3)", "ลายมือ (#1-#6 / #0)"]
	for i in range(tab_names.size()):
		var t_btn := Button.new()
		t_btn.text = tab_names[i]
		t_btn.custom_minimum_size = Vector2(138, 26)
		VioletUITheme.apply_button_styles(t_btn)
		t_btn.pressed.connect(select_tab.bind(i))
		header_hbox.add_child(t_btn)
		_tab_buttons.append(t_btn)

	for i in range(_tab_buttons.size()):
		_tab_buttons[i].focus_neighbor_left = _tab_buttons[(i - 1 + _tab_buttons.size()) % _tab_buttons.size()].get_path()
		_tab_buttons[i].focus_neighbor_right = _tab_buttons[(i + 1) % _tab_buttons.size()].get_path()

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_hbox.add_child(spacer)

	_close_btn = Button.new()
	_close_btn.text = "ปิด [J]"
	_close_btn.custom_minimum_size = Vector2(64, 26)
	VioletUITheme.apply_button_styles(_close_btn)
	_close_btn.pressed.connect(close)
	header_hbox.add_child(_close_btn)

	# Summary + Checkpoint Warning Banner
	_summary_lbl = Label.new()
	VioletUITheme.style_label(_summary_lbl, 12, VioletUITheme.COL_TEXT_MUTED)
	root_vbox.add_child(_summary_lbl)

	_checkpoint_banner = PanelContainer.new()
	_checkpoint_banner.visible = false
	_checkpoint_banner.add_theme_stylebox_override("panel", VioletUITheme.make_panel_style(Color(0.22, 0.11, 0.08, 0.92), VioletUITheme.COL_TEXT_WARN, 1, 2, 2))
	root_vbox.add_child(_checkpoint_banner)

	_checkpoint_lbl = Label.new()
	_checkpoint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	VioletUITheme.style_label(_checkpoint_lbl, 11, VioletUITheme.COL_TEXT_WARN)
	_checkpoint_banner.add_child(_checkpoint_lbl)

	# Main Split: Left Grid + Right Big Preview Page
	var body_hbox := HBoxContainer.new()
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 10)
	root_vbox.add_child(body_hbox)

	var left_scroll := ScrollContainer.new()
	left_scroll.custom_minimum_size = Vector2(416, 268)
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_child(left_scroll)

	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	left_scroll.add_child(_grid)

	# Right Detail Page
	var detail_panel := PanelContainer.new()
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_panel.add_theme_stylebox_override("panel", VioletUITheme.make_panel_style(VioletUITheme.COL_BG_CARD, VioletUITheme.COL_BORDER_DIM, 1, 2, 3))
	body_hbox.add_child(detail_panel)

	var detail_vbox := VBoxContainer.new()
	detail_vbox.add_theme_constant_override("separation", 6)
	detail_panel.add_child(detail_vbox)

	_preview_tex = TextureRect.new()
	_preview_tex.custom_minimum_size = Vector2(256, 148)
	_preview_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	detail_vbox.add_child(_preview_tex)

	_detail_title = Label.new()
	_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_vbox.add_child(_detail_title)

	_detail_where = Label.new()
	_detail_where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_vbox.add_child(_detail_where)

	_detail_desc = RichTextLabel.new()
	_detail_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_desc.fit_content = false
	detail_vbox.add_child(_detail_desc)


func _connect_signals() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	for sig_name in ["book_memory_changed", "evidence_changed", "handwriting_changed", "film_state_changed"]:
		if gs.has_signal(sig_name) and not gs.is_connected(sig_name, _refresh_content):
			gs.connect(sig_name, _refresh_content)
	if gs.has_signal("accessibility_changed") and not gs.accessibility_changed.is_connected(_apply_accessibility):
		gs.accessibility_changed.connect(_apply_accessibility)


func _apply_accessibility() -> void:
	var gs := get_node_or_null("/root/GameState")
	var t_scale := 1.0
	var opacity := 0.94
	if gs != null:
		if "ui_text_scale" in gs:
			t_scale = float(gs.ui_text_scale)
		if "ui_panel_opacity" in gs:
			opacity = float(gs.ui_panel_opacity)
	if _book_panel != null:
		_book_panel.self_modulate.a = opacity
	VioletUITheme.style_label(_detail_title, 13, VioletUITheme.COL_TEXT_GOLD, t_scale)
	VioletUITheme.style_label(_detail_where, 11, VioletUITheme.COL_TEXT_MUTED, t_scale)
	VioletUITheme.style_richtext(_detail_desc, 12, VioletUITheme.COL_TEXT_MAIN, t_scale)


func open() -> void:
	open_tab(_current_tab)


func open_tab(tab_index: int) -> void:
	if _is_transitioning:
		return
	_current_tab = clampi(tab_index, 0, 2)
	if _is_open_state:
		_refresh_content()
		return
	_is_open_state = true
	_refresh_content()
	_animate(true)


func close() -> void:
	if _is_transitioning or not _is_open_state:
		return
	_is_open_state = false
	_animate(false)


func toggle() -> void:
	if _is_transitioning:
		return
	if _is_open_state:
		close()
	else:
		open()


func is_open() -> bool:
	return _is_open_state


func is_transitioning() -> bool:
	return _is_transitioning


func select_tab(tab_index: int) -> void:
	if _current_tab == tab_index:
		return
	_current_tab = clampi(tab_index, 0, 2)
	_play_sfx(SFX_TAB)
	_refresh_content()


func _animate(opening: bool) -> void:
	_is_transitioning = true
	if _tween != null and _tween.is_valid():
		_tween.kill()

	var gs := get_node_or_null("/root/GameState")
	var dur := VioletUITheme.get_anim_duration(0.22, gs)
	_play_sfx(SFX_OPEN if opening else SFX_CLOSE)

	if opening:
		_dimmer.visible = true
		_book_panel.visible = true
		_book_panel.pivot_offset = _book_panel.size * 0.5
		_dimmer.modulate.a = 0.0
		_book_panel.modulate.a = 0.0
		_book_panel.scale = Vector2(0.86, 0.92)

		_tween = create_tween().set_parallel(true)
		_tween.tween_property(_dimmer, "modulate:a", 1.0, dur)
		_tween.tween_property(_book_panel, "modulate:a", 1.0, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tween.tween_property(_book_panel, "scale", Vector2.ONE, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await _tween.finished
		_is_transitioning = false
		if _grid.get_child_count() > 0 and _grid.get_child(0) is Control:
			(_grid.get_child(0) as Control).grab_focus()
		elif _tab_buttons.size() > _current_tab:
			_tab_buttons[_current_tab].grab_focus()
	else:
		_tween = create_tween().set_parallel(true)
		_tween.tween_property(_dimmer, "modulate:a", 0.0, dur)
		_tween.tween_property(_book_panel, "modulate:a", 0.0, dur)
		_tween.tween_property(_book_panel, "scale", Vector2(0.88, 0.92), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await _tween.finished
		_dimmer.visible = false
		_book_panel.visible = false
		_book_panel.scale = Vector2.ONE
		_is_transitioning = false


func _refresh_content() -> void:
	for i in range(_tab_buttons.size()):
		var active := (i == _current_tab)
		VioletUITheme.apply_button_styles(
			_tab_buttons[i],
			VioletUITheme.COL_BG_ACTIVE if active else VioletUITheme.COL_BG_SLOT,
			VioletUITheme.COL_BORDER_FOCUS if active else VioletUITheme.COL_BORDER_DIM
		)

	for child in _grid.get_children():
		child.queue_free()

	_checkpoint_banner.visible = false

	match _current_tab:
		Tab.MEMORY:
			_populate_memories()
		Tab.EVIDENCE:
			_populate_evidence()
		Tab.HANDWRITING:
			_populate_handwriting()


func _populate_memories() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	_grid.columns = 5
	var catalog: Array = gs.get_memory_catalog()
	var unlocked_count := 0
	var first_entry: Dictionary = {}

	for entry in catalog:
		var mem_id := str(entry["id"])
		var unlocked: bool = gs.has_book_memory(mem_id)
		if unlocked:
			unlocked_count += 1
		var slot_data: Dictionary = (entry as Dictionary).duplicate()
		slot_data["unlocked"] = unlocked
		if first_entry.is_empty():
			first_entry = slot_data
		_add_codex_card(slot_data, Vector2(76, 76), str(entry["spot"]) if not unlocked else mem_id)

	_summary_lbl.text = "สมุดความทรงจำ: ปลดล็อกแล้ว %d / %d จุด (F01-F10 · ไม่มีแต้ม เป็นลอร์ในเรื่อง)" % [unlocked_count, catalog.size()]
	_show_detail(first_entry)


func _populate_evidence() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	_grid.columns = 3
	var catalog: Array = gs.get_evidence_catalog()
	var rolls: Dictionary = gs.film_rolls if "film_rolls" in gs else {}
	var ready_count := 0
	var first_entry: Dictionary = {}

	for entry in catalog:
		var ev_id := str(entry["id"])
		var roll_id := str(entry["roll_id"])
		var roll_status := str(rolls.get(roll_id, {}).get("status", "uncollected"))
		var unlocked: bool = gs.has_evidence(ev_id) or roll_status == "developed"
		if unlocked:
			ready_count += 1

		var status_text := "ขาดม้วน %s" % roll_id
		if unlocked:
			status_text = "ล้างแล้ว (พร้อมวางโต๊ะสืบสวน)"
		elif roll_status == "collected":
			status_text = "ได้ม้วน %s แล้ว (รอล้างที่ I1)" % roll_id

		var slot_data: Dictionary = (entry as Dictionary).duplicate()
		slot_data["unlocked"] = unlocked
		slot_data["where"] = "สถานะ: %s" % status_text
		if first_entry.is_empty():
			first_entry = slot_data
		_add_codex_card(slot_data, Vector2(126, 118), "%s\n%s" % [ev_id, status_text])

	_summary_lbl.text = "สมุดหลักฐาน / โต๊ะสืบสวน (I2): ครบ %d / 3 ใบ (ใบละ 1 แต้ม)" % ready_count
	_show_detail(first_entry)


func _populate_handwriting() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	_grid.columns = 4
	var catalog: Array = gs.get_handwriting_catalog()
	var hw_count: int = gs.get_collected_handwriting_count()
	var first_entry: Dictionary = {}

	for entry in catalog:
		var hw_id := str(entry["id"])
		var unlocked: bool = gs.has_handwriting(hw_id)
		var slot_data: Dictionary = (entry as Dictionary).duplicate()
		slot_data["unlocked"] = unlocked
		if first_entry.is_empty():
			first_entry = slot_data
		_add_codex_card(slot_data, Vector2(94, 82), str(entry["num"]))

	_summary_lbl.text = "สมุดลายมือตัวอย่าง: เก็บแล้ว %d / 6 ชิ้น (#1-#6) · อ้างอิง #0 ลายมือแม่" % hw_count

	var summary: Dictionary = gs.get_checkpoint_missing_summary()
	var missing_hw: Array = summary.get("missing_hw", [])
	var missing_rolls: Array = summary.get("missing_rolls", [])
	var missing_spots: Array = summary.get("missing_spots", [])

	var warnings: Array[String] = []
	if not bool(summary.get("hw_ready", false)):
		warnings.append("ยังเก็บลายมือไม่ถึง 3 ชิ้นก่อน Checkpoint โต๊ะอาหารวัน 3 (ขาด: %s)" % ", ".join(missing_hw))
	elif not missing_hw.is_empty():
		warnings.append("ลายมือที่ยังขาด: %s" % ", ".join(missing_hw))
	if not missing_rolls.is_empty():
		warnings.append("ม้วนฟิล์มที่ยังไม่ได้รับ: %s" % ", ".join(missing_rolls))
	if not missing_spots.is_empty():
		warnings.append("จุดถ่ายที่ยังขาด: %s" % ", ".join(missing_spots))

	if not warnings.is_empty():
		_checkpoint_banner.visible = true
		_checkpoint_lbl.text = "แจ้งเตือนก่อน Checkpoint โต๊ะอาหารวัน 3: " + " | ".join(warnings)

	_show_detail(first_entry)


func _add_codex_card(data: Dictionary, card_size: Vector2, badge_text: String) -> void:
	var btn := Button.new()
	btn.custom_minimum_size = card_size
	btn.focus_mode = Control.FOCUS_ALL
	btn.clip_contents = true
	var unlocked := bool(data.get("unlocked", false))
	VioletUITheme.apply_button_styles(
		btn,
		VioletUITheme.COL_BG_SLOT if unlocked else Color(0.05, 0.04, 0.05, 0.72),
		VioletUITheme.COL_BORDER_BRASS if unlocked else VioletUITheme.COL_BORDER_DIM
	)

	var icon_path := str(data.get("icon_path", ""))
	if unlocked and not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		var tex := TextureRect.new()
		tex.texture = load(icon_path) as Texture2D
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
		btn.add_child(tex)
	else:
		var lock_lbl := Label.new()
		lock_lbl.text = badge_text
		lock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lock_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lock_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lock_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
		lock_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		VioletUITheme.style_label(lock_lbl, 11, VioletUITheme.COL_TEXT_MUTED)
		btn.add_child(lock_lbl)

	btn.pressed.connect(_show_detail.bind(data))
	btn.focus_entered.connect(_show_detail.bind(data))
	btn.mouse_entered.connect(_show_detail.bind(data))
	_grid.add_child(btn)


func _show_detail(data: Dictionary) -> void:
	if data.is_empty():
		_preview_tex.texture = null
		_detail_title.text = ""
		_detail_where.text = ""
		_detail_desc.text = ""
		return

	var unlocked := bool(data.get("unlocked", false))
	var icon_path := str(data.get("icon_path", ""))
	if unlocked and not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		_preview_tex.texture = load(icon_path) as Texture2D
		_preview_tex.modulate = Color.WHITE
	else:
		_preview_tex.texture = null

	if unlocked:
		_detail_title.text = str(data.get("name", ""))
		_detail_where.text = str(data.get("where", ""))
		_detail_desc.text = str(data.get("desc", ""))
	else:
		_detail_title.text = "%s (ยังไม่ปลดล็อก)" % str(data.get("name", ""))
		_detail_where.text = "ตำแหน่ง: %s" % str(data.get("where", ""))
		_detail_desc.text = "สำรวจหรือถ่ายภาพในฉากเพื่อบันทึกข้อมูลหน้านี้ลงในสมุด"


func _play_sfx(stream: AudioStream) -> void:
	if _sfx_player != null and stream != null:
		_sfx_player.stream = stream
		_sfx_player.play()
