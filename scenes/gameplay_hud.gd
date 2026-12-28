extends CanvasLayer

const SFX_LENS_UP: AudioStream = preload("res://assets/audio/sfx/cloth_camera_01.wav")
const SFX_LENS_DOWN: AudioStream = preload("res://assets/audio/sfx/cloth_camera_02.wav")
const CREEPY_CUES: Array[Dictionary] = [
	{"caption": "[เสียงฝีเท้าบนชั้น 3 →]", "stream": preload("res://assets/audio/sfx/stairs_wood_step.wav")},
	{"caption": "[เสียงหลังคาสังกะสีลั่น ←]", "stream": preload("res://assets/audio/sfx/tin_roof_tick_01.wav")},
	{"caption": "[เสียงกริ่งแว่วตามลม ←]", "stream": preload("res://assets/audio/sfx/station_bell_breeze.wav")},
	{"caption": "[เสียงหวูดรถไฟไกลๆ →]", "stream": preload("res://assets/audio/sfx/distant_train_pass.wav")},
]

var _hud_panel: PanelContainer
var _day_lbl: Label
var _name_strokes_lbl: Label
var _sanity_lbl: Label
var _ghost_step_lbl: Label

var _viewfinder_root: Control
var _vf_frames_lbl: Label
var _vf_hint_lbl: Label
var _hallucination_rect: ColorRect
var _sfx_player: AudioStreamPlayer

var _dark_drain_timer: float = 0.0
var _hallucination_time: float = 0.0
var _creepy_cue_timer: float = 9.0
var _caption_lbl: Label
var _caption_tween: Tween = null


func _ready() -> void:
	layer = 15
	_build_ui()
	_connect_signals()
	_refresh_hud()


func _build_ui() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = &"SFX"
	_sfx_player.volume_db = -14.0
	add_child(_sfx_player)

	# Sanity Hallucination Vignette Overlay
	_hallucination_rect = ColorRect.new()
	_hallucination_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hallucination_rect.color = Color(0.18, 0.04, 0.16, 0.0)
	_hallucination_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hallucination_rect)

	# Hold-Q Camera Viewfinder Overlay
	_viewfinder_root = Control.new()
	_viewfinder_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_viewfinder_root.visible = false
	_viewfinder_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_viewfinder_root)

	var vf_tint := ColorRect.new()
	vf_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	vf_tint.color = Color(0.05, 0.07, 0.06, 0.22)
	vf_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewfinder_root.add_child(vf_tint)

	# Viewfinder border frame
	var vf_frame := Panel.new()
	vf_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 18)
	vf_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = Color(0.92, 0.86, 0.72, 0.78)
	sb.set_border_width_all(2)
	vf_frame.add_theme_stylebox_override("panel", sb)
	_viewfinder_root.add_child(vf_frame)

	# Center focus reticle
	var reticle := Label.new()
	reticle.text = "[  +  ]"
	reticle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reticle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	reticle.set_anchors_preset(Control.PRESET_FULL_RECT)
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	VioletUITheme.style_label(reticle, 18, Color(0.96, 0.90, 0.74, 0.75))
	_viewfinder_root.add_child(reticle)

	_vf_frames_lbl = Label.new()
	_vf_frames_lbl.position = Vector2(28, 24)
	_vf_frames_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	VioletUITheme.style_label(_vf_frames_lbl, 12, VioletUITheme.COL_TEXT_GOLD)
	_viewfinder_root.add_child(_vf_frames_lbl)

	_vf_hint_lbl = Label.new()
	_vf_hint_lbl.text = "กด [E] หรือคลิกซ้ายเพื่อถ่ายภาพ · แค่มองไม่เสียฟิล์ม"
	_vf_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vf_hint_lbl.anchor_left = 0.5
	_vf_hint_lbl.anchor_right = 0.5
	_vf_hint_lbl.anchor_top = 1.0
	_vf_hint_lbl.anchor_bottom = 1.0
	_vf_hint_lbl.offset_left = -220
	_vf_hint_lbl.offset_right = 220
	_vf_hint_lbl.offset_top = -42
	_vf_hint_lbl.offset_bottom = -20
	_vf_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	VioletUITheme.style_label(_vf_hint_lbl, 12, VioletUITheme.COL_TEXT_MAIN)
	_viewfinder_root.add_child(_vf_hint_lbl)

	# Top-Right Compact HUD Pill
	_hud_panel = PanelContainer.new()
	_hud_panel.anchor_left = 1.0
	_hud_panel.anchor_right = 1.0
	_hud_panel.offset_left = -258.0
	_hud_panel.offset_right = -10.0
	_hud_panel.offset_top = 10.0
	_hud_panel.offset_bottom = 56.0
	_hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_panel.add_theme_stylebox_override("panel", VioletUITheme.make_panel_style(Color(0.06, 0.045, 0.06, 0.84), VioletUITheme.COL_BORDER_BRASS, 1, 2, 3))
	add_child(_hud_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_panel.add_child(vbox)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 8)
	row1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(row1)

	_day_lbl = Label.new()
	_day_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	VioletUITheme.style_label(_day_lbl, 11, VioletUITheme.COL_TEXT_GOLD)
	row1.add_child(_day_lbl)

	_name_strokes_lbl = Label.new()
	VioletUITheme.style_label(_name_strokes_lbl, 12, VioletUITheme.COL_TEXT_MAIN)
	row1.add_child(_name_strokes_lbl)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	row2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(row2)

	_sanity_lbl = Label.new()
	_sanity_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	VioletUITheme.style_label(_sanity_lbl, 11, VioletUITheme.COL_TEXT_MUTED)
	row2.add_child(_sanity_lbl)

	_ghost_step_lbl = Label.new()
	VioletUITheme.style_label(_ghost_step_lbl, 11, VioletUITheme.COL_TEXT_WARN)
	row2.add_child(_ghost_step_lbl)

	# Bottom-center Sound Caption (GDD 8.2: gray italic bracketed cues)
	_caption_lbl = Label.new()
	_caption_lbl.anchor_left = 0.5
	_caption_lbl.anchor_right = 0.5
	_caption_lbl.anchor_top = 1.0
	_caption_lbl.anchor_bottom = 1.0
	_caption_lbl.offset_left = -220.0
	_caption_lbl.offset_right = 220.0
	_caption_lbl.offset_top = -126.0
	_caption_lbl.offset_bottom = -104.0
	_caption_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption_lbl.visible = false
	_caption_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	VioletUITheme.style_label(_caption_lbl, 12, Color(0.78, 0.76, 0.74, 0.88))
	add_child(_caption_lbl)


