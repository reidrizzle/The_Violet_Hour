extends Control

const TITLE_BG_TEX: Texture2D = preload("res://assets/ui/title_screen.jpg")
const NEW_GAME_BG_TEX: Texture2D = preload("res://assets/ui/new_game_screen.webp")
const FIRST_SCENE: String = "res://scenes/scene_01_station.tscn"
const SFX_CLICK: AudioStream = preload("res://assets/audio/sfx/ui_advance.wav")
const SFX_HOVER: AudioStream = preload("res://assets/audio/sfx/ui_prompt_tick.wav")
const BGM_BREEZE: AudioStream = preload("res://assets/audio/ambience/ambient_breeze_station.wav")

var _buttons: Array[Button] = []
var _indicators: Array[Label] = []
var _continue_btn: Button
var _bg_rect: TextureRect
var _red_window_glow: ColorRect
var _violet_lantern_glow: ColorRect
var _anim_time: float = 0.0
var _modal_dimmer: ColorRect
var _load_panel: PanelContainer
var _load_info_lbl: Label
var _load_go_btn: Button
var _settings_panel: PanelContainer
var _content_note_panel: PanelContainer
var _new_game_panel: Control
var _ng_slot_idx: int = 0
var _ng_mode_idx: int = 0
var _ng_size_idx: int = 1
var _ng_speed_idx: int = 1
var _ng_opacity_idx: int = 1
var _ng_flash_off: bool = false
var _ng_slot_lbl: Label
var _ng_mode_lbl: Label
var _ng_size_lbl: Label
var _ng_speed_lbl: Label
var _ng_opacity_lbl: Label
var _ng_flash_lbl: Label
var _sfx_player: AudioStreamPlayer
var _bgm_player: AudioStreamPlayer


func _ready() -> void:
	_build_ui()
	_refresh_save_state()


