extends CanvasLayer

signal closed

const SETTINGS_BG_TEX: Texture2D = preload("res://assets/ui/settings_screen_clean.jpg")
const SFX_CLICK: AudioStream = preload("res://assets/audio/sfx/ui_advance.wav")
const SFX_TICK: AudioStream = preload("res://assets/audio/sfx/ui_prompt_tick.wav")
const SAVE_SETTINGS_PATH: String = "user://violet_hour_settings.json"

var _is_open_state: bool = false
var _is_transitioning: bool = false
var _tween: Tween = null

var _dimmer: ColorRect
var _root_panel: Control
var _sfx_player: AudioStreamPlayer

# Live settings state
var master_vol: float = 70.0
var music_vol: float = 60.0
var sfx_vol: float = 75.0
var blip_vol: float = 50.0

var res_idx: int = 2 # 0: 1280x720, 1: 1600x900, 2: 1920x1080
var mode_idx: int = 0 # 0: Fullscreen, 1: Windowed, 2: Borderless
var vsync_on: bool = true
var brightness: float = 50.0

var text_size_idx: int = 1 # 0: S, 1: M, 2: L
var text_speed_idx: int = 1 # 0: 30, 1: 40, 2: 60
var sub_opacity_idx: int = 0 # 0: 60%, 1: 80%, 2: 95%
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


func _ready() -> void:
	layer = 48
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_settings()
	_build_ui()
	_refresh_labels()
	_apply_to_engine()
	_dimmer.visible = false
	_root_panel.visible = false


func _build_ui() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = &"SFX"
	_sfx_player.volume_db = -10.0
	_sfx_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_sfx_player)

	_dimmer = ColorRect.new()
	_dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dimmer.color = Color(0.02, 0.015, 0.03, 0.65)
	_dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dimmer)

	_root_panel = Control.new()
	_root_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_panel.pivot_offset = Vector2(400.0, 225.0)
	_dimmer.add_child(_root_panel)

	var bg := TextureRect.new()
	bg.texture = SETTINGS_BG_TEX
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_panel.add_child(bg)

	# 1. AUDIO: 4 Sliders + % Labels
	var audio_vals := [master_vol, music_vol, sfx_vol, blip_vol]
	for i in range(4):
		var y_top := 0.298 + i * 0.044
		var y_bot := y_top + 0.036
		var sl := _make_slider(0.324, y_top, 0.442, y_bot, audio_vals[i], func(v: float) -> void:
			match i:
				0: master_vol = v
				1: music_vol = v
				2: sfx_vol = v
				3: blip_vol = v
			_refresh_labels()
			_apply_audio_only()
		)
		_audio_sliders.append(sl)
		var pct := _make_val_label(0.446, y_top, 0.486, y_bot, 10)
		_audio_pct_lbls.append(pct)

	# 2. DISPLAY
	_res_lbl = _make_val_label(0.330, 0.561, 0.464, 0.598, 10)
	_make_hitbox(0.310, 0.561, 0.328, 0.598, func() -> void: _step_res(-1))
	_make_hitbox(0.466, 0.561, 0.484, 0.598, func() -> void: _step_res(1))

	_mode_lbl = _make_val_label(0.330, 0.605, 0.464, 0.642, 9)
	_make_hitbox(0.310, 0.605, 0.328, 0.642, func() -> void: _step_mode(-1))
	_make_hitbox(0.466, 0.605, 0.484, 0.642, func() -> void: _step_mode(1))

	_vsync_btn = _make_toggle_btn(0.310, 0.649, 0.390, 0.686, func() -> void:
		vsync_on = not vsync_on
		_refresh_labels()
	)

	_bright_slider = _make_slider(0.324, 0.693, 0.442, 0.730, brightness, func(v: float) -> void:
		brightness = v
		_refresh_labels()
	)
	_bright_lbl = _make_val_label(0.446, 0.693, 0.486, 0.730, 10)

	# 3. ACCESSIBILITY
	_size_lbl = _make_val_label(0.700, 0.298, 0.834, 0.334, 9)
	_make_hitbox(0.680, 0.298, 0.698, 0.334, func() -> void: _step_size(-1))
	_make_hitbox(0.836, 0.298, 0.854, 0.334, func() -> void: _step_size(1))

	_speed_lbl = _make_val_label(0.700, 0.342, 0.834, 0.378, 9)
	_make_hitbox(0.680, 0.342, 0.698, 0.378, func() -> void: _step_speed(-1))
	_make_hitbox(0.836, 0.342, 0.854, 0.378, func() -> void: _step_speed(1))

	_opacity_lbl = _make_val_label(0.700, 0.386, 0.834, 0.422, 9)
	_make_hitbox(0.680, 0.386, 0.698, 0.422, func() -> void: _step_opacity(-1))
	_make_hitbox(0.836, 0.386, 0.854, 0.422, func() -> void: _step_opacity(1))

	_flash_lbl = _make_val_label(0.700, 0.430, 0.834, 0.466, 9)
	_make_hitbox(0.680, 0.430, 0.698, 0.466, func() -> void:
		reduce_flash = not reduce_flash
		_refresh_labels()
	)
	_make_hitbox(0.836, 0.430, 0.854, 0.466, func() -> void:
		reduce_flash = not reduce_flash
		_refresh_labels()
	)

	_dyslexia_btn = _make_toggle_btn(0.680, 0.474, 0.770, 0.510, func() -> void:
		dyslexia_font = not dyslexia_font
		_refresh_labels()
	)
	_cues_btn = _make_toggle_btn(0.680, 0.518, 0.770, 0.554, func() -> void:
		audio_cues = not audio_cues
		_refresh_labels()
	)

	# 4. Bottom 3 Buttons: RESET TO DEFAULT / APPLY / BACK
	_make_hitbox(0.152, 0.830, 0.348, 0.890, _on_reset_defaults)
	_make_hitbox(0.424, 0.830, 0.576, 0.890, _on_apply)
	_make_hitbox(0.728, 0.830, 0.848, 0.890, close)


