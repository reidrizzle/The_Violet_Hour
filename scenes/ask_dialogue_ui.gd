extends CanvasLayer

signal encounter_finished(result: String)

const SFX_BLIP: AudioStream = preload("res://assets/audio/sfx/ui_prompt_tick.wav")
const SFX_ADVANCE: AudioStream = preload("res://assets/audio/sfx/ui_advance.wav")

const SPEAKER_COLORS: Dictionary = {
	"ปั้น": Color(0.96, 0.94, 0.90, 1.0),
	"แม่ณี": Color(0.98, 0.72, 0.48, 1.0),
	"ป้าศรี": Color(0.72, 0.94, 0.52, 1.0),
	"ลุงชิต": Color(0.96, 0.88, 0.42, 1.0),
	"ปริม": Color(0.88, 0.64, 0.92, 1.0),
	"เสียงเรียก": Color(0.70, 0.82, 0.94, 1.0),
}

var _is_active: bool = false
var _is_ghost: bool = false
var _speaker: String = ""
var _initial_line: String = ""
var _repeat_line: String = ""
var _new_lines: Array[String] = []
var _new_line_idx: int = 0
var _previous_shown_line: String = ""
var _is_climax_a: bool = false
var _listen_count: int = 0
var _type_progress: float = 0.0
var _blip_cooldown: float = 0.0
var _time_limit: float = 0.0
var _time_remaining: float = 0.0

var _root: Control
var _timer_panel: PanelContainer
var _timer_lbl: Label
var _timer_bar: ProgressBar
var _choice_panel: PanelContainer
var _btn_answer: Button
var _btn_ask: Button
var _btn_silent: Button
var _btn_listen: Button

var _sub_panel: PanelContainer
var _prev_line_lbl: Label
var _speaker_lbl: Label
var _main_line_lbl: Label
var _sfx_player: AudioStreamPlayer


func _ready() -> void:
	layer = 28
	_build_ui()
	_root.visible = false