func _build_ui() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = &"SFX"
	_sfx_player.volume_db = -10.0
	add_child(_sfx_player)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.stream = BGM_BREEZE
	_bgm_player.volume_db = -18.0
	_bgm_player.bus = &"Master"
	add_child(_bgm_player)
	_bgm_player.play()

	# Fullscreen Title Artwork with subtle breathing zoom
	_bg_rect = TextureRect.new()
	_bg_rect.texture = TITLE_BG_TEX
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_rect.pivot_offset = Vector2(400.0, 225.0)
	add_child(_bg_rect)

	# Additive red darkroom window glow (3rd floor of Nii Photo)
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	_red_window_glow = ColorRect.new()
	_red_window_glow.material = add_mat
	_red_window_glow.anchor_left = 0.745
	_red_window_glow.anchor_right = 0.790
	_red_window_glow.anchor_top = 0.305
	_red_window_glow.anchor_bottom = 0.375
	_red_window_glow.color = Color(0.95, 0.14, 0.14, 0.28)
	_red_window_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_red_window_glow)

	_violet_lantern_glow = ColorRect.new()
	_violet_lantern_glow.material = add_mat
	_violet_lantern_glow.anchor_left = 0.248
	_violet_lantern_glow.anchor_right = 0.282
	_violet_lantern_glow.anchor_top = 0.545
	_violet_lantern_glow.anchor_bottom = 0.600
	_violet_lantern_glow.color = Color(0.68, 0.32, 0.92, 0.25)
	_violet_lantern_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_violet_lantern_glow)

	# Drifting twilight dust motes across the station
	var motes := CPUParticles2D.new()
	motes.position = Vector2(420.0, 240.0)
	motes.amount = 28
	motes.lifetime = 6.5
	motes.preprocess = 3.0
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents = Vector2(400.0, 200.0)
	motes.direction = Vector2(1.0, -0.25)
	motes.spread = 35.0
	motes.gravity = Vector2(0.0, -3.0)
	motes.initial_velocity_min = 6.0
	motes.initial_velocity_max = 16.0
	motes.scale_amount_min = 1.5
	motes.scale_amount_max = 3.2
	motes.color = Color(1.0, 0.86, 0.62, 0.42)
	add_child(motes)

	# 6 Interactive Overlay Buttons aligned to the drawn left-side menu plaques
	var specs := [
		{"name": "BtnContinue", "top": 0.440, "bottom": 0.502, "cb": _on_continue},
		{"name": "BtnNewGame", "top": 0.514, "bottom": 0.576, "cb": _on_new_game},
		{"name": "BtnLoadGame", "top": 0.588, "bottom": 0.650, "cb": _show_load_modal},
		{"name": "BtnSettings", "top": 0.662, "bottom": 0.724, "cb": _show_settings_modal},
		{"name": "BtnCodex", "top": 0.736, "bottom": 0.798, "cb": _on_open_codex},
		{"name": "BtnQuit", "top": 0.810, "bottom": 0.872, "cb": _on_quit},
	]

	for i in range(specs.size()):
		var sp: Dictionary = specs[i]
		var btn := Button.new()
		btn.name = str(sp["name"])
		btn.anchor_left = 0.056
		btn.anchor_right = 0.274
		btn.anchor_top = float(sp["top"])
		btn.anchor_bottom = float(sp["bottom"])
		btn.offset_left = 0.0
		btn.offset_right = 0.0
		btn.offset_top = 0.0
		btn.offset_bottom = 0.0
		btn.focus_mode = Control.FOCUS_ALL
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

		btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		btn.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())

		var indicator := Label.new()
		indicator.text = "▸"
		indicator.visible = false
		indicator.anchor_left = 0.0
		indicator.anchor_right = 0.0
		indicator.anchor_top = 0.0
		indicator.anchor_bottom = 1.0
		indicator.offset_left = -18.0
		indicator.offset_right = -2.0
		indicator.offset_top = 0.0
		indicator.offset_bottom = 0.0
		indicator.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
		VioletUITheme.style_label(indicator, 16, Color(0.98, 0.86, 0.56, 1.0))
		btn.add_child(indicator)
		_indicators.append(indicator)

		var cb: Callable = sp["cb"]
		btn.pressed.connect(func() -> void:
			_play_sfx(SFX_CLICK)
			cb.call()
		)
		btn.mouse_entered.connect(func() -> void:
			if not btn.disabled:
				indicator.visible = true
				_play_sfx(SFX_HOVER)
		)
		btn.mouse_exited.connect(func() -> void:
			if not btn.has_focus():
				indicator.visible = false
		)
		btn.focus_entered.connect(func() -> void:
			indicator.visible = true
			_play_sfx(SFX_HOVER)
		)
		btn.focus_exited.connect(func() -> void:
			indicator.visible = false
		)
		add_child(btn)
		_buttons.append(btn)

	_continue_btn = _buttons[0]

	for i in range(_buttons.size()):
		_buttons[i].focus_neighbor_top = _buttons[(i - 1 + _buttons.size()) % _buttons.size()].get_path()
		_buttons[i].focus_neighbor_bottom = _buttons[(i + 1) % _buttons.size()].get_path()

	# Bottom-center subtle Content Note button (clear of QUIT & bottom-right badge)
	var note_btn := Button.new()
	note_btn.text = "คำเตือนเนื้อหา (Content Note)"
	note_btn.anchor_left = 0.54
	note_btn.anchor_top = 0.915
	note_btn.anchor_right = 0.74
	note_btn.anchor_bottom = 0.972
	VioletUITheme.apply_button_styles(note_btn, Color(0.07, 0.05, 0.08, 0.72), VioletUITheme.COL_BORDER_DIM)
	note_btn.add_theme_font_size_override("font_size", 11)
	note_btn.pressed.connect(_show_content_note_modal)
	add_child(note_btn)

	_build_modals()
	_buttons[1].grab_focus() # Focus NEW GAME by default

	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_anim_time += delta
	if _red_window_glow != null:
		_red_window_glow.color.a = 0.22 + 0.14 * sin(_anim_time * 1.8)
	if _violet_lantern_glow != null:
		_violet_lantern_glow.color.a = 0.18 + 0.12 * sin(_anim_time * 2.4 + 1.0)
	if _bg_rect != null:
		var s := 1.006 + 0.006 * sin(_anim_time * 0.25)
		_bg_rect.scale = Vector2(s, s)
	for ind in _indicators:
		if ind != null and ind.visible:
			ind.offset_left = -18.0 + sin(_anim_time * 6.0) * 2.5


