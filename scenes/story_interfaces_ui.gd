extends CanvasLayer

signal i1_closed
signal i2_completed
signal i3_completed(points: int)
signal ending_closed

const SFX_CLICK: AudioStream = preload("res://assets/audio/sfx/ui_prompt_tick.wav")
const SFX_DONE: AudioStream = preload("res://assets/audio/sfx/ui_advance.wav")
const SFX_SHUTTER: AudioStream = preload("res://assets/audio/sfx/cloth_camera_01.wav")

var _dimmer: ColorRect
var _panel: PanelContainer
var _title_lbl: Label
var _content_vbox: VBoxContainer
var _close_btn: Button
var _sfx_player: AudioStreamPlayer

# I3 Handwriting state
var _sliders: Array[HSlider] = []
var _hw_line: Line2D = null
var _hw_status_lbl: Label = null
var _hw_confirm_btn: Button = null
const TARGET_AXES: Array[float] = [52.0, 48.0, 56.0, 50.0, 45.0]
const SAMPLE_PROFILES: Array = [
	[40.0, 35.0, 44.0, 38.0, 33.0],
	[64.0, 60.0, 68.0, 62.0, 57.0],
	[42.0, 60.0, 45.0, 62.0, 34.0],
	[63.0, 36.0, 67.0, 39.0, 58.0],
	[52.0, 35.0, 68.0, 50.0, 33.0],
	[52.0, 61.0, 43.0, 50.0, 59.0],
]


func _ready() -> void:
	layer = 30
	_build_shell()
	_hide_all()


func _build_shell() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = &"SFX"
	_sfx_player.volume_db = -10.0
	add_child(_sfx_player)

	_dimmer = ColorRect.new()
	_dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dimmer.color = Color(0.02, 0.015, 0.025, 0.72)
	_dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dimmer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dimmer.add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(680, 380)
	_panel.add_theme_stylebox_override("panel", VioletUITheme.make_panel_style(VioletUITheme.COL_BG_DARK, VioletUITheme.COL_BORDER_BRASS, 2, 3, 10))
	center.add_child(_panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 8)
	_panel.add_child(root_vbox)

	var header := HBoxContainer.new()
	root_vbox.add_child(header)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	VioletUITheme.style_label(_title_lbl, 15, VioletUITheme.COL_TEXT_GOLD)
	header.add_child(_title_lbl)

	_close_btn = Button.new()
	_close_btn.text = "ปิด"
	_close_btn.custom_minimum_size = Vector2(64, 24)
	VioletUITheme.apply_button_styles(_close_btn)
	_close_btn.pressed.connect(_on_close_pressed)
	header.add_child(_close_btn)

	_content_vbox = VBoxContainer.new()
	_content_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_vbox.add_theme_constant_override("separation", 6)
	root_vbox.add_child(_content_vbox)


func _clear_content() -> void:
	for c in _content_vbox.get_children():
		c.queue_free()
	_sliders.clear()
	_hw_line = null
	_hw_status_lbl = null
	_hw_confirm_btn = null


func _open_shell(title: String, allow_close: bool = true) -> void:
	_clear_content()
	_title_lbl.text = title
	_close_btn.visible = allow_close
	_dimmer.visible = true
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("set_dialogue_active"):
		gs.set_dialogue_active(true)
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		player.set("controls_enabled", false)


func _hide_all() -> void:
	_dimmer.visible = false
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("set_dialogue_active"):
		gs.set_dialogue_active(false)
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		player.set("controls_enabled", true)


func _on_close_pressed() -> void:
	_hide_all()
	i1_closed.emit()


# ==============================================================================
# I1: FILM DEVELOPING LIGHT TABLE (S04)
# ==============================================================================

