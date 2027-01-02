extends CanvasLayer

signal closed

const SFX_CLICK: AudioStream = preload("res://assets/audio/sfx/ui_advance.wav")
const SFX_TICK: AudioStream = preload("res://assets/audio/sfx/ui_prompt_tick.wav")
const SAVE_SETTINGS_PATH: String = "user://violet_hour_settings.json"

const COL_WOOD_OUTER: Color = Color(0.20, 0.14, 0.10, 0.98)
const COL_WOOD_INNER: Color = Color(0.15, 0.11, 0.08, 0.95)
const COL_WOOD_BTN: Color = Color(0.24, 0.18, 0.13, 0.96)
const COL_WOOD_PILL: Color = Color(0.11, 0.08, 0.06, 0.95)
const COL_VIOLET_ACTIVE: Color = Color(0.32, 0.20, 0.36, 0.98)
const COL_BRASS: Color = Color(0.78, 0.64, 0.42, 0.90)
const COL_BRASS_DIM: Color = Color(0.48, 0.38, 0.26, 0.70)
const COL_VIOLET_GLOW: Color = Color(0.84, 0.66, 0.96, 0.95)

var _is_open_state: bool = false
var _is_transitioning: bool = false
var _tween: Tween = null

var _dimmer: ColorRect
var _window_panel: PanelContainer
var _sfx_player: AudioStreamPlayer

# Live settings state
var master_vol: float = 70.0
var music_vol: float = 60.0
var sfx_vol: float = 75.0
var blip_vol: float = 50.0

var res_idx: int = 2
var mode_idx: int = 0
var fps_idx: int = 1 # 0: 30, 1: 60, 2: Uncapped (0)
var aspect_idx: int = 0 # 0: 16:9, 1: 16:10
var vsync_on: bool = true
var brightness: float = 50.0
var contrast: float = 60.0
var hue_idx: int = 0 # 0: Vintage Amber & Violet, 1: Classic Dusk, 2: High Contrast
var particle_idx: int = 2 # 0: Low, 1: Medium, 2: High
var bloom_on: bool = true
var pixel_perfect_on: bool = true

var text_size_idx: int = 1
var text_speed_idx: int = 1
var sub_opacity_idx: int = 0
var reduce_flash: bool = false
var dyslexia_font: bool = false
var audio_cues: bool = true

# UI references
var _audio_sliders: Array[HSlider] = []
var _audio_pct_lbls: Array[Label] = []
var _res_lbl: Label
var _mode_lbl: Label
var _vsync_btn: Button
var _bright_slider: HSlider
var _bright_lbl: Label
var _size_lbl: Label
var _speed_lbl: Label
var _opacity_lbl: Label
var _flash_lbl: Label
var _dyslexia_btn: Button
var _cues_btn: Button
var _tab_buttons: Array[Button] = []
var _tab_pages: Array[Control] = []
var _disp_mode_lbl: Label
var _disp_res_lbl: Label
var _disp_fps_lbl: Label
var _disp_vsync_btn: Button
var _disp_aspect_lbl: Label
var _disp_bright_slider: HSlider
var _disp_bright_lbl: Label
var _disp_contrast_slider: HSlider
var _disp_contrast_lbl: Label
var _disp_hue_lbl: Label
var _disp_part_lbl: Label
var _disp_bloom_btn: Button
var _disp_pixel_btn: Button


func _ready() -> void:
	layer = 48
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_settings()
	_build_ui()
	_refresh_labels()
	_apply_to_engine()
	_dimmer.visible = false
	_window_panel.visible = false