func _build_modals() -> void:
	_modal_dimmer = ColorRect.new()
	_modal_dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_dimmer.color = Color(0.02, 0.015, 0.03, 0.68)
	_modal_dimmer.visible = false
	add_child(_modal_dimmer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_dimmer.add_child(center)

	# 1. Load Game Modal
	_load_panel = PanelContainer.new()
	_load_panel.visible = false
	_load_panel.custom_minimum_size = Vector2(460, 220)
	_load_panel.add_theme_stylebox_override("panel", VioletUITheme.make_panel_style(VioletUITheme.COL_BG_DARK, VioletUITheme.COL_BORDER_BRASS, 2, 3, 10))
	center.add_child(_load_panel)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	_load_panel.add_child(lv)

	var lt := Label.new()
	lt.text = "โหลดเซฟ (Load Game / Checkpoint)"
	VioletUITheme.style_label(lt, 15, VioletUITheme.COL_TEXT_GOLD)
	lv.add_child(lt)

	_load_info_lbl = Label.new()
	_load_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_load_info_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VioletUITheme.style_label(_load_info_lbl, 12, VioletUITheme.COL_TEXT_MAIN)
	lv.add_child(_load_info_lbl)

	var l_row := HBoxContainer.new()
	l_row.add_theme_constant_override("separation", 8)
	lv.add_child(l_row)

	_load_go_btn = _make_modal_btn("โหลด Checkpoint", _on_continue)
	l_row.add_child(_load_go_btn)
	l_row.add_child(_make_modal_btn("ปิด", _close_modals))

	# 2. Settings Modal
	_settings_panel = PanelContainer.new()
	_settings_panel.visible = false
	_settings_panel.custom_minimum_size = Vector2(480, 280)
	_settings_panel.add_theme_stylebox_override("panel", VioletUITheme.make_panel_style(VioletUITheme.COL_BG_DARK, VioletUITheme.COL_BORDER_BRASS, 2, 3, 10))
	center.add_child(_settings_panel)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 10)
	_settings_panel.add_child(sv)

	var st := Label.new()
	st.text = "ตั้งค่า & การเข้าถึง (Settings)"
	VioletUITheme.style_label(st, 15, VioletUITheme.COL_TEXT_GOLD)
	sv.add_child(st)

	var text_row := HBoxContainer.new()
	text_row.add_theme_constant_override("separation", 8)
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
	op_row.add_theme_constant_override("separation", 8)
	sv.add_child(op_row)
	var ol := Label.new()
	ol.text = "ความทึบกล่องข้อความ:"
	ol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	VioletUITheme.style_label(ol, 12, VioletUITheme.COL_TEXT_MAIN)
	op_row.add_child(ol)
	op_row.add_child(_make_small_btn("75%", func() -> void: _set_opacity(0.75)))
	op_row.add_child(_make_small_btn("92%", func() -> void: _set_opacity(0.92)))
	op_row.add_child(_make_small_btn("100%", func() -> void: _set_opacity(1.0)))

	var motion_btn := CheckButton.new()
	motion_btn.text = "ลดแสงวูบ / ลดเอฟเฟกต์เคลื่อนไหว (Reduce Motion)"
	VioletUITheme.apply_button_styles(motion_btn)
	motion_btn.toggled.connect(func(on: bool) -> void:
		var gs := get_node_or_null("/root/GameState")
		if gs != null:
			gs.set_accessibility(float(gs.ui_text_scale), float(gs.ui_panel_opacity), on)
	)
	sv.add_child(motion_btn)

	sv.add_child(_make_modal_btn("บันทึกและปิด", _close_modals))

	# 3. Content Note Modal
	_content_note_panel = PanelContainer.new()
	_content_note_panel.visible = false
	_content_note_panel.custom_minimum_size = Vector2(520, 260)
	_content_note_panel.add_theme_stylebox_override("panel", VioletUITheme.make_panel_style(VioletUITheme.COL_BG_DARK, VioletUITheme.COL_BORDER_BRASS, 2, 3, 10))
	center.add_child(_content_note_panel)

	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 10)
	_content_note_panel.add_child(nv)

	var nt := Label.new()
	nt.text = "คำเตือนเนื้อหา (Content Note)"
	VioletUITheme.style_label(nt, 15, VioletUITheme.COL_TEXT_GOLD)
	nv.add_child(nt)

	var nb := Label.new()
	nb.text = "• เกมนี้มีการกล่าวถึงอุบัติเหตุทางรถไฟที่ทำให้เยาวชนเสียชีวิตและความสูญเสียในครอบครัว โดยไม่แสดงภาพความรุนแรง\n• ความเชื่อไทยดั้งเดิม (ทางสามแพร่ง สายสิญจน์ คติห้ามถ่ายรูป 3 คน) แยกจากคติดัดแปลงเพื่อการเล่าเรื่อง (พิธีตรึงวิญญาณด้วยน้ำยาเงินบนรูปถ่าย)"
	nb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VioletUITheme.style_label(nb, 12, VioletUITheme.COL_TEXT_MAIN)
	nv.add_child(nb)

	nv.add_child(_make_modal_btn("รับทราบ / ปิด", _close_modals))

	_build_new_game_screen()


