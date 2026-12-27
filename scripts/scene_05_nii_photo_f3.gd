extends StationWalkableScene
## Floor 3 red darkroom altar hall (`new_scenes/5.jpeg`) with breaker box, answering machine, and sketchbook.

@onready var red_glow: Polygon2D = $RoomGlow/AltarRedGlow
@onready var rain_bed_player: AudioStreamPlayer = $AudioAmbience/RainBedPlayer

var _glow_time: float = 0.0
var _fade_in: float = 0.0


func _on_scene_ready() -> void:
	if rain_bed_player != null:
		_ensure_loop_wav(rain_bed_player.stream)
		rain_bed_player.volume_db = -36.0
		if not rain_bed_player.playing:
			rain_bed_player.play()


func _on_scene_process(delta: float) -> void:
	_glow_time += delta
	if red_glow != null:
		red_glow.modulate.a = 0.85 + 0.18 * sin(_glow_time * 1.45)

	if _fade_in < 1.0:
		_fade_in = minf(1.0, _fade_in + delta * 1.1)
		if rain_bed_player != null:
			rain_bed_player.volume_db = lerpf(-36.0, -24.5, _fade_in)


func _on_custom_hotspot_triggered(spot: InspectHotspot) -> bool:
	if super._on_custom_hotspot_triggered(spot):
		return true
	var gs := get_node_or_null("/root/GameState")
	var gui := get_node_or_null("/root/GlobalUi")
	if gs == null or gui == null:
		return false

	if spot.hotspot_id == "yellow_sketchbook":
		if str(gs.climax_stage) == "C" and not gs.get_flag("ritual_step2"):
			gui.open_i3_handwriting_minigame()
			return true

	elif spot.hotspot_id == "answering_machine":
		if str(gs.climax_stage) == "C" and gs.get_flag("ritual_step2") and not gs.get_flag("ritual_step3"):
			_play_climax_c_tape_choice()
			return true

	elif spot.hotspot_id == "breaker_box":
		if str(gs.climax_stage) == "C" and gs.get_flag("ritual_step2") and gs.get_flag("ritual_step3"):
			var ending: Dictionary = gs.compute_ending()
			gs.set_day_phase(4, "ending", 6.2)
			gs.climax_stage = ""
			gui.show_ending(ending)
			return true

	return false


func _play_climax_c_tape_choice() -> void:
	var gs := get_node_or_null("/root/GameState")
	var gui := get_node_or_null("/root/GlobalUi")
	if gs == null or gui == null:
		return
	var ask_ui: Node = gui.get("ask_dialogue_ui")
	if ask_ui != null and not ask_ui.encounter_finished.is_connected(_on_tape_choice_done):
		ask_ui.encounter_finished.connect(_on_tape_choice_done)
	gui.start_ask_encounter({
		"speaker": "ปริม",
		"line": "\"ไม่เป็นไรนะพี่ เดี๋ยวหนูเอาไปให้ที่กรุงเทพฯ เอง... บอกแม่ด้วยนะว่าหนูไม่ได้โกรธใคร\"",
		"is_ghost": false,
		"new_lines": ["กด 'ขานรับ' เพื่อปล่อยให้เทปเล่นจนจบ (หรือ 'นิ่งเงียบ' เพื่อหยุดเทปก่อนจบ)"],
	})


func _on_tape_choice_done(result: String) -> void:
	var gs := get_node_or_null("/root/GameState")
	var gui := get_node_or_null("/root/GlobalUi")
	if gui != null:
		var ask_ui: Node = gui.get("ask_dialogue_ui")
		if ask_ui != null and ask_ui.encounter_finished.is_connected(_on_tape_choice_done):
			ask_ui.encounter_finished.disconnect(_on_tape_choice_done)
	if gs == null:
		return
	if result == "answered_human":
		gs.set_flag("full_tape", true)
		gs.status_message_requested.emit("แม่ณีได้ยินคำพูดสุดท้ายของปริม! ไปที่ตู้เบรกเกอร์เพื่อปิดไฟแดง (ขั้นที่ 3)")
	else:
		gs.set_flag("full_tape", false)
		gs.status_message_requested.emit("เทปถูกหยุดกลางคัน... ไปที่ตู้เบรกเกอร์เพื่อดูผลลัพธ์")
	gs.set_flag("ritual_step3", true)