func _build_ui() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = &"SFX"
	_sfx_player.volume_db = -10.0
	_sfx_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_sfx_player)

	_dimmer = ColorRect.new()
	_dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dimmer.color = Color(0.02, 0.015, 0.03, 0.70)
	_dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dimmer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dimmer.add_child(center)

	# Outer Wooden-Brass Frame (fits 800x450 cleanly)
	_window_panel = PanelContainer.new()
	_window_panel.custom_minimum_size = Vector2(736, 404)
	_window_panel.pivot_offset = Vector2(368, 202)
	_window_panel.add_theme_stylebox_override("panel", _box(COL_WOOD_OUTER, COL_BRASS, 2, 5, 12))
	center.add_child(_window_panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 6)
	_window_panel.add_child(root_vbox)

	# Header Plaque
	var header_box := PanelContainer.new()
	header_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	header_box.add_theme_stylebox_override("panel", _box(COL_WOOD_BTN, COL_BRASS, 1, 4, 2))
	root_vbox.add_child(header_box)

	var title_lbl := Label.new()
	title_lbl.text = "  SETTINGS / ตั้งค่า  "
	VioletUITheme.style_label(title_lbl, 15, VioletUITheme.COL_TEXT_GOLD)
	header_box.add_child(title_lbl)

	# Top Decorative Category Tabs
	var tabs_hbox := HBoxContainer.new()
	tabs_hbox.add_theme_constant_override("separation", 6)
	root_vbox.add_child(tabs_hbox)

	var tab_defs := ["AUDIO / เสียง", "DISPLAY / การแสดงผล", "CONTROLS / ปุ่มควบคุม", "ACCESSIBILITY / การเข้าถึง"]
	for i in range(tab_defs.size()):
		var tb := Button.new()
		tb.text = tab_defs[i]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 24)
		_style_btn(tb, false)
		var page_idx := 1 if i == 1 else 0
		tb.pressed.connect(func() -> void:
			_play_sfx(SFX_TICK)
			_select_tab(i, page_idx)
		)
		tabs_hbox.add_child(tb)
		_tab_buttons.append(tb)

	# Page 0: Main Audio + Display Quick + Accessibility + Controls
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 8)
	root_vbox.add_child(cols)
	_tab_pages.append(cols)

	# LEFT COLUMN (AUDIO + DISPLAY)
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 6)
	cols.add_child(left_col)

	# 1. AUDIO Card
	var audio_card := _make_section_card(left_col, "AUDIO / เสียง")
	var audio_names := [
		"Master Volume / เสียงหลัก:",
		"Music Volume / ดนตรี:",
		"SFX Volume / เอฟเฟกต์:",
		"Voice Blips / เสียงบลิป:"
	]
	var audio_vals := [master_vol, music_vol, sfx_vol, blip_vol]
	for i in range(4):
		var row := _make_row(audio_card, audio_names[i])
		var sl := _make_styled_slider(audio_vals[i], func(v: float) -> void:
			match i:
				0: master_vol = v
				1: music_vol = v
				2: sfx_vol = v
				3: blip_vol = v
			_refresh_labels()
			_apply_audio_only()
		)
		row.add_child(sl)
		_audio_sliders.append(sl)

		var pct := Label.new()
		pct.custom_minimum_size = Vector2(36, 0)
		pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		VioletUITheme.style_label(pct, 11, VioletUITheme.COL_TEXT_MAIN)
		row.add_child(pct)
		_audio_pct_lbls.append(pct)

	# 2. DISPLAY Card
	var disp_card := _make_section_card(left_col, "DISPLAY / ภาพ")
	var res_row := _make_row(disp_card, "Resolution / ความละเอียด:")
	_res_lbl = _make_selector(res_row, func() -> void: _step_res(-1), func() -> void: _step_res(1))

	var mode_row := _make_row(disp_card, "Display Mode / โหมดหน้าจอ:")
	_mode_lbl = _make_selector(mode_row, func() -> void: _step_mode(-1), func() -> void: _step_mode(1))

	var vs_row := _make_row(disp_card, "V-Sync / ล็อคเฟรมเรต:")
	_vsync_btn = _make_check_btn(func() -> void:
		vsync_on = not vsync_on
		_refresh_labels()
	)
	vs_row.add_child(_vsync_btn)

	var br_row := _make_row(disp_card, "Brightness / แสงสว่าง:")
	_bright_slider = _make_styled_slider(brightness, func(v: float) -> void:
		brightness = v
		_refresh_labels()
	)
	br_row.add_child(_bright_slider)
	_bright_lbl = Label.new()
	_bright_lbl.custom_minimum_size = Vector2(36, 0)
	_bright_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	VioletUITheme.style_label(_bright_lbl, 11, VioletUITheme.COL_TEXT_MAIN)
	br_row.add_child(_bright_lbl)

	# RIGHT COLUMN (ACCESSIBILITY + CONTROLS PREVIEW)
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 6)
	cols.add_child(right_col)

	# 3. ACCESSIBILITY Card
	var acc_card := _make_section_card(right_col, "ACCESSIBILITY / การเข้าถึง")
	var sz_row := _make_row(acc_card, "Text Size / ขนาดตัวหนังสือ:")
	_size_lbl = _make_selector(sz_row, func() -> void: _step_size(-1), func() -> void: _step_size(1))

	var sp_row := _make_row(acc_card, "Text Speed / ความเร็วซับ:")
	_speed_lbl = _make_selector(sp_row, func() -> void: _step_speed(-1), func() -> void: _step_speed(1))

	var op_row := _make_row(acc_card, "Subtitle Box / พื้นหลังซับ:")
	_opacity_lbl = _make_selector(op_row, func() -> void: _step_opacity(-1), func() -> void: _step_opacity(1))

	var fl_row := _make_row(acc_card, "Reduce Flash / ลดแสงวูบวาบ:")
	_flash_lbl = _make_selector(fl_row, func() -> void:
		reduce_flash = not reduce_flash
		_refresh_labels()
	, func() -> void:
		reduce_flash = not reduce_flash
		_refresh_labels()
	)

	var dy_row := _make_row(acc_card, "Dyslexia Font / ฟอนต์อ่านง่าย:")
	_dyslexia_btn = _make_check_btn(func() -> void:
		dyslexia_font = not dyslexia_font
		_refresh_labels()
	)
	dy_row.add_child(_dyslexia_btn)

	var cue_row := _make_row(acc_card, "Audio Cues / สัญลักษณ์เสียง:")
	_cues_btn = _make_check_btn(func() -> void:
		audio_cues = not audio_cues
		_refresh_labels()
	)
	cue_row.add_child(_cues_btn)

	# 4. CONTROLS PREVIEW Card
	var ctrl_card := _make_section_card(right_col, "CONTROLS PREVIEW / การควบคุม")
	var ctrl_grid := GridContainer.new()
	ctrl_grid.columns = 2
	ctrl_grid.add_theme_constant_override("h_separation", 12)
	ctrl_grid.add_theme_constant_override("v_separation", 3)
	ctrl_card.add_child(ctrl_grid)

	for pair in [
		["Move / เดิน:", "A / D"], ["Inventory / กระเป๋า:", "TAB"],
		["Interact / สำรวจ:", "E"], ["Codex / สมุดบันทึก:", "J"],
		["Camera / ยกกล้อง:", "Q"], ["Flashlight / ไฟฉาย:", "F"],
	]:
		var pr := HBoxContainer.new()
		pr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var kl := Label.new()
		kl.text = pair[0]
		kl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		VioletUITheme.style_label(kl, 10, VioletUITheme.COL_TEXT_MUTED)
		pr.add_child(kl)

		var badge := PanelContainer.new()
		badge.add_theme_stylebox_override("panel", _box(COL_WOOD_PILL, COL_BRASS_DIM, 1, 2, 0))
		var bl := Label.new()
		bl.text = " " + pair[1] + " "
		VioletUITheme.style_label(bl, 10, VioletUITheme.COL_TEXT_GOLD)
		badge.add_child(bl)
		pr.add_child(badge)
		ctrl_grid.add_child(pr)

	# Page 1: Full Dedicated DISPLAY / การแสดงผล Tab
	var disp_page := VBoxContainer.new()
	disp_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	disp_page.add_theme_constant_override("separation", 6)
	disp_page.visible = false
	root_vbox.add_child(disp_page)
	_tab_pages.append(disp_page)

	var disp_cols := HBoxContainer.new()
	disp_cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	disp_cols.add_theme_constant_override("separation", 8)
	disp_page.add_child(disp_cols)

	var d_left := _make_section_card(disp_cols, "Screen & Resolution / โหมดจอและความละเอียด")
	d_left.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_disp_mode_lbl = _make_selector(_make_row(d_left, "Window Mode / โหมดแสดงผล:"), func() -> void: _step_mode(-1), func() -> void: _step_mode(1))
	_disp_res_lbl = _make_selector(_make_row(d_left, "Screen Resolution / ความละเอียด:"), func() -> void: _step_res(-1), func() -> void: _step_res(1))
	_disp_fps_lbl = _make_selector(_make_row(d_left, "Frame Rate Limit / ล็อคเฟรมเรต:"), func() -> void: _step_fps(-1), func() -> void: _step_fps(1))
	var dvs_row := _make_row(d_left, "V-Sync / ล็อคความถี่หน้าจอ:")
	_disp_vsync_btn = _make_check_btn(func() -> void:
		vsync_on = not vsync_on
		_refresh_labels()
	)
	dvs_row.add_child(_disp_vsync_btn)
	_disp_aspect_lbl = _make_selector(_make_row(d_left, "Aspect Ratio / อัตราส่วนหน้าจอ:"), func() -> void: _step_aspect(-1), func() -> void: _step_aspect(1))

	var d_right := _make_section_card(disp_cols, "Graphics & Lighting / กราฟิกและแสงสี")
	d_right.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var dbr_row := _make_row(d_right, "Brightness / ความสว่าง (Gamma):")
	_disp_bright_slider = _make_styled_slider(brightness, func(v: float) -> void:
		brightness = v
		if _bright_slider != null:
			_bright_slider.value = v
		_refresh_labels()
	)
	dbr_row.add_child(_disp_bright_slider)
	_disp_bright_lbl = Label.new()
	_disp_bright_lbl.custom_minimum_size = Vector2(36, 0)
	_disp_bright_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	VioletUITheme.style_label(_disp_bright_lbl, 11, VioletUITheme.COL_TEXT_MAIN)
	dbr_row.add_child(_disp_bright_lbl)

	var dco_row := _make_row(d_right, "Contrast / ความต่างแสง:")
	_disp_contrast_slider = _make_styled_slider(contrast, func(v: float) -> void:
		contrast = v
		_refresh_labels()
	)
	dco_row.add_child(_disp_contrast_slider)
	_disp_contrast_lbl = Label.new()
	_disp_contrast_lbl.custom_minimum_size = Vector2(36, 0)
	_disp_contrast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	VioletUITheme.style_label(_disp_contrast_lbl, 11, VioletUITheme.COL_TEXT_MAIN)
	dco_row.add_child(_disp_contrast_lbl)

	_disp_hue_lbl = _make_selector(_make_row(d_right, "Twilight Hue / เฉดสีโพล้เพล้:"), func() -> void: _step_hue(-1), func() -> void: _step_hue(1))
	_disp_part_lbl = _make_selector(_make_row(d_right, "Particles / หมอกและละออง:"), func() -> void: _step_particles(-1), func() -> void: _step_particles(1))

	var dbl_row := _make_row(d_right, "Light Bloom / แสงเรืองรอง:")
	_disp_bloom_btn = _make_check_btn(func() -> void:
		bloom_on = not bloom_on
		_refresh_labels()
	)
	dbl_row.add_child(_disp_bloom_btn)

	var dpx_row := _make_row(d_right, "Pixel Perfect / พิกเซลแท้ 800x450:")
	_disp_pixel_btn = _make_check_btn(func() -> void:
		pixel_perfect_on = not pixel_perfect_on
		_refresh_labels()
	)
	dpx_row.add_child(_disp_pixel_btn)

	var disp_note := Label.new()
	disp_note.text = "• ปรับแต่งความคมชัดและแสงเพื่อความลึกซึ้งในการสืบสวนยามโพล้เพล้ (The Violet Hour)"
	VioletUITheme.style_label(disp_note, 11, VioletUITheme.COL_TEXT_MUTED)
	disp_page.add_child(disp_note)

	_select_tab(0, 0)

	# Bottom 3 Action Buttons
	var bot_row := HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 12)
	root_vbox.add_child(bot_row)

	var reset_btn := Button.new()
	reset_btn.text = "RESET TO DEFAULT / ค่าเริ่มต้น"
	reset_btn.custom_minimum_size = Vector2(200, 28)
	_style_btn(reset_btn, false)
	reset_btn.pressed.connect(func() -> void:
		_play_sfx(SFX_CLICK)
		_on_reset_defaults()
	)
	bot_row.add_child(reset_btn)

	var sp1 := Control.new()
	sp1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_row.add_child(sp1)

	var apply_btn := Button.new()
	apply_btn.text = "APPLY / บันทึกตั้งค่า"
	apply_btn.custom_minimum_size = Vector2(180, 28)
	_style_btn(apply_btn, true)
	apply_btn.pressed.connect(func() -> void:
		_play_sfx(SFX_CLICK)
		_on_apply()
	)
	bot_row.add_child(apply_btn)

	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_row.add_child(sp2)

	var back_btn := Button.new()
	back_btn.text = "BACK / กลับ"
	back_btn.custom_minimum_size = Vector2(120, 28)
	_style_btn(back_btn, false)
	back_btn.pressed.connect(func() -> void:
		_play_sfx(SFX_CLICK)
		close()
	)
	bot_row.add_child(back_btn)