func _build_new_game_screen() -> void:
	_new_game_panel = Control.new()
	_new_game_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_new_game_panel.visible = false
	add_child(_new_game_panel)

	var bg := TextureRect.new()
	bg.texture = NEW_GAME_BG_TEX
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_new_game_panel.add_child(bg)

	# Save Slot selector
	_ng_slot_lbl = _make_ng_value_lbl(0.525, 0.305, 0.850, 0.378, Color(0.95, 0.90, 0.98, 1.0))
	_make_ng_hitbox(0.525, 0.305, 0.880, 0.378, func() -> void:
		_ng_slot_idx = (_ng_slot_idx + 1) % 3
		_refresh_new_game_labels()
	)

	# Play Mode < >
	_ng_mode_lbl = _make_ng_value_lbl(0.595, 0.452, 0.808, 0.506, Color(0.96, 0.92, 0.84, 1.0))
	_make_ng_hitbox(0.556, 0.452, 0.592, 0.506, func() -> void:
		_ng_mode_idx = (_ng_mode_idx + 1) % 2
		_refresh_new_game_labels()
	)
	_make_ng_hitbox(0.812, 0.452, 0.848, 0.506, func() -> void:
		_ng_mode_idx = (_ng_mode_idx + 1) % 2
		_refresh_new_game_labels()
	)

	# 4 Accessibility rows (< and >)
	_ng_size_lbl = _make_ng_value_lbl(0.752, 0.658, 0.864, 0.696, Color(0.95, 0.91, 0.84, 1.0))
	_make_ng_hitbox(0.728, 0.658, 0.750, 0.696, func() -> void: _step_ng_size(-1))
	_make_ng_hitbox(0.866, 0.658, 0.888, 0.696, func() -> void: _step_ng_size(1))

	_ng_speed_lbl = _make_ng_value_lbl(0.752, 0.703, 0.864, 0.741, Color(0.95, 0.91, 0.84, 1.0))
	_make_ng_hitbox(0.728, 0.703, 0.750, 0.741, func() -> void: _step_ng_speed(-1))
	_make_ng_hitbox(0.866, 0.703, 0.888, 0.741, func() -> void: _step_ng_speed(1))

	_ng_opacity_lbl = _make_ng_value_lbl(0.752, 0.748, 0.864, 0.786, Color(0.95, 0.91, 0.84, 1.0))
	_make_ng_hitbox(0.728, 0.748, 0.750, 0.786, func() -> void: _step_ng_opacity(-1))
	_make_ng_hitbox(0.866, 0.748, 0.888, 0.786, func() -> void: _step_ng_opacity(1))

	_ng_flash_lbl = _make_ng_value_lbl(0.752, 0.793, 0.864, 0.831, Color(0.95, 0.91, 0.84, 1.0))
	_make_ng_hitbox(0.728, 0.793, 0.750, 0.831, func() -> void: _toggle_ng_flash())
	_make_ng_hitbox(0.866, 0.793, 0.888, 0.831, func() -> void: _toggle_ng_flash())

	# Bottom [ BACK / กลับ ] and [ เริ่มต้นการสืบสวน / BEGIN INVESTIGATION ]
	_make_ng_hitbox(0.105, 0.875, 0.490, 0.945, func() -> void:
		_new_game_panel.visible = false
	)
	_make_ng_hitbox(0.512, 0.875, 0.895, 0.945, _begin_investigation)
	_refresh_new_game_labels()


