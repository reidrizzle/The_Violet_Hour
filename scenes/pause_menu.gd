extends CanvasLayer

const TITLE_SCENE: String = "res://scenes/TitleScreen.tscn"
const SFX_CLICK: AudioStream = preload("res://assets/audio/sfx/ui_advance.wav")
const SFX_HOVER: AudioStream = preload("res://assets/audio/sfx/ui_prompt_tick.wav")

var _is_open_state: bool = false
var _is_transitioning: bool = false
var _tween: Tween = null

var _dimmer: ColorRect
var _main_panel: PanelContainer
var _settings_panel: PanelContainer
var _resume_btn: Button
var _load_btn: Button
var _sfx_player: AudioStreamPlayer


func _ready() -> void:
	layer = 45
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_dimmer.visible = false
	_main_panel.visible = false
	_settings_panel.visible = false


func _build_ui() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = &"SFX"
	_sfx_player.volume_db = -10.0
	_sfx_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_sfx_player)

	_dimmer = ColorRect.new()
	_dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dimmer.color = Color(0.02, 0.015, 0.03, 0.62)
	_dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dimmer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dimmer.add_child(center)

	# Main Pause Box (matching Cozy-Folk Horror wooden/brass aesthetic)
	_main_panel = PanelContainer.new()
	_main_panel.custom_minimum_size = Vector2(268, 276)
	_main_panel.pivot_offset = Vector2(134, 138)
	_main_panel.add_theme_stylebox_override("panel", VioletUITheme.make_panel_style(Color(0.14, 0.10, 0.08, 0.97), VioletUITheme.COL_BORDER_BRASS, 2, 4, 10))
	center.add_child(_main_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 7)
	_main_panel.add_child(vbox)

	# Header plaque
	var header_panel := PanelContainer.new()
	header_panel.add_theme_stylebox_override("panel", VioletUITheme.make_panel_style(Color(0.24, 0.17, 0.12, 1.0), VioletUITheme.COL_BORDER_BRASS, 1, 3, 2))
	vbox.add_child(header_panel)

	var title := Label.new()
	title.text = "PAUSE / หยุดเกม"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	VioletUITheme.style_label(title, 15, VioletUITheme.COL_TEXT_GOLD)
	header_panel.add_child(title)

	_resume_btn = _make_pause_btn("เล่นต่อ (RESUME)", close)
	vbox.add_child(_resume_btn)

	var set_btn := _make_pause_btn("ตั้งค่า (SETTINGS)", _open_settings)
	vbox.add_child(set_btn)

	var save_btn := _make_pause_btn("บันทึกเกม (SAVE)", _on_save)
	vbox.add_child(save_btn)

	_load_btn = _make_pause_btn("โหลดเกม (LOAD)", _on_load)
	vbox.add_child(_load_btn)

	var main_btn := _make_pause_btn("กลับหน้าหลัก (MAIN MENU)", _on_main_menu)
	vbox.add_child(main_btn)

	var btns := [_resume_btn, set_btn, save_btn, _load_btn, main_btn]
	for i in range(btns.size()):
		btns[i].focus_neighbor_top = btns[(i - 1 + btns.size()) % btns.size()].get_path()
		btns[i].focus_neighbor_bottom = btns[(i + 1) % btns.size()].get_path()

	# Settings Sub-Panel
	_settings_panel = PanelContainer.new()
	_settings_panel.visible = false
	_settings_panel.custom_minimum_size = Vector2(390, 250)
	_settings_panel.add_theme_stylebox_override("panel", VioletUITheme.make_panel_style(Color(0.14, 0.10, 0.08, 0.98), VioletUITheme.COL_BORDER_BRASS, 2, 4, 10))
	center.add_child(_settings_panel)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 10)
	_settings_panel.add_child(sv)

	var st := Label.new()
	st.text = "ตั้งค่า & การเข้าถึง (SETTINGS)"
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	VioletUITheme.style_label(st, 15, VioletUITheme.COL_TEXT_GOLD)
	sv.add_child(st)

	var text_row := HBoxContainer.new()
	text_row.add_theme_constant_override("separation", 6)
	sv.add_child(text_row)
	var tl := Label.new()
	tl.text = "ขนาดตัวอักษร:"
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	VioletUITheme.style_label(tl, 12, VioletUITheme.COL_TEXT_MAIN)
	text_row.add_child(tl)
	text_row.add_child(_make_small_btn("S", func() -> void: _set_text_scale(0.88)))
	text_row.add_child(_make_small_btn("M", func() -> void: _set_text_scale(1.0)))
	text_row.add_child(_make_small_btn("L", func() -> void: _set_text_scale(1.16)))

	var op_row := HBoxContainer.new()
	op_row.add_theme_constant_override("separation", 6)
	sv.add_child(op_row)
	var ol := Label.new()
	ol.text = "ความทึบกล่อง:"
	ol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	VioletUITheme.style_label(ol, 12, VioletUITheme.COL_TEXT_MAIN)
	op_row.add_child(ol)
	op_row.add_child(_make_small_btn("75%", func() -> void: _set_opacity(0.75)))
	op_row.add_child(_make_small_btn("92%", func() -> void: _set_opacity(0.92)))
	op_row.add_child(_make_small_btn("100%", func() -> void: _set_opacity(1.0)))

	var motion_btn := CheckButton.new()
	motion_btn.text = "ลดแสงวูบ / ลดเอฟเฟกต์ (Reduce Motion)"
	VioletUITheme.apply_button_styles(motion_btn)
	motion_btn.toggled.connect(func(on: bool) -> void:
		var gs := get_node_or_null("/root/GameState")
		if gs != null:
			gs.set_accessibility(float(gs.ui_text_scale), float(gs.ui_panel_opacity), on)
	)
	sv.add_child(motion_btn)

	sv.add_child(_make_pause_btn("กลับ (BACK)", _close_settings))