func _build_ui() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = &"SFX"
	_sfx_player.volume_db = -14.0
	add_child(_sfx_player)

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	# Optional countdown bar (used in Climax B 15-second staircase race)
	_timer_panel = PanelContainer.new()
	_timer_panel.anchor_left = 0.5
	_timer_panel.anchor_right = 0.5
	_timer_panel.anchor_top = 0.0
	_timer_panel.anchor_bottom = 0.0
	_timer_panel.offset_left = -220.0
	_timer_panel.offset_right = 220.0
	_timer_panel.offset_top = 64.0
	_timer_panel.offset_bottom = 104.0
	_timer_panel.visible = false
	_timer_panel.add_theme_stylebox_override("panel", VioletUITheme.make_panel_style(Color(0.20, 0.06, 0.06, 0.92), VioletUITheme.COL_TEXT_WARN, 1, 2, 4))
	_root.add_child(_timer_panel)

	var t_vbox := VBoxContainer.new()
	t_vbox.add_theme_constant_override("separation", 3)
	_timer_panel.add_child(t_vbox)

	_timer_lbl = Label.new()
	_timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	VioletUITheme.style_label(_timer_lbl, 12, VioletUITheme.COL_TEXT_WARN)
	t_vbox.add_child(_timer_lbl)

	_timer_bar = ProgressBar.new()
	_timer_bar.min_value = 0.0
	_timer_bar.max_value = 15.0
	_timer_bar.value = 15.0
	_timer_bar.show_percentage = false
	_timer_bar.custom_minimum_size = Vector2(400, 8)
	t_vbox.add_child(_timer_bar)

	# Choice bar above subtitle box (fixed position for muscle memory, GDD 8.2)
	_choice_panel = PanelContainer.new()
	_choice_panel.anchor_left = 0.5
	_choice_panel.anchor_right = 0.5
	_choice_panel.anchor_top = 1.0
	_choice_panel.anchor_bottom = 1.0
	_choice_panel.offset_left = -260.0
	_choice_panel.offset_right = 260.0
	_choice_panel.offset_top = -142.0
	_choice_panel.offset_bottom = -104.0
	_choice_panel.add_theme_stylebox_override("panel", VioletUITheme.make_panel_style(VioletUITheme.COL_BG_DARK, VioletUITheme.COL_BORDER_BRASS, 1, 2, 4))
	_root.add_child(_choice_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_choice_panel.add_child(hbox)

	_btn_answer = _make_choice_btn("ขานรับ", _on_answer_pressed)
	_btn_ask = _make_choice_btn("ถามกลับ", _on_ask_pressed)
	_btn_silent = _make_choice_btn("นิ่งเงียบ", _on_silent_pressed)
	_btn_listen = _make_choice_btn("ฟังรอบเพิ่ม", _on_listen_pressed)
	for b in [_btn_answer, _btn_ask, _btn_silent, _btn_listen]:
		hbox.add_child(b)

	for i in range(4):
		var btns := [_btn_answer, _btn_ask, _btn_silent, _btn_listen]
		btns[i].focus_neighbor_left = btns[(i - 1 + 4) % 4].get_path()
		btns[i].focus_neighbor_right = btns[(i + 1) % 4].get_path()

	# Bottom-center Subtitle Box (560 px wide, y 364..424 on 800x450)
	_sub_panel = PanelContainer.new()
	_sub_panel.anchor_left = 0.5
	_sub_panel.anchor_right = 0.5
	_sub_panel.anchor_top = 1.0
	_sub_panel.anchor_bottom = 1.0
	_sub_panel.offset_left = -280.0
	_sub_panel.offset_right = 280.0
	_sub_panel.offset_top = -94.0
	_sub_panel.offset_bottom = -20.0
	_sub_panel.add_theme_stylebox_override("panel", VioletUITheme.make_panel_style(Color(0.04, 0.03, 0.04, 0.90), VioletUITheme.COL_BORDER_BRASS, 1, 2, 6))
	_root.add_child(_sub_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	_sub_panel.add_child(vbox)

	_prev_line_lbl = Label.new()
	_prev_line_lbl.visible = false
	_prev_line_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	VioletUITheme.style_label(_prev_line_lbl, 11, Color(0.75, 0.72, 0.70, 0.55))
	vbox.add_child(_prev_line_lbl)

	_speaker_lbl = Label.new()
	VioletUITheme.style_label(_speaker_lbl, 12, VioletUITheme.COL_TEXT_GOLD)
	vbox.add_child(_speaker_lbl)

	_main_line_lbl = Label.new()
	_main_line_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	VioletUITheme.style_label(_main_line_lbl, 14, VioletUITheme.COL_TEXT_MAIN)
	vbox.add_child(_main_line_lbl)


func _make_choice_btn(label_text: String, cb: Callable) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(116, 26)
	btn.focus_mode = Control.FOCUS_ALL
	VioletUITheme.apply_button_styles(btn)
	btn.pressed.connect(cb)
	return btn


func start_encounter(config: Dictionary) -> void:
	_is_active = true
	_is_ghost = bool(config.get("is_ghost", true))
	_speaker = str(config.get("speaker", "เสียงเรียก"))
	_initial_line = str(config.get("line", "..."))
	_repeat_line = str(config.get("repeat_line", _initial_line))
	_new_lines.clear()
	for nl in config.get("new_lines", []):
		_new_lines.append(str(nl))
	_new_line_idx = 0
	_previous_shown_line = ""
	_is_climax_a = bool(config.get("climax_a", false))
	_listen_count = 0
	_time_limit = float(config.get("time_limit", 0.0))
	_time_remaining = _time_limit
	if _timer_panel != null:
		_timer_panel.visible = _time_limit > 0.0
		if _time_limit > 0.0 and _timer_bar != null:
			_timer_bar.max_value = _time_limit
			_timer_bar.value = _time_limit
			_timer_lbl.text = "รีบคว้ามือแม่และถามกลับก่อนถึงปลายบันได: %.1f วิ" % _time_remaining

	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("set_dialogue_active"):
		gs.set_dialogue_active(true)
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		player.set("controls_enabled", false)

	_root.visible = true
	_prev_line_lbl.visible = false
	_speaker_lbl.text = _speaker
	var col: Color = SPEAKER_COLORS.get(_speaker, VioletUITheme.COL_TEXT_GOLD)
	VioletUITheme.style_label(_speaker_lbl, 12, col)
	_show_text(_initial_line)
	_btn_ask.grab_focus()


func _show_text(txt: String) -> void:
	_main_line_lbl.text = txt
	_main_line_lbl.visible_characters = 0
	_type_progress = 0.0


func _process(delta: float) -> void:
	if not _is_active:
		return
	if _time_limit > 0.0:
		_time_remaining = maxf(0.0, _time_remaining - delta)
		if _timer_bar != null:
			_timer_bar.value = _time_remaining
		if _timer_lbl != null:
			_timer_lbl.text = "รีบคว้ามือแม่และถามกลับก่อนถึงปลายบันได: %.1f วิ" % _time_remaining
		if _time_remaining <= 0.0:
			_time_limit = 0.0
			_finish("timeout")
			return
	var total := _main_line_lbl.get_total_character_count()
	if _main_line_lbl.visible_characters < total:
		_type_progress += delta * 40.0
		var next_chars := mini(total, int(_type_progress))
		if next_chars > _main_line_lbl.visible_characters:
			_main_line_lbl.visible_characters = next_chars
			_blip_cooldown -= delta
			if _blip_cooldown <= 0.0:
				_blip_cooldown = 0.065
				_play_speaker_blip()


func _play_speaker_blip() -> void:
	if _sfx_player == null:
		return
	_sfx_player.stream = SFX_BLIP
	match _speaker:
		"ป้าศรี": _sfx_player.pitch_scale = 1.15
		"ลุงชิต": _sfx_player.pitch_scale = 0.85
		"แม่ณี": _sfx_player.pitch_scale = 1.05
		"ปริม": _sfx_player.pitch_scale = 1.30
		_: _sfx_player.pitch_scale = 1.0
	_sfx_player.play()


func _on_answer_pressed() -> void:
	var gs := get_node_or_null("/root/GameState")
	if _is_ghost:
		if gs != null:
			gs.damage_name_gauge(1)
			gs.status_message_requested.emit("ขานรับเสียงผี! อักขระชื่อ \"ปั้น\" ซีดจางลง")
		_finish("answered_ghost")
	else:
		if _is_climax_a and gs != null:
			gs.ghost_steps = maxi(0, gs.ghost_steps - 1)
			gs.ghost_steps_changed.emit(gs.ghost_steps)
		_finish("answered_human")


func _on_ask_pressed() -> void:
	var gs := get_node_or_null("/root/GameState")
	_previous_shown_line = _main_line_lbl.text
	_prev_line_lbl.text = "ก่อนหน้า: " + _previous_shown_line
	_prev_line_lbl.visible = true

	if _is_climax_a and gs != null:
		if _is_ghost:
			gs.add_ghost_step(1)
		else:
			gs.add_ghost_step(1)
			gs.ghost_steps = maxi(0, gs.ghost_steps - 1)
			gs.ghost_steps_changed.emit(gs.ghost_steps)

	if _is_ghost:
		_show_text(_repeat_line)
	else:
		var reply := "ก็คนจริงๆ น่ะสิ!"
		if _new_line_idx < _new_lines.size():
			reply = _new_lines[_new_line_idx]
			_new_line_idx += 1
		_show_text(reply)


func _on_silent_pressed() -> void:
	var gs := get_node_or_null("/root/GameState")
	if _is_ghost:
		if _is_climax_a and gs != null:
			gs.status_message_requested.emit("นิ่งเงียบกับผี — ปลอดภัย")
		_finish("silent_ghost")
	else:
		_finish("silent_human")


func _on_listen_pressed() -> void:
	var gs := get_node_or_null("/root/GameState")
	_listen_count += 1
	_previous_shown_line = _main_line_lbl.text
	_prev_line_lbl.text = "รอบก่อน: " + _previous_shown_line
	_prev_line_lbl.visible = true

	if _is_climax_a and gs != null:
		gs.add_ghost_step(1)

	if _is_ghost:
		_show_text(_repeat_line)
	else:
		var reply := "ก็บอกอยู่นี่ไง รีบหน่อย!"
		if _new_line_idx < _new_lines.size():
			reply = _new_lines[_new_line_idx]
			_new_line_idx += 1
		_show_text(reply)


func _finish(result: String) -> void:
	_is_active = false
	_root.visible = false
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("set_dialogue_active"):
		gs.set_dialogue_active(false)
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		player.set("controls_enabled", true)
	if _sfx_player != null:
		_sfx_player.stream = SFX_ADVANCE
		_sfx_player.pitch_scale = 1.0
		_sfx_player.play()
	encounter_finished.emit(result)