func _box(bg: Color, border: Color, bw: int = 1, rad: int = 3, shad: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	sb.shadow_color = Color(0.02, 0.01, 0.02, 0.55)
	sb.shadow_size = shad
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	return sb


func _style_btn(btn: Button, accent: bool) -> void:
	var norm_bg := COL_VIOLET_ACTIVE if accent else COL_WOOD_BTN
	var norm_bd := COL_VIOLET_GLOW if accent else COL_BRASS_DIM
	btn.add_theme_stylebox_override("normal", _box(norm_bg, norm_bd, 1, 3, 2))
	btn.add_theme_stylebox_override("hover", _box(COL_VIOLET_ACTIVE, COL_VIOLET_GLOW, 2, 3, 3))
	btn.add_theme_stylebox_override("focus", _box(COL_VIOLET_ACTIVE, COL_VIOLET_GLOW, 2, 3, 3))
	btn.add_theme_stylebox_override("pressed", _box(Color(0.42, 0.28, 0.46, 1.0), COL_VIOLET_GLOW, 2, 3, 1))
	btn.add_theme_font_override("font", VioletUITheme.THAI_FONT)
	btn.add_theme_font_size_override("font_size", 11)
	btn.add_theme_color_override("font_color", VioletUITheme.COL_TEXT_MAIN)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.86, 1.0))
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _select_tab(tab_idx: int, page_idx: int) -> void:
	for i in range(_tab_buttons.size()):
		_style_btn(_tab_buttons[i], i == tab_idx)
	for j in range(_tab_pages.size()):
		_tab_pages[j].visible = (j == page_idx)