func _connect_signals() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	for sig in ["day_changed", "name_gauge_changed", "ghost_steps_changed", "sanity_changed", "film_state_changed", "dialogue_active_changed"]:
		if gs.has_signal(sig) and not gs.is_connected(sig, _refresh_hud_any):
			gs.connect(sig, _refresh_hud_any)


func _refresh_hud_any(_a: Variant = null, _b: Variant = null) -> void:
	_refresh_hud()


func _process(delta: float) -> void:
	var cur := get_tree().current_scene
	var on_title := cur != null and cur.name == "TitleScreen"
	if _hud_panel != null:
		_hud_panel.visible = not on_title
	if on_title:
		return
	_handle_camera_hold_input()
	_update_sanity_drain_and_fx(delta)


func _handle_camera_hold_input() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	var blocked := bool(gs.dialogue_active)
	var global_ui := get_node_or_null("/root/GlobalUi")
	if global_ui != null:
		for modal_name in ["inventory_ui", "camera_bag_ui", "codex_ui"]:
			var m: Node = global_ui.get(modal_name)
			if m != null and m.has_method("is_open") and bool(m.is_open()):
				blocked = true
				break

	var q_held := false
	if not blocked:
		if InputMap.has_action("use_camera"):
			q_held = Input.is_action_pressed("use_camera")
		else:
			q_held = Input.is_key_pressed(KEY_Q)

	if q_held != bool(gs.camera_raised):
		gs.set_camera_raised(q_held)
		_viewfinder_root.visible = q_held
		if _sfx_player != null:
			_sfx_player.stream = SFX_LENS_UP if q_held else SFX_LENS_DOWN
			_sfx_player.play()
		if q_held:
			_vf_frames_lbl.text = "LENS · เฟรมคงเหลือ %d / 36" % gs.get_total_remaining_frames()


