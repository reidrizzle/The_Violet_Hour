extends CanvasLayer

const SFX_OPEN: AudioStream = preload("res://assets/audio/sfx/cloth_camera_01.wav")
const SFX_CLOSE: AudioStream = preload("res://assets/audio/sfx/cloth_camera_02.wav")

var _is_open_state: bool = false
var _is_transitioning: bool = false
var _tween: Tween = null

var _dimmer: ColorRect
var _bag_panel: PanelContainer
var _frames_total_lbl: Label
var _frames_ev_lbl: Label
var _frames_free_lbl: Label
var _frames_end_lbl: Label
var _rolls_container: VBoxContainer
var _close_btn: Button
var _sfx_player: AudioStreamPlayer


func _ready() -> void:
	layer = 22
	_build_ui()
	_connect_signals()
	_apply_accessibility()
	_refresh()
	_is_open_state = false
	_dimmer.visible = false
	_bag_panel.visible = false


func _build_ui() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = &"SFX"
	_sfx_player.volume_db = -11.0
	add_child(_sfx_player)

	_dimmer = ColorRect.new()
	_dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dimmer.color = Color(0.02, 0.015, 0.025, 0.52)
	_dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dimmer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dimmer.add_child(center)

	_bag_panel = PanelContainer.new()
	_bag_panel.name = "BagPanel"
	_bag_panel.custom_minimum_size = Vector2(460, 310)
	_bag_panel.pivot_offset = Vector2(230, 0) # Top-hinged flap pivot
	_bag_panel.add_theme_stylebox_override("panel", VioletUITheme.make_panel_style(VioletUITheme.COL_BG_DARK, VioletUITheme.COL_BORDER_BRASS, 2, 3, 8))
	center.add_child(_bag_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_bag_panel.add_child(vbox)

	# Header
	var header := HBoxContainer.new()
	vbox.add_child(header)

	var title := Label.new()
	title.text = "กระเป๋ากล้อง & สถานะฟิล์ม (36 เฟรม)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	VioletUITheme.style_label(title, 15, VioletUITheme.COL_TEXT_GOLD)
	header.add_child(title)

	_close_btn = Button.new()
	_close_btn.text = "ปิด [C]"
	_close_btn.custom_minimum_size = Vector2(68, 24)
	VioletUITheme.apply_button_styles(_close_btn)
	_close_btn.pressed.connect(close)
	header.add_child(_close_btn)

	# 36-Frame Budget Card
	var budget_panel := PanelContainer.new()
	budget_panel.add_theme_stylebox_override("panel", VioletUITheme.make_panel_style(VioletUITheme.COL_BG_CARD, VioletUITheme.COL_BORDER_DIM, 1, 2, 2))
	vbox.add_child(budget_panel)

	var budget_vbox := VBoxContainer.new()
	budget_vbox.add_theme_constant_override("separation", 4)
	budget_panel.add_child(budget_vbox)

	_frames_total_lbl = Label.new()
	budget_vbox.add_child(_frames_total_lbl)

	var split_row := HBoxContainer.new()
	split_row.add_theme_constant_override("separation", 12)
	budget_vbox.add_child(split_row)

	_frames_ev_lbl = Label.new()
	_frames_ev_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split_row.add_child(_frames_ev_lbl)

	_frames_free_lbl = Label.new()
	_frames_free_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split_row.add_child(_frames_free_lbl)

	_frames_end_lbl = Label.new()
	_frames_end_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split_row.add_child(_frames_end_lbl)

	# Film Rolls R1-R4
	var rolls_hdr := Label.new()
	rolls_hdr.text = "ม้วนฟิล์มเก่าสำหรับล้างที่โต๊ะไฟ (R1-R4) — ไม่กินช่องคลัง"
	VioletUITheme.style_label(rolls_hdr, 12, VioletUITheme.COL_TEXT_MUTED)
	vbox.add_child(rolls_hdr)

	_rolls_container = VBoxContainer.new()
	_rolls_container.add_theme_constant_override("separation", 5)
	vbox.add_child(_rolls_container)


func _connect_signals() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	if gs.has_signal("film_state_changed") and not gs.film_state_changed.is_connected(_refresh):
		gs.film_state_changed.connect(_refresh)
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
	if _bag_panel != null:
		_bag_panel.self_modulate.a = opacity
	VioletUITheme.style_label(_frames_total_lbl, 13, VioletUITheme.COL_TEXT_GOLD, t_scale)
	VioletUITheme.style_label(_frames_ev_lbl, 12, VioletUITheme.COL_TEXT_MAIN, t_scale)
	VioletUITheme.style_label(_frames_free_lbl, 12, VioletUITheme.COL_TEXT_MAIN, t_scale)
	VioletUITheme.style_label(_frames_end_lbl, 12, VioletUITheme.COL_TEXT_WARN, t_scale)


func open() -> void:
	if _is_transitioning or _is_open_state:
		return
	_is_open_state = true
	_refresh()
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


func _animate(opening: bool) -> void:
	_is_transitioning = true
	if _tween != null and _tween.is_valid():
		_tween.kill()

	var gs := get_node_or_null("/root/GameState")
	var dur := VioletUITheme.get_anim_duration(0.18, gs)

	if _sfx_player != null:
		_sfx_player.stream = SFX_OPEN if opening else SFX_CLOSE
		_sfx_player.play()

	if opening:
		_dimmer.visible = true
		_bag_panel.visible = true
		_bag_panel.pivot_offset = Vector2(_bag_panel.size.x * 0.5, 0.0)
		_dimmer.modulate.a = 0.0
		_bag_panel.scale = Vector2(0.96, 0.25)
		_bag_panel.modulate.a = 0.0

		_tween = create_tween().set_parallel(true)
		_tween.tween_property(_dimmer, "modulate:a", 1.0, dur)
		_tween.tween_property(_bag_panel, "modulate:a", 1.0, dur)
		_tween.tween_property(_bag_panel, "scale", Vector2.ONE, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await _tween.finished
		_is_transitioning = false
		if _close_btn != null:
			_close_btn.grab_focus()
	else:
		_tween = create_tween().set_parallel(true)
		_tween.tween_property(_dimmer, "modulate:a", 0.0, dur)
		_tween.tween_property(_bag_panel, "modulate:a", 0.0, dur)
		_tween.tween_property(_bag_panel, "scale", Vector2(0.96, 0.25), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await _tween.finished
		_dimmer.visible = false
		_bag_panel.visible = false
		_bag_panel.scale = Vector2.ONE
		_is_transitioning = false


func _refresh() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return

	var ev_used: int = gs.get_used_evidence_frames() if gs.has_method("get_used_evidence_frames") else 0
	var free_rem: int = gs.get_remaining_free_frames() if gs.has_method("get_remaining_free_frames") else 25
	var tot_rem: int = gs.get_total_remaining_frames() if gs.has_method("get_total_remaining_frames") else 36
	var end_used: bool = bool(gs.ending_frame_used) if "ending_frame_used" in gs else false

	_frames_total_lbl.text = "ฟิล์มม้วนใหม่ 36 เฟรม · คงเหลือ %d / 36 เฟรม (ส่องกล้องไม่เสียฟิล์ม)" % tot_rem
	_frames_ev_lbl.text = "หลักฐาน: %d / 10" % ev_used
	_frames_free_lbl.text = "ถ่ายอิสระ: เหลือ %d / 25" % free_rem
	_frames_end_lbl.text = "เฟรมที่ 36: %s" % ("ใช้แล้ว" if end_used else "ล็อก (ฉากจบ)")

	for child in _rolls_container.get_children():
		child.queue_free()

	var rolls: Dictionary = gs.film_rolls if "film_rolls" in gs else {}
	var t_scale: float = float(gs.ui_text_scale) if "ui_text_scale" in gs else 1.0

	for rid in ["R1", "R2", "R3", "R4"]:
		var info: Dictionary = rolls.get(rid, {})
		var status := str(info.get("status", "uncollected"))

		var row_panel := PanelContainer.new()
		row_panel.add_theme_stylebox_override("panel", VioletUITheme.make_panel_style(VioletUITheme.COL_BG_SLOT, VioletUITheme.COL_BORDER_DIM, 1, 2, 1))
		_rolls_container.add_child(row_panel)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row_panel.add_child(row)

		var icon_rect := TextureRect.new()
		icon_rect.custom_minimum_size = Vector2(28, 28)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var icon_path := str(info.get("icon_path", ""))
		if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
			icon_rect.texture = load(icon_path) as Texture2D
		if status == "uncollected":
			icon_rect.modulate = Color(0.35, 0.35, 0.35, 0.6)
		row.add_child(icon_rect)

		var name_lbl := Label.new()
		name_lbl.text = "%s · %s" % [rid, str(info.get("name", rid))]
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		VioletUITheme.style_label(name_lbl, 12, VioletUITheme.COL_TEXT_MAIN if status != "uncollected" else VioletUITheme.COL_TEXT_MUTED, t_scale)
		row.add_child(name_lbl)

		var status_lbl := Label.new()
		match status:
			"developed":
				status_lbl.text = "ล้างแล้ว"
				VioletUITheme.style_label(status_lbl, 11, VioletUITheme.COL_TEXT_OK, t_scale)
			"collected":
				status_lbl.text = "รอล้างที่ I1"
				VioletUITheme.style_label(status_lbl, 11, VioletUITheme.COL_TEXT_GOLD, t_scale)
			_:
				status_lbl.text = "ยังไม่พบ"
				VioletUITheme.style_label(status_lbl, 11, VioletUITheme.COL_TEXT_MUTED, t_scale)
		row.add_child(status_lbl)