func _make_pause_btn(txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(236, 34)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", VioletUITheme.make_panel_style(Color(0.22, 0.16, 0.12, 0.92), Color(0.56, 0.44, 0.30, 0.85), 1, 3, 2))
	b.add_theme_stylebox_override("hover", VioletUITheme.make_panel_style(Color(0.32, 0.22, 0.34, 0.98), Color(0.88, 0.72, 0.98, 0.95), 2, 3, 3))
	b.add_theme_stylebox_override("focus", VioletUITheme.make_panel_style(Color(0.32, 0.22, 0.34, 0.98), Color(0.92, 0.78, 1.0, 1.0), 2, 3, 3))
	b.add_theme_stylebox_override("pressed", VioletUITheme.make_panel_style(Color(0.40, 0.28, 0.42, 1.0), VioletUITheme.COL_BORDER_FOCUS, 2, 3, 1))
	b.add_theme_stylebox_override("disabled", VioletUITheme.make_panel_style(Color(0.12, 0.09, 0.08, 0.55), Color(0.35, 0.28, 0.24, 0.4), 1, 3, 0))
	b.add_theme_font_override("font", VioletUITheme.THAI_FONT)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", VioletUITheme.COL_TEXT_MAIN)
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.84, 1.0))
	b.add_theme_color_override("font_focus_color", Color(1.0, 0.95, 0.84, 1.0))
	b.pressed.connect(func() -> void:
		_play_sfx(SFX_CLICK)
		cb.call()
	)
	b.focus_entered.connect(func() -> void:
		_play_sfx(SFX_HOVER)
	)
	return b