func _update_sanity_drain_and_fx(delta: float) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return

	# Drain -1% per 3s only at night when not in Climax C or dialogue (GDD 5.10: daytime never drains)
	var in_dark: bool = gs.is_night_time() and str(gs.climax_stage) != "C" and not bool(gs.dialogue_active)
	if in_dark and not bool(gs.flashlight_on):
		_dark_drain_timer += delta
		if _dark_drain_timer >= 3.0:
			_dark_drain_timer -= 3.0
			gs.reduce_sanity(1.0)
	else:
		_dark_drain_timer = 0.0

	# Hallucination level FX
	_hallucination_time += delta
	var lvl: int = gs.get_sanity_level()
	if lvl == 0 or str(gs.climax_stage) == "C":
		_hallucination_rect.color.a = lerpf(_hallucination_rect.color.a, 0.0, minf(1.0, delta * 4.0))
	elif lvl == 1:
		_hallucination_rect.color.a = 0.05 + 0.03 * sin(_hallucination_time * 1.6)
	elif lvl == 2:
		_hallucination_rect.color.a = 0.14 + 0.08 * sin(_hallucination_time * 3.1)
	else:
		_hallucination_rect.color.a = 0.24 + 0.12 * sin(_hallucination_time * 5.2)

	if lvl >= 1 and str(gs.climax_stage) != "C" and not bool(gs.dialogue_active):
		_creepy_cue_timer -= delta
		if _creepy_cue_timer <= 0.0:
			_creepy_cue_timer = 14.0 if lvl == 1 else (9.0 if lvl == 2 else 5.5)
			_play_random_creepy_cue()


func _play_random_creepy_cue() -> void:
	if CREEPY_CUES.is_empty():
		return
	var cue: Dictionary = CREEPY_CUES[randi() % CREEPY_CUES.size()]
	if _sfx_player != null:
		_sfx_player.stream = cue["stream"] as AudioStream
		_sfx_player.pitch_scale = randf_range(0.88, 1.02)
		_sfx_player.play()
	if _caption_lbl != null:
		_caption_lbl.text = str(cue["caption"])
		_caption_lbl.visible = true
		_caption_lbl.modulate.a = 0.0
		if _caption_tween != null and _caption_tween.is_valid():
			_caption_tween.kill()
		_caption_tween = create_tween()
		_caption_tween.tween_property(_caption_lbl, "modulate:a", 1.0, 0.25)
		_caption_tween.tween_interval(2.0)
		_caption_tween.tween_property(_caption_lbl, "modulate:a", 0.0, 0.35)
		_caption_tween.finished.connect(func() -> void:
			if _caption_lbl != null:
				_caption_lbl.visible = false
		)


func _refresh_hud() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return

	var phase_map := {
		"morning": "เช้า",
		"afternoon": "บ่าย",
		"dusk": "โพล้เพล้",
		"night": "กลางคืน",
		"evening": "หัวค่ำ",
		"waiting_hour": "ชั่วโมงรอ",
		"midnight": "เที่ยงคืน",
		"ending": "รุ่งสาง",
	}
	var p_th := str(phase_map.get(str(gs.day_phase), str(gs.day_phase)))
	_day_lbl.text = "วันที่ %d · %s" % [int(gs.current_day), p_th]

	var strokes := int(gs.name_gauge)
	var name_vis := "ปั้น"
	if strokes == 2:
		name_vis = "ปัน"
	elif strokes == 1:
		name_vis = "ปน"
	elif strokes <= 0:
		name_vis = "..."
	_name_strokes_lbl.text = "ชื่อ: %s (%d/3)" % [name_vis, strokes]
	_name_strokes_lbl.modulate = VioletUITheme.COL_TEXT_WARN if strokes <= 1 else VioletUITheme.COL_TEXT_MAIN

	var san := int(round(float(gs.sanity)))
	_sanity_lbl.text = "สติ %d%% · [Q] กล้อง  [F] ไฟฉาย" % san

	var steps := int(gs.ghost_steps)
	if steps > 0:
		_ghost_step_lbl.visible = true
		_ghost_step_lbl.text = "ผี: %d/5 ก้าว" % steps
	else:
		_ghost_step_lbl.visible = false