func _highlight_tab(active_btn: Button) -> void:
	for b in _tab_buttons:
		_style_btn(b, b == active_btn)


func _make_section_card(parent: Control, title_text: String) -> VBoxContainer:
	var card := PanelContainer.new()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _box(COL_WOOD_INNER, COL_BRASS_DIM, 1, 3, 2))
	parent.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	card.add_child(vbox)

	var hdr := Label.new()
	hdr.text = title_text
	VioletUITheme.style_label(hdr, 12, VioletUITheme.COL_TEXT_GOLD)
	vbox.add_child(hdr)
	return vbox


func _make_row(parent: Control, label_text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	VioletUITheme.style_label(lbl, 11, VioletUITheme.COL_TEXT_MAIN)
	row.add_child(lbl)
	return row


func _make_styled_slider(val: float, cb: Callable) -> HSlider:
	var sl := HSlider.new()
	sl.custom_minimum_size = Vector2(110, 16)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.min_value = 0.0
	sl.max_value = 100.0
	sl.step = 5.0
	sl.value = val
	sl.add_theme_stylebox_override("slider", _box(COL_WOOD_PILL, COL_BRASS_DIM, 1, 2, 0))
	sl.add_theme_stylebox_override("grabber_area", _box(Color(0.68, 0.52, 0.30, 0.9), COL_BRASS, 1, 2, 0))
	sl.value_changed.connect(cb)
	return sl


func _make_selector(row: HBoxContainer, on_prev: Callable, on_next: Callable) -> Label:
	var prev_btn := Button.new()
	prev_btn.text = "<"
	prev_btn.custom_minimum_size = Vector2(22, 20)
	_style_btn(prev_btn, false)
	prev_btn.pressed.connect(func() -> void:
		_play_sfx(SFX_TICK)
		on_prev.call()
	)
	row.add_child(prev_btn)

	var pill := PanelContainer.new()
	pill.custom_minimum_size = Vector2(118, 20)
	pill.add_theme_stylebox_override("panel", _box(COL_WOOD_PILL, COL_BRASS_DIM, 1, 2, 0))
	row.add_child(pill)

	var val_lbl := Label.new()
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	VioletUITheme.style_label(val_lbl, 10, VioletUITheme.COL_TEXT_MAIN)
	pill.add_child(val_lbl)

	var next_btn := Button.new()
	next_btn.text = ">"
	next_btn.custom_minimum_size = Vector2(22, 20)
	_style_btn(next_btn, false)
	next_btn.pressed.connect(func() -> void:
		_play_sfx(SFX_TICK)
		on_next.call()
	)
	row.add_child(next_btn)

	return val_lbl


func _make_check_btn(cb: Callable) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(72, 20)
	_style_btn(btn, false)
	btn.pressed.connect(func() -> void:
		_play_sfx(SFX_TICK)
		cb.call()
	)
	return btn


func _step_res(d: int) -> void:
	res_idx = (res_idx + d + 3) % 3
	_refresh_labels()


func _step_mode(d: int) -> void:
	mode_idx = (mode_idx + d + 3) % 3
	_refresh_labels()


func _step_size(d: int) -> void:
	text_size_idx = (text_size_idx + d + 3) % 3
	_refresh_labels()


func _step_speed(d: int) -> void:
	text_speed_idx = (text_speed_idx + d + 3) % 3
	_refresh_labels()


func _step_opacity(d: int) -> void:
	sub_opacity_idx = (sub_opacity_idx + d + 3) % 3
	_refresh_labels()


func _step_fps(d: int) -> void:
	fps_idx = (fps_idx + d + 3) % 3
	_refresh_labels()


func _step_aspect(d: int) -> void:
	aspect_idx = (aspect_idx + d + 2) % 2
	_refresh_labels()


func _step_hue(d: int) -> void:
	hue_idx = (hue_idx + d + 3) % 3
	_refresh_labels()


func _step_particles(d: int) -> void:
	particle_idx = (particle_idx + d + 3) % 3
	_refresh_labels()


func _refresh_labels() -> void:
	var a_vals := [master_vol, music_vol, sfx_vol, blip_vol]
	for i in range(4):
		if i < _audio_pct_lbls.size():
			_audio_pct_lbls[i].text = "%d%%" % int(round(a_vals[i]))

	var res_names := ["1280 × 720", "1600 × 900", "1920 × 1080"]
	if _res_lbl != null:
		_res_lbl.text = res_names[res_idx]

	var mode_names := ["FULLSCREEN", "WINDOWED", "BORDERLESS"]
	if _mode_lbl != null:
		_mode_lbl.text = mode_names[mode_idx]

	if _vsync_btn != null:
		_vsync_btn.text = "[✓] ON" if vsync_on else "[ ] OFF"
	if _bright_lbl != null:
		_bright_lbl.text = "%d%%" % int(round(brightness))

	var size_names := ["SMALL / เล็ก", "MEDIUM / กลาง", "LARGE / ใหญ่"]
	if _size_lbl != null:
		_size_lbl.text = size_names[text_size_idx]

	var speed_names := ["30 / วิ", "40 / วิ", "60 / วิ"]
	if _speed_lbl != null:
		_speed_lbl.text = speed_names[text_speed_idx]

	var op_names := ["60% โปร่ง", "80% ปานกลาง", "95% ทึบ"]
	if _opacity_lbl != null:
		_opacity_lbl.text = op_names[sub_opacity_idx]

	if _flash_lbl != null:
		_flash_lbl.text = "ON / เปิด" if reduce_flash else "OFF / ปิด"
	if _dyslexia_btn != null:
		_dyslexia_btn.text = "[✓] ON" if dyslexia_font else "[ ] OFF"
	if _cues_btn != null:
		_cues_btn.text = "[✓] ON" if audio_cues else "[ ] OFF"

	if _disp_res_lbl != null:
		_disp_res_lbl.text = res_names[res_idx]
	if _disp_mode_lbl != null:
		_disp_mode_lbl.text = mode_names[mode_idx]
	if _disp_fps_lbl != null:
		_disp_fps_lbl.text = ["30 FPS", "60 FPS", "Uncapped"][fps_idx]
	if _disp_vsync_btn != null:
		_disp_vsync_btn.text = "[✓] ON" if vsync_on else "[ ] OFF"
	if _disp_aspect_lbl != null:
		_disp_aspect_lbl.text = ["16:9 (ดั้งเดิม)", "16:10"][aspect_idx]
	if _disp_bright_lbl != null:
		_disp_bright_lbl.text = "%d%%" % int(round(brightness))
	if _disp_contrast_lbl != null:
		_disp_contrast_lbl.text = "%d%%" % int(round(contrast))
	if _disp_hue_lbl != null:
		_disp_hue_lbl.text = ["AMBER & VIOLET", "CLASSIC DUSK", "HIGH CONTRAST"][hue_idx]
	if _disp_part_lbl != null:
		_disp_part_lbl.text = ["LOW / ต่ำ", "MEDIUM / กลาง", "HIGH / สูง"][particle_idx]
	if _disp_bloom_btn != null:
		_disp_bloom_btn.text = "[✓] ON" if bloom_on else "[ ] OFF"
	if _disp_pixel_btn != null:
		_disp_pixel_btn.text = "[✓] ON" if pixel_perfect_on else "[ ] OFF"


func _apply_audio_only() -> void:
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_volume_db(master_idx, linear_to_db(maxf(0.001, master_vol / 100.0)))
	var sfx_idx := AudioServer.get_bus_index("SFX")
	if sfx_idx >= 0:
		AudioServer.set_bus_volume_db(sfx_idx, linear_to_db(maxf(0.001, sfx_vol / 100.0)))


func _apply_to_engine() -> void:
	_apply_audio_only()
	match mode_idx:
		0: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		1:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var sizes := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]
			DisplayServer.window_set_size(sizes[res_idx])
		2: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)

	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync_on else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = [30, 60, 0][fps_idx]

	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("set_accessibility"):
		var scales := [0.88, 1.0, 1.16]
		var ops := [0.60, 0.80, 0.95]
		gs.set_accessibility(scales[text_size_idx], ops[sub_opacity_idx], reduce_flash)