func _make_small_btn(txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(48, 26)
	VioletUITheme.apply_button_styles(b)
	b.pressed.connect(func() -> void:
		_play_sfx(SFX_CLICK)
		cb.call()
	)
	return b


func is_open() -> bool:
	return _is_open_state


func is_transitioning() -> bool:
	return _is_transitioning


func toggle() -> void:
	if _is_transitioning:
		return
	if _is_open_state:
		close()
	else:
		open()


func open() -> void:
	if _is_transitioning or _is_open_state:
		return
	_is_open_state = true
	_settings_panel.visible = false
	_main_panel.visible = true

	var gs := get_node_or_null("/root/GameState")
	if _load_btn != null and gs != null and gs.has_method("has_checkpoint_save"):
		_load_btn.disabled = not bool(gs.has_checkpoint_save())

	get_tree().paused = true
	_animate(true)


func close() -> void:
	if _is_transitioning or not _is_open_state:
		return
	_is_open_state = false
	_animate(false)


func _animate(opening: bool) -> void:
	_is_transitioning = true
	if _tween != null and _tween.is_valid():
		_tween.kill()

	var gs := get_node_or_null("/root/GameState")
	var dur := VioletUITheme.get_anim_duration(0.18, gs)

	if opening:
		_dimmer.visible = true
		_dimmer.modulate.a = 0.0
		_main_panel.scale = Vector2(0.88, 0.88)
		_main_panel.modulate.a = 0.0

		_tween = create_tween().set_parallel(true)
		_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_tween.tween_property(_dimmer, "modulate:a", 1.0, dur)
		_tween.tween_property(_main_panel, "modulate:a", 1.0, dur)
		_tween.tween_property(_main_panel, "scale", Vector2.ONE, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await _tween.finished
		_is_transitioning = false
		if _resume_btn != null:
			_resume_btn.grab_focus()
	else:
		_tween = create_tween().set_parallel(true)
		_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_tween.tween_property(_dimmer, "modulate:a", 0.0, dur)
		_tween.tween_property(_main_panel, "modulate:a", 0.0, dur)
		_tween.tween_property(_main_panel, "scale", Vector2(0.90, 0.90), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await _tween.finished
		_dimmer.visible = false
		_settings_panel.visible = false
		_main_panel.scale = Vector2.ONE
		get_tree().paused = false
		_is_transitioning = false


func _open_settings() -> void:
	var gui := get_node_or_null("/root/GlobalUi")
	if gui != null and gui.has_method("open_settings"):
		gui.open_settings()
	else:
		_main_panel.visible = false
		_settings_panel.visible = true


func _close_settings() -> void:
	_settings_panel.visible = false
	_main_panel.visible = true


func _on_save() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("save_checkpoint"):
		var cur := get_tree().current_scene
		var path := cur.scene_file_path if cur != null and not cur.scene_file_path.is_empty() else "res://scenes/scene_01_station.tscn"
		gs.save_checkpoint(path)
		if _load_btn != null:
			_load_btn.disabled = false


func _on_load() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or not gs.has_method("load_checkpoint"):
		return
	var target: String = str(gs.load_checkpoint())
	if target.is_empty():
		return
	_is_open_state = false
	_dimmer.visible = false
	get_tree().paused = false
	var router := get_node_or_null("/root/SceneRouter")
	if router != null:
		router.transition_to_scene(target, Vector2(520, 1016), true)


func _on_main_menu() -> void:
	_is_open_state = false
	_dimmer.visible = false
	get_tree().paused = false
	var router := get_node_or_null("/root/SceneRouter")
	if router != null:
		router.transition_to_scene(TITLE_SCENE, Vector2.ZERO, true)
	else:
		get_tree().change_scene_to_file(TITLE_SCENE)


func _set_text_scale(val: float) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.set_accessibility(val, float(gs.ui_panel_opacity), bool(gs.reduce_motion))


func _set_opacity(val: float) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.set_accessibility(float(gs.ui_text_scale), val, bool(gs.reduce_motion))


func _play_sfx(stream: AudioStream) -> void:
	if _sfx_player != null and stream != null:
		_sfx_player.stream = stream
		_sfx_player.play()