func open_i1_film_lab() -> void:
	_open_shell("I1 · โต๊ะไฟล้างฟิล์ม (ล้างทีละม้วน: R2 → R3 → R4 → R1)", true)
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return

	var info_lbl := Label.new()
	info_lbl.text = "ม้วนฟิล์มของปั้น (R1) จะปลดล็อกให้ล้างเป็นม้วนสุดท้ายเสมอ"
	VioletUITheme.style_label(info_lbl, 12, VioletUITheme.COL_TEXT_MUTED)
	_content_vbox.add_child(info_lbl)

	var rolls: Dictionary = gs.film_rolls
	var others_pending := false
	for rid in ["R2", "R3", "R4"]:
		if str(rolls[rid].get("status", "")) == "collected":
			others_pending = true

	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation", 10)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_vbox.add_child(grid)

	for rid in ["R2", "R3", "R4", "R1"]:
		var rinfo: Dictionary = rolls[rid]
		var st := str(rinfo.get("status", "uncollected"))

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", VioletUITheme.make_panel_style(VioletUITheme.COL_BG_CARD, VioletUITheme.COL_BORDER_DIM, 1, 2, 2))
		grid.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		card.add_child(cv)

		var r_lbl := Label.new()
		r_lbl.text = "%s\n%s" % [rid, str(rinfo.get("name", ""))]
		r_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		VioletUITheme.style_label(r_lbl, 12, VioletUITheme.COL_TEXT_GOLD)
		cv.add_child(r_lbl)

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(96, 96)
		icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var ip := str(rinfo.get("icon_path", ""))
		if st == "developed" and rid != "R1":
			var ev_id := str(rinfo.get("evidence_id", ""))
			var ev_p := "res://assets/ui/EDocument/%s.png" % ev_id
			if ResourceLoader.exists(ev_p):
				ip = ev_p
		if not ip.is_empty() and ResourceLoader.exists(ip):
			icon.texture = load(ip) as Texture2D
		if st == "uncollected":
			icon.modulate = Color(0.3, 0.3, 0.3, 0.5)
		cv.add_child(icon)

		var btn := Button.new()
		VioletUITheme.apply_button_styles(btn)
		if st == "developed":
			btn.text = "ล้างแล้ว"
			btn.disabled = true
		elif st == "uncollected":
			btn.text = "ยังไม่มีม้วน"
			btn.disabled = true
		elif rid == "R1" and others_pending:
			btn.text = "รอล้างม้วนอื่นก่อน"
			btn.disabled = true
		else:
			btn.text = "ล้างฟิล์ม"
			btn.pressed.connect(_develop_roll.bind(rid))
		cv.add_child(btn)


func _develop_roll(rid: String) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	gs.develop_film_roll(rid)
	if _sfx_player != null:
		_sfx_player.stream = SFX_SHUTTER
		_sfx_player.play()
	if rid == "R1":
		gs.set_flag("e0_developed", true)
		gs.set_day_phase(2, "dusk", 18.2)
		gs.status_message_requested.emit("E0: ปริมคมชัดบนชานชาลา... เข้าสู่ช่วงโพล้เพล้วันที่ 2")
		_hide_all()
		i1_closed.emit()
	else:
		gs.status_message_requested.emit("ล้างฟิล์ม %s สำเร็จ! ได้รับการ์ดหลักฐาน" % rid)
		open_i1_film_lab()


# ==============================================================================
# I2: DINING TABLE INVESTIGATION CHECKPOINT (S03 Day 3 Evening)
# ==============================================================================