func _make_ng_value_lbl(l: float, t: float, r: float, b: float, col: Color) -> Label:
	var bg := ColorRect.new()
	bg.anchor_left = l
	bg.anchor_top = t
	bg.anchor_right = r
	bg.anchor_bottom = b
	bg.color = Color(0.16, 0.11, 0.16, 0.92)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_new_game_panel.add_child(bg)

	var lbl := Label.new()
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	VioletUITheme.style_label(lbl, 10, col)
	bg.add_child(lbl)
	return lbl


func _make_ng_hitbox(l: float, t: float, r: float, b: float, cb: Callable) -> Button:
	var btn := Button.new()
	btn.anchor_left = l
	btn.anchor_top = t
	btn.anchor_right = r
	btn.anchor_bottom = b
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("hover", VioletUITheme.make_panel_style(Color(0.85, 0.72, 0.95, 0.14), Color(0.92, 0.80, 1.0, 0.75), 1, 3, 0))
	btn.add_theme_stylebox_override("focus", VioletUITheme.make_panel_style(Color(0.85, 0.72, 0.95, 0.14), Color(0.92, 0.80, 1.0, 0.75), 1, 3, 0))
	btn.add_theme_stylebox_override("pressed", VioletUITheme.make_panel_style(Color(0.85, 0.72, 0.95, 0.28), Color(1.0, 0.92, 1.0, 0.95), 1, 3, 0))
	btn.pressed.connect(func() -> void:
		_play_sfx(SFX_CLICK)
		cb.call()
	)
	_new_game_panel.add_child(btn)
	return btn


func _step_ng_size(dir: int) -> void:
	_ng_size_idx = (_ng_size_idx + dir + 3) % 3
	var scales := [0.88, 1.0, 1.16]
	_set_text_scale(scales[_ng_size_idx])
	_refresh_new_game_labels()


func _step_ng_speed(dir: int) -> void:
	_ng_speed_idx = (_ng_speed_idx + dir + 3) % 3
	_refresh_new_game_labels()


func _step_ng_opacity(dir: int) -> void:
	_ng_opacity_idx = (_ng_opacity_idx + dir + 3) % 3
	var ops := [0.60, 0.80, 0.95]
	_set_opacity(ops[_ng_opacity_idx])
	_refresh_new_game_labels()


func _toggle_ng_flash() -> void:
	_ng_flash_off = not _ng_flash_off
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.set_accessibility(float(gs.ui_text_scale), float(gs.ui_panel_opacity), _ng_flash_off)
	_refresh_new_game_labels()


func _refresh_new_game_labels() -> void:
	if _ng_slot_lbl == null:
		return
	var gs := get_node_or_null("/root/GameState")
	var has_save: bool = gs != null and gs.has_method("has_checkpoint_save") and bool(gs.has_checkpoint_save())
	if _ng_slot_idx == 0 and has_save:
		_ng_slot_lbl.text = "Slot 1 - มีเซฟ Checkpoint (เริ่มใหม่จะเขียนทับ)"
	else:
		_ng_slot_lbl.text = "Slot %d - EMPTY / ว่าง (เริ่มเกมใหม่)" % (_ng_slot_idx + 1)

	var modes := ["มาตรฐาน / STANDARD", "เน้นเนื้อเรื่อง / STORY"]
	_ng_mode_lbl.text = modes[_ng_mode_idx]

	var sizes := ["เล็ก / SMALL", "ปานกลาง / MEDIUM", "ใหญ่ / LARGE"]
	_ng_size_lbl.text = sizes[_ng_size_idx]

	var speeds := ["30 ตัว/วินาที", "40 ตัว/วินาที", "60 ตัว/วินาที"]
	_ng_speed_lbl.text = speeds[_ng_speed_idx]

	var ops := ["ทึบ 60%", "ทึบ 80%", "ทึบ 95%"]
	_ng_opacity_lbl.text = ops[_ng_opacity_idx]

	_ng_flash_lbl.text = "เปิด / ON" if _ng_flash_off else "ปิด / OFF"