func _on_reset_defaults() -> void:
	master_vol = 70.0
	music_vol = 60.0
	sfx_vol = 75.0
	blip_vol = 50.0
	res_idx = 2
	mode_idx = 0
	fps_idx = 1
	aspect_idx = 0
	vsync_on = true
	brightness = 50.0
	contrast = 60.0
	hue_idx = 0
	particle_idx = 2
	bloom_on = true
	pixel_perfect_on = true
	text_size_idx = 1
	text_speed_idx = 1
	sub_opacity_idx = 0
	reduce_flash = false
	dyslexia_font = false
	audio_cues = true

	var a_vals := [master_vol, music_vol, sfx_vol, blip_vol]
	for i in range(mini(4, _audio_sliders.size())):
		_audio_sliders[i].value = a_vals[i]
	if _bright_slider != null:
		_bright_slider.value = brightness
	if _disp_bright_slider != null:
		_disp_bright_slider.value = brightness
	if _disp_contrast_slider != null:
		_disp_contrast_slider.value = contrast
	_refresh_labels()
	_apply_to_engine()


func _on_apply() -> void:
	_apply_to_engine()
	_save_settings()
	var gui := get_node_or_null("/root/GlobalUi")
	if gui != null and gui.has_method("show_status_toast"):
		gui.show_status_toast("บันทึกการตั้งค่าเรียบร้อยแล้ว")