func open_i2_dinner_checkpoint(is_sink_second_chance: bool = false) -> void:
	var title := "อ่างล้างจาน · โอกาสที่สอง (I2)" if is_sink_second_chance else "I2 · โต๊ะอาหารค่ำวันที่ 3 (Checkpoint)"
	_open_shell(title, false)
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return

	if not is_sink_second_chance:
		var summary: Dictionary = gs.get_checkpoint_missing_summary()
		if not bool(summary.get("hw_ready", false)):
			var warn := Label.new()
			warn.text = "คำเตือน: คุณมีลายมือตัวอย่างไม่ถึง 3 ชิ้น (%d/6)! ควรกลับไปเก็บก่อน" % int(summary.get("hw_count", 0))
			warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			VioletUITheme.style_label(warn, 12, VioletUITheme.COL_TEXT_WARN)
			_content_vbox.add_child(warn)

			var back_btn := Button.new()
			back_btn.text = "กลับไปเก็บลายมือก่อน"
			VioletUITheme.apply_button_styles(back_btn)
			back_btn.pressed.connect(_hide_all)
			_content_vbox.add_child(back_btn)

	var prompt := Label.new()
	prompt.text = "แม่ณี: \"ปั้น กินข้าวสิลูก...\" [ติ๊ด — เสียงหม้อหุงข้าวชั้น 1]\nคืนนั้นที่ชานชาลา ปั้นเห็นปริมวิ่งมาใช่ไหม?"
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	VioletUITheme.style_label(prompt, 13, VioletUITheme.COL_TEXT_MAIN)
	_content_vbox.add_child(prompt)

	var btn_confess := Button.new()
	btn_confess.text = "เล่าเรื่องชานชาลาให้แม่ฟัง (\"ผมเห็นปริม... แต่ผมไม่ลงรถไฟ\")"
	VioletUITheme.apply_button_styles(btn_confess, VioletUITheme.COL_BG_ACTIVE, VioletUITheme.COL_BORDER_BRASS)
	btn_confess.pressed.connect(_on_i2_confess.bind(true))
	_content_vbox.add_child(btn_confess)

	var btn_quiet := Button.new()
	btn_quiet.text = "ยังพูดไม่ได้ (นิ่งเงียบ)"
	VioletUITheme.apply_button_styles(btn_quiet)
	btn_quiet.pressed.connect(_on_i2_confess.bind(false))
	_content_vbox.add_child(btn_quiet)


func _on_i2_confess(did_confess: bool) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	if did_confess:
		gs.set_flag("confess", true)
	_clear_content()

	var mae_lbl := Label.new()
	if did_confess:
		mae_lbl.text = "แม่ณี: \"คืนนั้นแม่ก็ได้ยินเสียงโทรศัพท์... แต่แม่ไม่ลงมารับสายเอง\"\nวางการ์ดหลักฐาน E1–E3 ที่คุณมีให้ตรงกับเรื่องที่แม่เล่า:"
	else:
		mae_lbl.text = "แม่ณีถอนหายใจเงียบๆ แล้วเก็บจาน...\nวางการ์ดหลักฐาน E1–E3 ที่มีเพื่อสรุปความทรงจำ:"
	mae_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	VioletUITheme.style_label(mae_lbl, 13, VioletUITheme.COL_TEXT_MAIN)
	_content_vbox.add_child(mae_lbl)

	var ev_pts: int = gs.get_evidence_score()
	gs.score_dinner = ev_pts

	var score_lbl := Label.new()
	score_lbl.text = "การ์ดหลักฐานที่วางได้: %d / 3 ใบ (ได้ +%d แต้มโต๊ะอาหาร)" % [ev_pts, ev_pts]
	VioletUITheme.style_label(score_lbl, 13, VioletUITheme.COL_TEXT_GOLD)
	_content_vbox.add_child(score_lbl)

	var done_btn := Button.new()
	done_btn.text = "เข้าสู่ชั่วโมงรอ (เตรียมไฟฉาย/สมุนไพร แล้วเดินไปที่ประตูเหล็กเพื่อเริ่มไคลแมกซ์)"
	VioletUITheme.apply_button_styles(done_btn, VioletUITheme.COL_BG_ACTIVE, VioletUITheme.COL_BORDER_BRASS)
	done_btn.pressed.connect(func() -> void:
		gs.set_flag("dinner_done", true)
		gs.reset_name_gauge()
		gs.restore_sanity(66.0 - gs.sanity if gs.sanity < 66.0 else 0.0)
		gs.set_day_phase(3, "waiting_hour", 20.5)
		if gs.has_method("save_checkpoint"):
			gs.save_checkpoint("res://scenes/scene_03_nii_photo_f1.tscn")
		_hide_all()
		i2_completed.emit()
	)
	_content_vbox.add_child(done_btn)


# ==============================================================================
# I3: 5-AXIS HANDWRITING MINIGAME (S05 Climax C)
# ==============================================================================

