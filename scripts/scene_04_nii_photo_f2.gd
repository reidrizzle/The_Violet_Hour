extends StationWalkableScene
## Floor 2 darkroom lab and bedroom (`new_scenes/4.jpeg`) linking Floor 1 and Floor 3 stairs.

@onready var window_shaft: Polygon2D = $RoomGlow/WindowSunlightShaft
@onready var breeze_bed_player: AudioStreamPlayer = $AudioAmbience/BreezeBedPlayer

var _glow_time: float = 0.0
var _fade_in: float = 0.0


func _on_scene_ready() -> void:
	if breeze_bed_player != null:
		_ensure_loop_wav(breeze_bed_player.stream)
		breeze_bed_player.volume_db = -36.0
		if not breeze_bed_player.playing:
			breeze_bed_player.play()
	var gs := get_node_or_null("/root/GameState")
	if gs != null and str(gs.climax_stage) == "B":
		call_deferred("_start_climax_b")


func _on_custom_hotspot_triggered(spot: InspectHotspot) -> bool:
	if super._on_custom_hotspot_triggered(spot):
		return true
	var gs := get_node_or_null("/root/GameState")
	var gui := get_node_or_null("/root/GlobalUi")
	if gs == null or gui == null:
		return false

	if spot.hotspot_id == "film_developing_lab":
		gui.open_i1_film_lab()
		return true

	elif spot.hotspot_id == "tape_repair_table":
		if gs.has_item("T1") and not gs.get_flag("tape_repaired"):
			gs.set_flag("tape_repaired", true)
			gui.show_status_toast("ซ่อมเทป T1 ที่โต๊ะซ่อมสำเร็จ! นำกลับไปใส่เครื่องที่ชั้น 3")
			return true

	elif spot.hotspot_id == "bedroom_and_incense":
		if gs.sanity < 66.0:
			gs.restore_sanity(66.0 - gs.sanity)
		if int(gs.current_day) < 3:
			gs.advance_to_next_day()
			return true
		gui.show_status_toast("จุดพักรมควัน SM3: ค่าสติ %d%%" % int(round(gs.sanity)))
		return true

	return false


func _start_climax_b() -> void:
	var gui := get_node_or_null("/root/GlobalUi")
	var gs := get_node_or_null("/root/GameState")
	if gui == null or gs == null:
		return
	var ask_ui: Node = gui.get("ask_dialogue_ui")
	if ask_ui != null and not ask_ui.encounter_finished.is_connected(_on_climax_b_done):
		ask_ui.encounter_finished.connect(_on_climax_b_done)
	gui.start_ask_encounter({
		"speaker": "แม่ณี",
		"line": "[ติ๊ด — เสียงจากชั้น 3] \"ปั้น กินข้าวสิลูก...\" (ชั้น 3 ไม่มีหม้อหุงข้าว!)",
		"repeat_line": "[ติ๊ด] \"ปั้น กินข้าวสิลูก...\"",
		"is_ghost": true,
		"climax_a": false,
		"time_limit": 15.0,
	})


func _on_climax_b_done(result: String) -> void:
	var gui := get_node_or_null("/root/GlobalUi")
	var gs := get_node_or_null("/root/GameState")
	if gui != null:
		var ask_ui: Node = gui.get("ask_dialogue_ui")
		if ask_ui != null and ask_ui.encounter_finished.is_connected(_on_climax_b_done):
			ask_ui.encounter_finished.disconnect(_on_climax_b_done)
	if gs == null or str(gs.climax_stage) != "B":
		return
	if result == "timeout" or result == "answered_ghost":
		gs.status_message_requested.emit("ไม่ทัน! แม่เดินถึงปลายบันได — เสียเกจชื่อ 1 ขีด")
		gs.damage_name_gauge(1)
		if int(gs.name_gauge) > 0:
			call_deferred("_start_climax_b")
	else:
		gs.climax_stage = "C"
		gs.status_message_requested.emit("ผ่านช่วง B! สายสิญจน์กันผีไว้ข้างนอก — เข้าสู่ห้องมืดชั้น 3 (ช่วง C)")
		var router := get_node_or_null("/root/SceneRouter")
		if router != null:
			router.transition_to_scene("res://scenes/scene_05_nii_photo_f3.tscn", Vector2(315.0, 1345.0), true)


func _on_scene_process(delta: float) -> void:
	_glow_time += delta
	if window_shaft != null:
		window_shaft.color.a = 0.042 + 0.012 * sin(_glow_time * 0.65)

	if _fade_in < 1.0:
		_fade_in = minf(1.0, _fade_in + delta * 1.1)
		if breeze_bed_player != null:
			breeze_bed_player.volume_db = lerpf(-36.0, -24.0, _fade_in)