func _make_modal_btn(txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(150, 28)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	VioletUITheme.apply_button_styles(b)
	b.pressed.connect(cb)
	return b


func _make_small_btn(txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(54, 26)
	VioletUITheme.apply_button_styles(b)
	b.pressed.connect(cb)
	return b


func _refresh_save_state() -> void:
	var gs := get_node_or_null("/root/GameState")
	var has_save: bool = gs != null and gs.has_method("has_checkpoint_save") and bool(gs.has_checkpoint_save())
	if _continue_btn != null:
		_continue_btn.disabled = not has_save
	if _load_go_btn != null:
		_load_go_btn.disabled = not has_save
	if _load_info_lbl != null:
		if has_save:
			_load_info_lbl.text = "พบเซฟอัตโนมัติ: Checkpoint โต๊ะอาหารวันที่ 3 (พร้อมเล่นต่อช่วงชั่วโมงรอ → ไคลแมกซ์ A/B/C)"
		else:
			_load_info_lbl.text = "ยังไม่มีข้อมูลเซฟ (ระบบจะบันทึกอัตโนมัติเมื่อเล่นถึง Checkpoint โต๊ะอาหารวันที่ 3)"


func _on_new_game() -> void:
	_close_modals()
	if _new_game_panel != null:
		_new_game_panel.visible = true
	else:
		_begin_investigation()


func _begin_investigation() -> void:
	var router := get_node_or_null("/root/SceneRouter")
	if router != null:
		router.transition_to_scene(FIRST_SCENE, Vector2(520, 1016), true)
	else:
		get_tree().change_scene_to_file(FIRST_SCENE)


func _on_continue() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or not gs.has_method("load_checkpoint"):
		return
	var target: String = str(gs.load_checkpoint())
	if target.is_empty():
		var gui := get_node_or_null("/root/GlobalUi")
		if gui != null and gui.has_method("show_status_toast"):
			gui.show_status_toast("ยังไม่มีเซฟ Checkpoint")
		return
	var router := get_node_or_null("/root/SceneRouter")
	if router != null:
		router.transition_to_scene(target, Vector2(1620, 1340), true)


func _on_open_codex() -> void:
	var gui := get_node_or_null("/root/GlobalUi")
	if gui != null:
		var codex: Node = gui.get("codex_ui")
		if codex != null and codex.has_method("open"):
			codex.open()


func _show_load_modal() -> void:
	_refresh_save_state()
	_close_modals()
	_modal_dimmer.visible = true
	_load_panel.visible = true


func _show_settings_modal() -> void:
	_close_modals()
	_modal_dimmer.visible = true
	_settings_panel.visible = true


func _show_content_note_modal() -> void:
	_close_modals()
	_modal_dimmer.visible = true
	_content_note_panel.visible = true


func _close_modals() -> void:
	_modal_dimmer.visible = false
	_load_panel.visible = false
	_settings_panel.visible = false
	_content_note_panel.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if _new_game_panel != null and _new_game_panel.visible and event.is_action_pressed("ui_cancel"):
		_new_game_panel.visible = false
		get_viewport().set_input_as_handled()
		return
	if _modal_dimmer.visible and event.is_action_pressed("ui_cancel"):
		_close_modals()
		get_viewport().set_input_as_handled()


func _set_text_scale(val: float) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.set_accessibility(val, float(gs.ui_panel_opacity), bool(gs.reduce_motion))


func _set_opacity(val: float) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.set_accessibility(float(gs.ui_text_scale), val, bool(gs.reduce_motion))


func _on_quit() -> void:
	get_tree().quit()


func _play_sfx(stream: AudioStream) -> void:
	if _sfx_player != null and stream != null:
		_sfx_player.stream = stream
		_sfx_player.play()