func open_i3_handwriting_minigame() -> void:
	_open_shell("I3 · เขียนชื่อ \"ปริม\" เคียง \"ปั้น\" (มินิเกมลายมือ 5 แกน)", false)

	var hint := Label.new()
	hint.text = "ปรับ 5 แกนให้ใกล้เคียงลายมือปริม (≥50%) แต่ห้ามซ้ำตัวอย่าง #1-#6 เกิน 95% (ภาพซ้อนจางคือลายมือแม่ #0 ห้ามลอก)"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	VioletUITheme.style_label(hint, 11, VioletUITheme.COL_TEXT_MUTED)
	_content_vbox.add_child(hint)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	_content_vbox.add_child(body)

	# Left: 5 Sliders
	var sliders_vbox := VBoxContainer.new()
	sliders_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sliders_vbox.add_theme_constant_override("separation", 4)
	body.add_child(sliders_vbox)

	var axis_names := ["หัวอักษร", "ความเอียง", "น้ำหนักเส้น", "ระยะห่าง", "หางตัวอักษร"]
	for i in range(5):
		var row := HBoxContainer.new()
		sliders_vbox.add_child(row)
		var lbl := Label.new()
		lbl.text = axis_names[i]
		lbl.custom_minimum_size = Vector2(90, 0)
		VioletUITheme.style_label(lbl, 12, VioletUITheme.COL_TEXT_MAIN)
		row.add_child(lbl)

		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 100.0
		sl.value = 30.0 + i * 8.0
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.value_changed.connect(_update_i3_preview)
		row.add_child(sl)
		_sliders.append(sl)

	# Right: Signature Canvas
	var canvas_panel := PanelContainer.new()
	canvas_panel.custom_minimum_size = Vector2(240, 170)
	canvas_panel.add_theme_stylebox_override("panel", VioletUITheme.make_panel_style(Color(0.92, 0.88, 0.78, 1.0), VioletUITheme.COL_BORDER_BRASS, 2, 2, 2))
	body.add_child(canvas_panel)

	var ref_lbl := Label.new()
	ref_lbl.text = "ผู้เขียน: ปริม (ลายมือแม่ #0)  &  ปั้น"
	ref_lbl.modulate = Color(0.5, 0.2, 0.2, 0.28)
	VioletUITheme.style_label(ref_lbl, 12, Color(0.3, 0.1, 0.1, 0.5))
	canvas_panel.add_child(ref_lbl)

	_hw_line = Line2D.new()
	_hw_line.width = 2.5
	_hw_line.default_color = Color(0.12, 0.09, 0.10, 1.0)
	_hw_line.position = Vector2(24, 95)
	canvas_panel.add_child(_hw_line)

	_hw_status_lbl = Label.new()
	_content_vbox.add_child(_hw_status_lbl)

	_hw_confirm_btn = Button.new()
	_hw_confirm_btn.text = "ยืนยันลายมือ (ขั้นที่ 2)"
	VioletUITheme.apply_button_styles(_hw_confirm_btn, VioletUITheme.COL_BG_ACTIVE, VioletUITheme.COL_BORDER_BRASS)
	_hw_confirm_btn.pressed.connect(_on_i3_confirm)
	_content_vbox.add_child(_hw_confirm_btn)

	_update_i3_preview(0.0)


func _eval_i3() -> Dictionary:
	var diff_sum := 0.0
	for i in range(5):
		diff_sum += absf(_sliders[i].value - TARGET_AXES[i])
	var accuracy := clampf(100.0 - (diff_sum / 5.0) * 1.4, 0.0, 100.0)

	var max_sim := 0.0
	for prof in SAMPLE_PROFILES:
		var p_diff := 0.0
		for i in range(5):
			p_diff += absf(_sliders[i].value - float(prof[i]))
		var sim := clampf(100.0 - (p_diff / 5.0), 0.0, 100.0)
		max_sim = maxf(max_sim, sim)

	var pts := 0
	if accuracy >= 90.0:
		pts = 3
	elif accuracy >= 70.0:
		pts = 2
	elif accuracy >= 50.0:
		pts = 1

	return {"accuracy": accuracy, "max_sim": max_sim, "points": pts}