func _make_slider(l: float, t: float, r: float, b: float, val: float, cb: Callable) -> HSlider:
	var sl := HSlider.new()
	sl.anchor_left = l
	sl.anchor_top = t
	sl.anchor_right = r
	sl.anchor_bottom = b
	sl.min_value = 0.0
	sl.max_value = 100.0
	sl.step = 5.0
	sl.value = val
	sl.value_changed.connect(cb)
	_root_panel.add_child(sl)
	return sl


func _make_val_label(l: float, t: float, r: float, b: float, font_sz: int) -> Label:
	var lbl := Label.new()
	lbl.anchor_left = l
	lbl.anchor_top = t
	lbl.anchor_right = r
	lbl.anchor_bottom = b
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	VioletUITheme.style_label(lbl, font_sz, VioletUITheme.COL_TEXT_MAIN)
	_root_panel.add_child(lbl)
	return lbl


func _make_toggle_btn(l: float, t: float, r: float, b: float, cb: Callable) -> Button:
	var btn := Button.new()
	btn.anchor_left = l
	btn.anchor_top = t
	btn.anchor_right = r
	btn.anchor_bottom = b
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("hover", VioletUITheme.make_panel_style(Color(1.0, 0.94, 0.80, 0.10), Color(0.95, 0.84, 0.62, 0.55), 1, 2, 0))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	btn.add_theme_font_override("font", VioletUITheme.THAI_FONT)
	btn.add_theme_font_size_override("font_size", 11)
	btn.add_theme_color_override("font_color", VioletUITheme.COL_TEXT_GOLD)
	btn.pressed.connect(func() -> void:
		_play_sfx(SFX_TICK)
		cb.call()
	)
	_root_panel.add_child(btn)
	return btn