func _save_settings() -> void:
	var data := {
		"master_vol": master_vol, "music_vol": music_vol, "sfx_vol": sfx_vol, "blip_vol": blip_vol,
		"res_idx": res_idx, "mode_idx": mode_idx, "fps_idx": fps_idx, "aspect_idx": aspect_idx,
		"vsync_on": vsync_on, "brightness": brightness, "contrast": contrast,
		"hue_idx": hue_idx, "particle_idx": particle_idx, "bloom_on": bloom_on, "pixel_perfect_on": pixel_perfect_on,
		"text_size_idx": text_size_idx, "text_speed_idx": text_speed_idx, "sub_opacity_idx": sub_opacity_idx,
		"reduce_flash": reduce_flash, "dyslexia_font": dyslexia_font, "audio_cues": audio_cues,
	}
	var f := FileAccess.open(SAVE_SETTINGS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()


func _load_settings() -> void:
	if not FileAccess.file_exists(SAVE_SETTINGS_PATH):
		return
	var f := FileAccess.open(SAVE_SETTINGS_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed as Dictionary
	master_vol = float(d.get("master_vol", 70.0))
	music_vol = float(d.get("music_vol", 60.0))
	sfx_vol = float(d.get("sfx_vol", 75.0))
	blip_vol = float(d.get("blip_vol", 50.0))
	res_idx = int(d.get("res_idx", 2))
	mode_idx = int(d.get("mode_idx", 0))
	fps_idx = int(d.get("fps_idx", 1))
	aspect_idx = int(d.get("aspect_idx", 0))
	vsync_on = bool(d.get("vsync_on", true))
	brightness = float(d.get("brightness", 50.0))
	contrast = float(d.get("contrast", 60.0))
	hue_idx = int(d.get("hue_idx", 0))
	particle_idx = int(d.get("particle_idx", 2))
	bloom_on = bool(d.get("bloom_on", true))
	pixel_perfect_on = bool(d.get("pixel_perfect_on", true))
	text_size_idx = int(d.get("text_size_idx", 1))
	text_speed_idx = int(d.get("text_speed_idx", 1))
	sub_opacity_idx = int(d.get("sub_opacity_idx", 0))
	reduce_flash = bool(d.get("reduce_flash", false))
	dyslexia_font = bool(d.get("dyslexia_font", false))
	audio_cues = bool(d.get("audio_cues", true))


func open() -> void:
	if _is_transitioning or _is_open_state:
		return
	_is_open_state = true
	_refresh_labels()
	_animate(true)


func close() -> void:
	if _is_transitioning or not _is_open_state:
		return
	_is_open_state = false
	_animate(false)


func is_open() -> bool:
	return _is_open_state


func _animate(opening: bool) -> void:
	_is_transitioning = true
	if _tween != null and _tween.is_valid():
		_tween.kill()
	var gs := get_node_or_null("/root/GameState")
	var dur := VioletUITheme.get_anim_duration(0.18, gs)

	if opening:
		_dimmer.visible = true
		_window_panel.visible = true
		_dimmer.modulate.a = 0.0
		_window_panel.modulate.a = 0.0
		_window_panel.scale = Vector2(0.90, 0.90)

		_tween = create_tween().set_parallel(true)
		_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_tween.tween_property(_dimmer, "modulate:a", 1.0, dur)
		_tween.tween_property(_window_panel, "modulate:a", 1.0, dur)
		_tween.tween_property(_window_panel, "scale", Vector2.ONE, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await _tween.finished
		_is_transitioning = false
	else:
		_tween = create_tween().set_parallel(true)
		_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_tween.tween_property(_dimmer, "modulate:a", 0.0, dur)
		_tween.tween_property(_window_panel, "modulate:a", 0.0, dur)
		_tween.tween_property(_window_panel, "scale", Vector2(0.92, 0.92), dur)
		await _tween.finished
		_dimmer.visible = false
		_window_panel.visible = false
		_window_panel.scale = Vector2.ONE
		_is_transitioning = false
		closed.emit()


func _play_sfx(stream: AudioStream) -> void:
	if _sfx_player != null and stream != null:
		_sfx_player.stream = stream
		_sfx_player.play()