func _update_i3_preview(_val: float) -> void:
	if _hw_line == null or _sliders.size() < 5:
		return
	var head := _sliders[0].value * 0.14
	var slant := (_sliders[1].value - 50.0) * 0.25
	var weight := 1.5 + (_sliders[2].value / 100.0) * 3.0
	var spacing := 14.0 + (_sliders[3].value / 100.0) * 18.0
	var tail := (_sliders[4].value / 100.0) * 26.0

	_hw_line.width = weight
	var pts := PackedVector2Array([
		Vector2(0, 0),
		Vector2(6 + slant, -10 - head),
		Vector2(14, 4),
		Vector2(14 + spacing, 4),
		Vector2(20 + spacing + slant, -18),
		Vector2(28 + spacing * 1.6, 4),
		Vector2(36 + spacing * 2.1 + tail, -22 - tail * 0.3),
	])
	_hw_line.points = pts

	var res := _eval_i3()
	var acc := float(res["accuracy"])
	var sim := float(res["max_sim"])
	var pts_val := int(res["points"])

	if sim > 95.0:
		_hw_status_lbl.text = "หลอดไฟแดงวูบ! ซ้ำตัวอย่าง %.0f%% (>95%%) — ปรับให้ต่างจากตัวอย่างเดิมก่อน" % sim
		VioletUITheme.style_label(_hw_status_lbl, 12, VioletUITheme.COL_TEXT_WARN)
		_hw_confirm_btn.disabled = true
	elif acc < 50.0:
		_hw_status_lbl.text = "ความแม่นยำ %.0f%% (ต้อง ≥ 50%% จึงจะยืนยันได้)" % acc
		VioletUITheme.style_label(_hw_status_lbl, 12, VioletUITheme.COL_TEXT_MUTED)
		_hw_confirm_btn.disabled = true
	else:
		_hw_status_lbl.text = "ความแม่นยำ %.0f%% (%d แต้ม) · ความซ้ำสูงสุด %.0f%% — พร้อมยืนยัน!" % [acc, pts_val, sim]
		VioletUITheme.style_label(_hw_status_lbl, 12, VioletUITheme.COL_TEXT_OK)
		_hw_confirm_btn.disabled = false


func _on_i3_confirm() -> void:
	var res := _eval_i3()
	var pts := int(res["points"])
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.score_handwriting = pts
		gs.set_flag("ritual_step2", true)
	if _sfx_player != null:
		_sfx_player.stream = SFX_DONE
		_sfx_player.play()
	_hide_all()
	i3_completed.emit(pts)


# ==============================================================================
# ENDING SCREEN
# ==============================================================================

func show_ending(ending_data: Dictionary) -> void:
	_open_shell(str(ending_data.get("title", "The Violet Hour")), false)
	var gs := get_node_or_null("/root/GameState")
	var free_count: int = int(gs.used_free_frames) if gs != null else 0
	var mem_count: int = gs.get_used_evidence_frames() if gs != null and gs.has_method("get_used_evidence_frames") else 0

	var score_lbl := Label.new()
	score_lbl.text = "คะแนนรวม: %d / 9 แต้ม  ·  อัลบั้มภาพอิสระ: %d / 25 เฟรม  ·  ความทรงจำ: %d / 10" % [int(ending_data.get("score", 0)), free_count, mem_count]
	VioletUITheme.style_label(score_lbl, 13, VioletUITheme.COL_TEXT_GOLD)
	_content_vbox.add_child(score_lbl)

	for line in ending_data.get("lines", []):
		var lbl := Label.new()
		lbl.text = "• " + str(line)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		VioletUITheme.style_label(lbl, 12, VioletUITheme.COL_TEXT_MAIN)
		_content_vbox.add_child(lbl)

	var btn := Button.new()
	btn.text = "จบการเดินทาง (กลับไปสำรวจต่อ)"
	VioletUITheme.apply_button_styles(btn, VioletUITheme.COL_BG_ACTIVE, VioletUITheme.COL_BORDER_BRASS)
	btn.pressed.connect(func() -> void:
		_hide_all()
		ending_closed.emit()
	)
	_content_vbox.add_child(btn)