func _make_hitbox(l: float, t: float, r: float, b: float, cb: Callable) -> Button:
	var btn := Button.new()
	btn.anchor_left = l
	btn.anchor_top = t
	btn.anchor_right = r
	btn.anchor_bottom = b
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("hover", VioletUITheme.make_panel_style(Color(1.0, 0.94, 0.80, 0.12), Color(0.95, 0.84, 0.62, 0.65), 1, 3, 0))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("pressed", VioletUITheme.make_panel_style(Color(1.0, 0.94, 0.80, 0.24), Color(1.0, 0.92, 0.72, 0.95), 1, 3, 0))
	btn.pressed.connect(func() -> void:
		_play_sfx(SFX_CLICK)
		cb.call()
	)
	_root_panel.add_child(btn)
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


func _refresh_labels() -> void:
	var a_vals := [master_vol, music_vol, sfx_vol, blip_vol]
	for i in range(4):
		if i < _audio_pct_lbls.size():
			_audio_pct_lbls[i].text = "%d%%" % int(round(a_vals[i]))

	var res_names := ["1280 × 720", "1600 × 900", "1920 × 1080"]
	if _res_lbl != null:
		_res_lbl.text = res_names[res_idx]

	var mode_names := ["FULLSCREEN / เต็มจอ", "WINDOWED / หน้าต่าง", "BORDERLESS / ไร้ขอบ"]
	if _mode_lbl != null:
		_mode_lbl.text = mode_names[mode_idx]

	if _vsync_btn != null:
		_vsync_btn.text = "[X] ON" if vsync_on else "[ ] OFF"
	if _bright_lbl != null:
		_bright_lbl.text = "%d%%" % int(round(brightness))

	var size_names := ["SMALL / เล็ก", "MEDIUM / ปานกลาง", "LARGE / ใหญ่"]
	if _size_lbl != null:
		_size_lbl.text = size_names[text_size_idx]

	var speed_names := ["30 CHARS/SEC", "40 CHARS/SEC", "60 CHARS/SEC"]
	if _speed_lbl != null:
		_speed_lbl.text = speed_names[text_speed_idx]

	var op_names := ["60% OPACITY", "80% OPACITY", "95% OPACITY"]
	if _opacity_lbl != null:
		_opacity_lbl.text = op_names[sub_opacity_idx]

	if _flash_lbl != null:
		_flash_lbl.text = "ON / เปิด" if reduce_flash else "OFF / ปิด"
	if _dyslexia_btn != null:
		_dyslexia_btn.text = "[X] ON" if dyslexia_font else "[ ] OFF"
	if _cues_btn != null:
		_cues_btn.text = "[X] ON" if audio_cues else "[ ] OFF"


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
	vsync_on = true
	brightness = 50.0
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
		"res_idx": res_idx, "mode_idx": mode_idx, "vsync_on": vsync_on, "brightness": brightness,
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
	vsync_on = bool(d.get("vsync_on", true))
	brightness = float(d.get("brightness", 50.0))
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
		_root_panel.visible = true
		_dimmer.modulate.a = 0.0
		_root_panel.modulate.a = 0.0
		_root_panel.scale = Vector2(0.90, 0.90)

		_tween = create_tween().set_parallel(true)
		_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_tween.tween_property(_dimmer, "modulate:a", 1.0, dur)
		_tween.tween_property(_root_panel, "modulate:a", 1.0, dur)
		_tween.tween_property(_root_panel, "scale", Vector2.ONE, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await _tween.finished
		_is_transitioning = false
	else:
		_tween = create_tween().set_parallel(true)
		_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_tween.tween_property(_dimmer, "modulate:a", 0.0, dur)
		_tween.tween_property(_root_panel, "modulate:a", 0.0, dur)
		_tween.tween_property(_root_panel, "scale", Vector2(0.92, 0.92), dur)
		await _tween.finished
		_dimmer.visible = false
		_root_panel.visible = false
		_root_panel.scale = Vector2.ONE
		_is_transitioning = false
		closed.emit()


func _play_sfx(stream: AudioStream) -> void:
	if _sfx_player != null and stream != null:
		_sfx_player.stream = stream
		_sfx_player.play()
