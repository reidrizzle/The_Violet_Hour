extends Node

signal time_period_changed(night_mode: bool, instant: bool)
signal inventory_changed
signal held_item_changed(item_data: Variant, slot_number: int)
signal hand_slots_changed(slot_number: int, item_data: Variant)
signal evidence_changed
signal book_memory_changed
signal handwriting_changed
signal film_state_changed
signal sanity_changed(new_sanity: float, delta: float)
signal flashlight_changed(is_on: bool, allowed: bool)
signal dialogue_active_changed(active: bool)
signal accessibility_changed
signal status_message_requested(message: String)
signal day_changed(day: int, phase: String)
signal name_gauge_changed(strokes: int)
signal ghost_steps_changed(steps: int)
signal camera_raised_changed(raised: bool)
signal story_flags_changed
signal fail_state_triggered

const MAX_INVENTORY_SLOTS: int = 8
const MAX_HERB_STACK: int = 2
const MAX_HERB_TOTAL: int = 4
const HERB_SANITY_RESTORE: float = 33.0
const MAX_SANITY: float = 100.0
const MAX_EVIDENCE_FRAMES: int = 10
const MAX_FREE_FRAMES: int = 25

@export_range(0.0, 23.99, 0.05) var start_hour: float = 17.5
@export var seconds_per_real_sec: float = 60.0
@export_range(0.0, 24.0, 0.1) var night_start_hour: float = 19.8
@export_range(0.0, 24.0, 0.1) var day_start_hour: float = 5.5

var game_seconds: float = 0.0:
	set(value):
		game_seconds = maxf(0.0, value)
		current_hour = fposmod(game_seconds / 3600.0, 24.0)

var current_hour: float = 17.5
var _last_night_state: bool = false

# --- Inventory (8 slots max, GDD 5.7) ---
var _inventory_slots: Array[Dictionary] = []
var hand_slots: Dictionary = {} # slot_number (1..8) -> Dictionary
var held_item: Variant = null
var held_slot: int = 0

# --- Film Rolls R1-R4 & 36-Frame Budget (GDD 5.4, 9.1) ---
var film_rolls: Dictionary = {
	"R1": {"id": "R1", "name": "ม้วนฟิล์มของปั้น (ตลับเก่า)", "desc": "ตลับฟิล์มเก่าที่ไม่เคยล้างมา 5 ปี ต้องล้างเป็นม้วนสุดท้าย", "status": "collected", "evidence_id": "E0", "icon_path": "res://assets/ui/Film/FilmPun01.png"},
	"R2": {"id": "R2", "name": "ม้วนฟิล์มป้าศรี", "desc": "ม้วนฟิล์มจากป้าศรี — ล้างได้ที่โต๊ะไฟชั้น 2", "status": "uncollected", "evidence_id": "E1", "icon_path": "res://assets/ui/Film/FilmSri01.png"},
	"R3": {"id": "R3", "name": "ม้วนฟิล์มลุงชิต", "desc": "ม้วนฟิล์มคืนฝนตก 21:05 จากลุงชิต — ล้างได้ที่โต๊ะไฟชั้น 2", "status": "uncollected", "evidence_id": "E2", "icon_path": "res://assets/ui/Film/FilmChit01.png"},
	"R4": {"id": "R4", "name": "ม้วนฟิล์มของปริม", "desc": "ฟิล์มจากกล้องของปริมที่ลุงชิตเก็บไว้ 5 ปี", "status": "uncollected", "evidence_id": "E3", "icon_path": "res://assets/ui/Film/FilmPrim01.png"},
}
var used_free_frames: int = 0
var free_photos: Array[Dictionary] = []
var ending_frame_used: bool = false
var collected_herb_ids: Dictionary = {} # H1..H4 -> true

# --- Codex Data: Memories (M01-M10), Evidence (E1-E3), Handwriting (#1-#6 + #0) ---
var _evidence_items: Array[Dictionary] = []
var _book_memory_items: Array[Dictionary] = []
var _handwriting_items: Array[Dictionary] = []

# --- Sanity & Flashlight ---
var sanity: float = 100.0
var flashlight_on: bool = false
var dark_zone_active: bool = false

# --- Dialogue / Subtitle Auto-Hide ---
var dialogue_active: bool = false

# --- Accessibility (GDD 8.2) ---
var ui_text_scale: float = 1.0 # S=0.88, M=1.0, L=1.16
var ui_panel_opacity: float = 0.92
var reduce_motion: bool = false

# --- 3-Day Story Progression, Name Gauge & Climax (GDD 3, 5, 6, 10) ---
var current_day: int = 1
var day_phase: String = "afternoon" # afternoon, dusk, night, morning, evening, waiting_hour, midnight, ending
var name_gauge: int = 3 # 3 strokes of "ปั้น" (tone -> vowel -> consonant)
var ghost_steps: int = 0 # 0..5 during Climax A / Day 3 night hunt
var camera_raised: bool = false
var climax_stage: String = "" # "", "A", "B", "C"
var clicked_shadow_warned_day3: bool = false

var score_dinner: int = 0 # 0..3 (I2)
var score_handwriting: int = 0 # 0..3 (I3)

var story_flags: Dictionary = {
	"pa_sri_rule": false,
	"lung_chit_joke": false,
	"mae_nee_day1": false,
	"night1_practice": false,
	"night2_practice": false,
	"tape_repaired": false,
	"ritual_step1": false,
	"ritual_step2": false,
	"ritual_step3": false,
	"confess": false,
	"full_tape": false,
	"dinner_done": false,
	"e0_developed": false,
}
var prim_first_reply: String = ""


func _ready() -> void:
	game_seconds = fposmod(start_hour, 24.0) * 3600.0
	var gc := get_node_or_null("/root/GameClock")
	if gc != null and gc.has_signal("time_period_changed"):
		if not gc.time_period_changed.is_connected(_on_game_clock_period_changed):
			gc.time_period_changed.connect(_on_game_clock_period_changed)
	_last_night_state = is_night_time()
	_sync_film_box_slot(false)
	time_period_changed.emit(_last_night_state, true)


func _on_game_clock_period_changed(night_mode: bool, instant: bool) -> void:
	_last_night_state = night_mode
	time_period_changed.emit(night_mode, instant)
	if flashlight_on and not can_use_flashlight():
		set_flashlight(false)


func _process(delta: float) -> void:
	if get_node_or_null("/root/GameClock") != null:
		return
	if seconds_per_real_sec > 0.0 and delta > 0.0:
		advance_seconds(delta * seconds_per_real_sec)


func advance_seconds(sec: float) -> void:
	if sec <= 0.0:
		return
	game_seconds += sec
	_sync_night_state(false)


func set_hour(hour: float, instant_audio: bool = true) -> void:
	game_seconds = fposmod(hour, 24.0) * 3600.0
	_sync_night_state(instant_audio)


func get_current_hour() -> float:
	return current_hour


func is_night_time() -> bool:
	var gc := get_node_or_null("/root/GameClock")
	if gc != null and gc.has_method("is_night_time"):
		return bool(gc.call("is_night_time"))
	if is_equal_approx(night_start_hour, day_start_hour):
		return false
	if night_start_hour > day_start_hour:
		return current_hour >= night_start_hour or current_hour < day_start_hour
	return current_hour >= night_start_hour and current_hour < day_start_hour


func get_time_string() -> String:
	var total_minutes := int(floor(current_hour * 60.0)) % (24 * 60)
	var hh := int(float(total_minutes) / 60.0)
	var mm := total_minutes % 60
	return "%02d:%02d" % [hh, mm]


func get_formatted_time() -> String:
	return get_time_string()


func _sync_night_state(instant: bool) -> void:
	var now_night := is_night_time()
	if now_night != _last_night_state or instant:
		_last_night_state = now_night
		time_period_changed.emit(now_night, instant)
		if flashlight_on and not can_use_flashlight():
			set_flashlight(false)


# ==============================================================================
# 1. INVENTORY (8 Slots max, GDD 5.7)
# ==============================================================================

func has_item(item_id: String) -> bool:
	if item_id in film_rolls:
		return str(film_rolls[item_id].get("status", "uncollected")) != "uncollected"
	if item_id in ["H1", "H2", "H3", "H4"]:
		return collected_herb_ids.has(item_id)
	for slot in _inventory_slots:
		if str(slot.get("id", "")) == item_id:
			return true
	return false


func add_item(item_data: Dictionary) -> bool:
	var item_id := str(item_data.get("id", "")).strip_edges()
	if item_id.is_empty():
		return false

	# Film rolls R1-R4 group into 1 slot ("film_box")
	if item_id in film_rolls:
		return collect_film_roll(item_id)

	# Herbs H1-H4 stack up to 2 per slot, max 4 total (2 slots)
	if item_id == "herb" or item_id in ["H1", "H2", "H3", "H4"]:
		return _add_herb(item_id, item_data)

	if has_item(item_id):
		return false

	if _inventory_slots.size() >= MAX_INVENTORY_SLOTS:
		status_message_requested.emit("กระเป๋าเต็มแล้ว (สูงสุด 8 ช่อง)")
		return false

	var entry := item_data.duplicate(true)
	entry["count"] = int(entry.get("count", 1))
	entry["max_stack"] = int(entry.get("max_stack", 1))
	if not entry.has("icon") or entry["icon"] == null:
		entry["icon"] = _load_default_icon_for_id(item_id)
	_inventory_slots.append(entry)
	var slot_num := _inventory_slots.size()
	hand_slots[slot_num] = entry.duplicate(true)
	inventory_changed.emit()
	hand_slots_changed.emit(slot_num, hand_slots[slot_num])
	return true


func _add_herb(herb_id: String, item_data: Dictionary) -> bool:
	if herb_id in ["H1", "H2", "H3", "H4"] and collected_herb_ids.has(herb_id):
		return false
	if get_total_herb_count() >= MAX_HERB_TOTAL:
		status_message_requested.emit("พกสมุนไพรได้สูงสุด 4 ชิ้น (2 ช่อง)")
		return false

	if herb_id in ["H1", "H2", "H3", "H4"]:
		collected_herb_ids[herb_id] = true

	# Try stacking into an existing herb slot with count < MAX_HERB_STACK
	for i in range(_inventory_slots.size()):
		var slot := _inventory_slots[i]
		if str(slot.get("id", "")) == "herb" and int(slot.get("count", 0)) < MAX_HERB_STACK:
			slot["count"] = int(slot.get("count", 0)) + 1
			_inventory_slots[i] = slot
			hand_slots[i + 1] = slot.duplicate(true)
			inventory_changed.emit()
			hand_slots_changed.emit(i + 1, hand_slots[i + 1])
			return true

	if _inventory_slots.size() >= MAX_INVENTORY_SLOTS:
		status_message_requested.emit("กระเป๋าเต็มแล้ว (สูงสุด 8 ช่อง)")
		return false

	var herb_icon: Texture2D = item_data.get("icon", null) as Texture2D
	if herb_icon == null:
		herb_icon = _load_default_icon_for_id("herb")

	var new_slot := {
		"id": "herb",
		"name": str(item_data.get("name", "สมุนไพรรมควัน")),
		"desc": str(item_data.get("desc", "สมุนไพรแห้งกลิ่นอุ่น ใช้สูดดมเพื่อฟื้นค่าสติ +33% ต่อชิ้น")),
		"icon": herb_icon,
		"count": 1,
		"max_stack": MAX_HERB_STACK,
		"usable": true,
		"category": "consumable",
	}
	_inventory_slots.append(new_slot)
	var slot_num := _inventory_slots.size()
	hand_slots[slot_num] = new_slot.duplicate(true)
	inventory_changed.emit()
	hand_slots_changed.emit(slot_num, hand_slots[slot_num])
	return true


func get_total_herb_count() -> int:
	var total := 0
	for slot in _inventory_slots:
		if str(slot.get("id", "")) == "herb":
			total += int(slot.get("count", 0))
	return total


func use_inventory_slot(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= _inventory_slots.size():
		return false
	var slot := _inventory_slots[slot_index]
	var item_id := str(slot.get("id", ""))

	if item_id == "herb":
		if sanity >= MAX_SANITY:
			status_message_requested.emit("ค่าสติยังเต็มอยู่ (100%)")
			return false
		restore_sanity(HERB_SANITY_RESTORE)
		var new_count := int(slot.get("count", 1)) - 1
		if new_count <= 0:
			_inventory_slots.remove_at(slot_index)
			_rebuild_hand_slots()
		else:
			slot["count"] = new_count
			_inventory_slots[slot_index] = slot
			hand_slots[slot_index + 1] = slot.duplicate(true)
		inventory_changed.emit()
		status_message_requested.emit("ใช้สมุนไพรรมควัน ฟื้นค่าสติ +33%% (ปัจจุบัน %d%%)" % int(round(sanity)))
		return true

	if item_id == "flashlight":
		var ok := toggle_flashlight()
		if not ok and not can_use_flashlight():
			status_message_requested.emit("ไฟฉายใช้ได้เฉพาะในสภาวะมืดหรือช่วงกลางคืน")
		return ok

	if item_id == "film_box":
		status_message_requested.emit("เปิดกระเป๋ากล้อง (C) เพื่อดูสถานะฟิล์ม R1-R4")
		return true

	# Equip / hold story item
	set_held_item(slot, slot_index + 1)
	status_message_requested.emit("ถือ %s" % str(slot.get("name", item_id)))
	return true


func _rebuild_hand_slots() -> void:
	hand_slots.clear()
	for i in range(_inventory_slots.size()):
		hand_slots[i + 1] = _inventory_slots[i].duplicate(true)


func get_all_items() -> Array:
	return _inventory_slots.duplicate(true)


func get_inventory_slot_count() -> int:
	return _inventory_slots.size()


func set_hand_slot(slot_number: int, item_data: Dictionary) -> void:
	if slot_number < 1 or slot_number > MAX_INVENTORY_SLOTS:
		return
	var copied := item_data.duplicate(true)
	hand_slots[slot_number] = copied
	hand_slots_changed.emit(slot_number, copied)


func get_hand_slot_item(slot_number: int) -> Dictionary:
	var found: Variant = hand_slots.get(slot_number, null)
	if found is Dictionary:
		return (found as Dictionary).duplicate(true)
	return {}


func set_held_item(item_data: Variant, slot_number: int) -> void:
	held_item = item_data
	held_slot = slot_number
	held_item_changed.emit(held_item, held_slot)


func get_held_item() -> Variant:
	return held_item


# ==============================================================================
# 2. CAMERA BAG & FILM ROLLS (36 Frames: 10 Evidence + 25 Free + 1 Ending)
# ==============================================================================

func collect_film_roll(roll_id: String) -> bool:
	if not film_rolls.has(roll_id):
		return false
	var info: Dictionary = film_rolls[roll_id]
	if str(info.get("status", "uncollected")) != "uncollected":
		return false
	info["status"] = "collected"
	film_rolls[roll_id] = info
	_sync_film_box_slot(true)
	film_state_changed.emit()
	return true


func develop_film_roll(roll_id: String) -> bool:
	if not film_rolls.has(roll_id):
		return false
	var info: Dictionary = film_rolls[roll_id]
	if str(info.get("status", "uncollected")) == "uncollected":
		return false
	info["status"] = "developed"
	film_rolls[roll_id] = info
	_sync_film_box_slot(true)
	film_state_changed.emit()

	var ev_id := str(info.get("evidence_id", ""))
	if ev_id in ["E1", "E2", "E3"]:
		unlock_evidence_by_id(ev_id)
	return true


func _sync_film_box_slot(emit_signal_flag: bool) -> void:
	var collected_names: Array[String] = []
	var collected_count := 0
	for rid in ["R1", "R2", "R3", "R4"]:
		var st := str(film_rolls[rid].get("status", "uncollected"))
		if st != "uncollected":
			collected_count += 1
			var tag := "%s(%s)" % [rid, "ล้างแล้ว" if st == "developed" else "รอล้าง"]
			collected_names.append(tag)

	var desc_text := "กล่องเก็บตลับฟิล์ม R1-R4 (รวม 1 ช่อง)\n" + ", ".join(collected_names)
	var box_index := -1
	for i in range(_inventory_slots.size()):
		if str(_inventory_slots[i].get("id", "")) == "film_box":
			box_index = i
			break

	if box_index == -1:
		var box_entry := {
			"id": "film_box",
			"name": "กล่องม้วนฟิล์ม R1-R4",
			"desc": desc_text,
			"icon": _load_default_icon_for_id("film_box"),
			"count": collected_count,
			"max_stack": 4,
			"usable": true,
			"category": "film",
		}
		_inventory_slots.insert(0, box_entry)
		_rebuild_hand_slots()
	else:
		_inventory_slots[box_index]["desc"] = desc_text
		_inventory_slots[box_index]["count"] = collected_count
		hand_slots[box_index + 1] = _inventory_slots[box_index].duplicate(true)

	if emit_signal_flag:
		inventory_changed.emit()


func get_used_evidence_frames() -> int:
	return _book_memory_items.size()


func get_remaining_free_frames() -> int:
	return maxi(0, MAX_FREE_FRAMES - used_free_frames)


func get_total_remaining_frames() -> int:
	var ev_rem := maxi(0, MAX_EVIDENCE_FRAMES - get_used_evidence_frames())
	var free_rem := get_remaining_free_frames()
	var end_rem := 0 if ending_frame_used else 1
	return ev_rem + free_rem + end_rem


func consume_free_frame(photo_meta: Dictionary = {}) -> bool:
	if used_free_frames >= MAX_FREE_FRAMES:
		status_message_requested.emit("ฟิล์มถ่ายอิสระครบ 25 เฟรมแล้ว")
		return false
	used_free_frames += 1
	if not photo_meta.is_empty():
		free_photos.append(photo_meta.duplicate(true))
	film_state_changed.emit()
	return true


# ==============================================================================
# 3. CODEX: MEMORY (M01-M10), EVIDENCE (E1-E3), HANDWRITING (#1-#6 + #0)
# ==============================================================================

func get_memory_catalog() -> Array[Dictionary]:
	return [
		{"id": "M01", "spot": "F01", "name": "M01 · ปลายชานชาลา (20:42)", "where": "S01 x ≈ 1400 · วัน 1-2", "desc": "จุดที่ปริมยืนถือสมุดปกเหลืองตอนรถไฟกำลังเคลื่อนออกจากชานชาลา", "icon_path": "res://assets/ui/Mhistory/M01.png"},
		{"id": "M02", "spot": "F02", "name": "M02 · กระจกนูนสามแพร่ง", "where": "S02 x ≈ 700 · คืนวัน 1-2 / โพล้เพล้วัน 3", "desc": "เงาปริมชี้ไปที่หลอดไฟสีแดงชั้น 3 ผ่านกระจกนูนบานร้าว", "icon_path": "res://assets/ui/Mhistory/M02.png"},
		{"id": "M03", "spot": "F03", "name": "M03 · รางเปียกและริบบิ้นเหลือง", "where": "S02 x ≈ 2150 · วัน 1-2", "desc": "รางรถไฟเปียกฝนกับริบบิ้นสีเหลืองในคืนเกิดเหตุเวลา 21:05", "icon_path": "res://assets/ui/Mhistory/M03.png"},
		{"id": "M04", "spot": "F04", "name": "M04 · ตู้โทรศัพท์ปากซอย (20:36)", "where": "S02 x ≈ 1200 · วัน 1-2", "desc": "จุดที่ปริมโทรเข้าเบอร์ร้านเป็นครั้งแรก: 'พี่ปั้น... รอหนูก่อน'", "icon_path": "res://assets/ui/Mhistory/M04.png"},
		{"id": "M05", "spot": "F05", "name": "M05 · รูปครอบครัว 3 คน", "where": "S03 x ≈ 850 · วัน 1-2", "desc": "ภาพถ่ายครอบครัวที่ปริมยืนตรงกลาง ความเชื่อที่แม่ไม่เคยลืม", "icon_path": "res://assets/ui/Mhistory/M05.png"},
		{"id": "M06", "spot": "F06", "name": "M06 · โทรศัพท์บ้าน", "where": "S03 x ≈ 600 · วัน 1-2", "desc": "กริ่งโทรศัพท์ที่มีเงาพร่าในคืนเกิดเหตุ", "icon_path": "res://assets/ui/Mhistory/M06.png"},
		{"id": "M07", "spot": "F07", "name": "M07 · หม้อหุงข้าวชั้น 1", "where": "S03 x ≈ 1150 · วัน 1-3", "desc": "ไม่มีเงาพร่า — เสียง 'ติ๊ด' ของจริงมีเฉพาะชั้น 1 เท่านั้น", "icon_path": "res://assets/ui/Mhistory/M07.png"},
		{"id": "M08", "spot": "F08", "name": "M08 · หน้านิทานแรกของปริม", "where": "S04 x ≈ 900 · วัน 2", "desc": "สมุดสเก็ตช์เก่าในห้องนอนปริม หน้าปกเขียนชื่อผู้เขียนร่วมค้างไว้", "icon_path": "res://assets/ui/Mhistory/M08.png"},
		{"id": "M09", "spot": "F09", "name": "M09 · ช่องบันไดชั้น 2", "where": "S04 x ≈ 1050 · วัน 1-3", "desc": "เงาพร่าที่ต้นเสียงฝีเท้าบริเวณทางขึ้นชั้น 3", "icon_path": "res://assets/ui/Mhistory/M09.png"},
		{"id": "M10", "spot": "F10", "name": "M10 · กระจกเงาห้องมืดชั้น 3", "where": "S05 x ≈ 400 · ตั้งแต่วัน 2 โพล้เพล้", "desc": "เงาสะท้อนของปริมในกระจกภายใต้แสงหลอดไฟสีแดง", "icon_path": "res://assets/ui/Mhistory/M10.png"},
	]


func get_evidence_catalog() -> Array[Dictionary]:
	return [
		{"id": "E1", "roll_id": "R2", "name": "E1 · ภาพพิธีขอขมา (ม้วนป้าศรี)", "desc": "ภาพพิธีขอขมาที่ทางสามแพร่งเช้าวันรุ่งขึ้นหลังเกิดเหตุ", "icon_path": "res://assets/ui/EDocument/E1.png"},
		{"id": "E2", "roll_id": "R3", "name": "E2 · รางเปียกและริบบิ้นเหลือง (ม้วนลุงชิต)", "desc": "ภาพรางรถไฟเวลา 21:05 หลักฐานคำสารภาพเรื่องไม้กั้นขัดข้อง", "icon_path": "res://assets/ui/EDocument/E2.png"},
		{"id": "E3", "roll_id": "R4", "name": "E3 · ภาพตั้งเวลาปริมชูนิทาน (ม้วนปริม)", "desc": "ปริมตั้งเวลาถ่ายภาพตัวเองชูสมุดนิทาน ปกเว้นช่องผู้เขียนร่วมไว้ให้พี่ชาย", "icon_path": "res://assets/ui/EDocument/E3.png"},
	]


func get_handwriting_catalog() -> Array[Dictionary]:
	return [
		{"id": "H_REF_0", "num": "#0", "is_ref": true, "name": "#0 · ลายมือแม่ (อ้างอิง)", "where": "S03 x ≈ 850 · หลังรูปครอบครัว", "desc": "ชื่อ 'ปริม' ลายมือแม่ กดหนักจนกระดาษเป็นรอย (ไม่นับใน 6 ชิ้น — ใช้เตือนในพิธี)", "icon_path": "res://assets/ui/LLicens/L00.png"},
		{"id": "HW1", "num": "#1", "is_ref": false, "name": "#1 · ป้ายชื่อสถานี", "where": "S01 x ≈ 350 · วัน 1-2", "desc": "ป้ายชื่อสถานีที่ปริมอาสาช่วยเขียนซ่อมให้สถานี", "icon_path": "res://assets/ui/LLicens/L01.png"},
		{"id": "HW2", "num": "#2", "is_ref": false, "name": "#2 · ป้ายร้านชำป้าศรี", "where": "S02 x ≈ 1500 · วัน 1-2", "desc": "ป้ายร้านชำที่ป้าศรีจ้างปริมเขียนตั้งแต่ ม.ต้น", "icon_path": "res://assets/ui/LLicens/L02.png"},
		{"id": "HW3", "num": "#3", "is_ref": false, "name": "#3 · โน้ตติดตู้เย็น", "where": "S03 x ≈ 1300 · วัน 1-2", "desc": "โน้ตสั้นๆ ที่ปริมเขียนแปะไว้หน้าตู้เย็นชั้น 1", "icon_path": "res://assets/ui/LLicens/L03.png"},
		{"id": "HW4", "num": "#4", "is_ref": false, "name": "#4 · คำบรรยายใต้รูปครอบครัว", "where": "S03 x ≈ 850 · วัน 1-2", "desc": "ลายมือปริมใต้กรอบรูปครอบครัวบนผนังชั้น 1", "icon_path": "res://assets/ui/LLicens/L04.png"},
		{"id": "HW5", "num": "#5", "is_ref": false, "name": "#5 · ซองฟิล์มโต๊ะไฟ", "where": "S04 x ≈ 450 · วัน 2", "desc": "ซองฟิล์มบนโต๊ะล้างฟิล์มที่ปริมช่วยแม่เขียนบันทึก", "icon_path": "res://assets/ui/LLicens/L05.png"},
		{"id": "HW6", "num": "#6", "is_ref": false, "name": "#6 · สมุดเรียนห้องปริม", "where": "S04 x ≈ 900 · วัน 2", "desc": "สมุดเรียนในห้องนอนเก่าของปริม", "icon_path": "res://assets/ui/LLicens/L06.png"},
	]


func has_evidence(item_id: String) -> bool:
	for item in _evidence_items:
		if str(item.get("id", "")) == item_id:
			return true
	return false


func add_evidence(item_data: Dictionary) -> void:
	var item_id := str(item_data.get("id", ""))
	if item_id.is_empty() or has_evidence(item_id):
		return
	var entry := item_data.duplicate(true)
	if not entry.has("icon") or entry["icon"] == null:
		entry["icon"] = _load_default_icon_for_id(item_id)
	_evidence_items.append(entry)
	evidence_changed.emit()


func unlock_evidence_by_id(ev_id: String) -> void:
	for info in get_evidence_catalog():
		if str(info.get("id", "")) == ev_id:
			var tex := load(str(info["icon_path"])) as Texture2D if ResourceLoader.exists(str(info["icon_path"])) else null
			add_evidence({
				"id": ev_id,
				"name": str(info["name"]),
				"desc": str(info["desc"]),
				"icon": tex,
			})
			return


func get_all_evidence() -> Array:
	return _evidence_items.duplicate(true)


func has_book_memory(item_id: String) -> bool:
	for item in _book_memory_items:
		if str(item.get("id", "")) == item_id:
			return true
	return false


func add_book_memory(item_data: Dictionary) -> void:
	var item_id := str(item_data.get("id", ""))
	if item_id.is_empty() or has_book_memory(item_id):
		return
	var entry := item_data.duplicate(true)
	if not entry.has("icon") or entry["icon"] == null:
		entry["icon"] = _load_default_icon_for_id(item_id)
	_book_memory_items.append(entry)
	book_memory_changed.emit()
	film_state_changed.emit()


func unlock_memory_by_id(mem_id: String) -> bool:
	if has_book_memory(mem_id):
		return false
	for info in get_memory_catalog():
		if str(info.get("id", "")) == mem_id:
			var tex := load(str(info["icon_path"])) as Texture2D if ResourceLoader.exists(str(info["icon_path"])) else null
			add_book_memory({
				"id": mem_id,
				"spot": str(info["spot"]),
				"name": str(info["name"]),
				"desc": str(info["desc"]),
				"where": str(info["where"]),
				"icon": tex,
			})
			return true
	return false


func get_all_book_memories() -> Array:
	return _book_memory_items.duplicate(true)


func has_handwriting(hw_id: String) -> bool:
	for item in _handwriting_items:
		if str(item.get("id", "")) == hw_id:
			return true
	return false


func add_handwriting(hw_id: String) -> bool:
	if hw_id.is_empty() or has_handwriting(hw_id):
		return false
	for info in get_handwriting_catalog():
		if str(info.get("id", "")) == hw_id:
			var tex := load(str(info["icon_path"])) as Texture2D if ResourceLoader.exists(str(info["icon_path"])) else null
			_handwriting_items.append({
				"id": hw_id,
				"num": str(info["num"]),
				"is_ref": bool(info["is_ref"]),
				"name": str(info["name"]),
				"desc": str(info["desc"]),
				"where": str(info["where"]),
				"icon": tex,
			})
			handwriting_changed.emit()
			return true
	return false


func get_collected_handwriting_count() -> int:
	var count := 0
	for item in _handwriting_items:
		if not bool(item.get("is_ref", false)):
			count += 1
	return count


func get_checkpoint_missing_summary() -> Dictionary:
	var missing_hw: Array[String] = []
	for info in get_handwriting_catalog():
		if not bool(info["is_ref"]) and not has_handwriting(str(info["id"])):
			missing_hw.append(str(info["num"]))

	var missing_rolls: Array[String] = []
	for rid in ["R2", "R3", "R4"]:
		if str(film_rolls[rid].get("status", "uncollected")) == "uncollected":
			missing_rolls.append(rid)

	var missing_spots: Array[String] = []
	for info in get_memory_catalog():
		if not has_book_memory(str(info["id"])):
			missing_spots.append(str(info["spot"]))

	return {
		"hw_count": get_collected_handwriting_count(),
		"hw_ready": get_collected_handwriting_count() >= 3,
		"missing_hw": missing_hw,
		"missing_rolls": missing_rolls,
		"missing_spots": missing_spots,
	}


# ==============================================================================
# 4. SANITY & FLASHLIGHT (GDD 5.5, 5.6, 5.10)
# ==============================================================================

func restore_sanity(amount: float) -> void:
	var prev := sanity
	sanity = clampf(sanity + amount, 0.0, MAX_SANITY)
	sanity_changed.emit(sanity, sanity - prev)


func reduce_sanity(amount: float) -> void:
	var prev := sanity
	sanity = clampf(sanity - amount, 0.0, MAX_SANITY)
	sanity_changed.emit(sanity, sanity - prev)


func get_sanity_level() -> int:
	if sanity > 66.0:
		return 0
	if sanity >= 33.0:
		return 1
	if sanity >= 10.0:
		return 2
	return 3


func set_dark_zone(active: bool) -> void:
	dark_zone_active = active
	if flashlight_on and not can_use_flashlight():
		set_flashlight(false)
	else:
		flashlight_changed.emit(flashlight_on, can_use_flashlight())


func can_use_flashlight() -> bool:
	if not has_item("flashlight"):
		return false
	return dark_zone_active or is_night_time()


func set_flashlight(on: bool) -> bool:
	if on and not can_use_flashlight():
		flashlight_on = false
		flashlight_changed.emit(false, false)
		return false
	flashlight_on = on
	flashlight_changed.emit(flashlight_on, can_use_flashlight())
	return true


func toggle_flashlight() -> bool:
	if not has_item("flashlight"):
		status_message_requested.emit("ยังไม่มีไฟฉาย")
		return false
	if not flashlight_on and not can_use_flashlight():
		status_message_requested.emit("ไฟฉายใช้ได้เฉพาะในสภาวะมืดหรือช่วงกลางคืน")
		flashlight_changed.emit(false, false)
		return false
	return set_flashlight(not flashlight_on)


# ==============================================================================
# 5. DIALOGUE / SUBTITLE & ACCESSIBILITY
# ==============================================================================

func set_dialogue_active(active: bool) -> void:
	if dialogue_active == active:
		return
	dialogue_active = active
	dialogue_active_changed.emit(active)


func set_accessibility(text_scale: float, panel_opacity: float, reduced_motion: bool) -> void:
	ui_text_scale = clampf(text_scale, 0.85, 1.25)
	ui_panel_opacity = clampf(panel_opacity, 0.55, 1.0)
	reduce_motion = reduced_motion
	accessibility_changed.emit()


func _load_default_icon_for_id(item_id: String) -> Texture2D:
	var path_map := {
		"flashlight": "res://assets/ui/Flashlight.png",
		"herb": "res://assets/ui/herb.png",
		"H1": "res://assets/ui/herb.png",
		"H2": "res://assets/ui/herb.png",
		"H3": "res://assets/ui/herb.png",
		"H4": "res://assets/ui/herb.png",
		"T1": "res://assets/ui/tape.png",
		"K1": "res://assets/ui/KeyUI/Key3.png",
		"O1": "res://assets/ui/Offering.png",
		"B1": "res://assets/ui/Bookmom.png",
		"film_box": "res://assets/ui/Film/FilmPun01.png",
		"R1": "res://assets/ui/Film/FilmPun01.png",
		"R2": "res://assets/ui/Film/FilmSri01.png",
		"R3": "res://assets/ui/Film/FilmChit01.png",
		"R4": "res://assets/ui/Film/FilmPrim01.png",
	}
	var p := str(path_map.get(item_id, ""))
	if not p.is_empty() and ResourceLoader.exists(p):
		return load(p) as Texture2D
	return null


# ==============================================================================
# 6. 3-DAY PROGRESSION, NAME GAUGE, CAMERA LENS & ENDINGS
# ==============================================================================

func set_flag(flag_name: String, val: bool = true) -> void:
	story_flags[flag_name] = val
	story_flags_changed.emit()


func get_flag(flag_name: String) -> bool:
	return bool(story_flags.get(flag_name, false))


func set_day_phase(day: int, phase: String, hour_override: float = -1.0) -> void:
	current_day = clampi(day, 1, 4)
	day_phase = phase
	if hour_override >= 0.0:
		var gc := get_node_or_null("/root/GameClock")
		if gc != null and gc.has_method("set_hour"):
			gc.call("set_hour", hour_override, true)
		else:
			set_hour(hour_override, true)
	day_changed.emit(current_day, day_phase)


func advance_to_next_day() -> void:
	if current_day == 1:
		restore_sanity(66.0 - sanity if sanity < 66.0 else 0.0)
		set_day_phase(2, "morning", 6.5)
		status_message_requested.emit("เช้าวันที่ 2 — ห้องปริมและห้องล้างฟิล์มชั้น 2 เปิดแล้ว")
	elif current_day == 2:
		restore_sanity(66.0 - sanity if sanity < 66.0 else 0.0)
		set_day_phase(3, "morning", 6.5)
		status_message_requested.emit("เช้าวันที่ 3 — วันครบ 60 เดือน")


func set_camera_raised(raised: bool) -> void:
	if camera_raised == raised:
		return
	camera_raised = raised
	camera_raised_changed.emit(raised)


func damage_name_gauge(amount: int = 1) -> void:
	if current_day < 3:
		status_message_requested.emit("คืนฝึก (วัน %d) — ยังไม่เสียเกจชื่อ" % current_day)
		return
	name_gauge = maxi(0, name_gauge - amount)
	name_gauge_changed.emit(name_gauge)
	if name_gauge <= 0:
		trigger_fail_state()


func reset_name_gauge() -> void:
	name_gauge = 3
	name_gauge_changed.emit(name_gauge)


func add_ghost_step(amount: int = 1) -> int:
	ghost_steps = clampi(ghost_steps + amount, 0, 5)
	ghost_steps_changed.emit(ghost_steps)
	if ghost_steps >= 5:
		ghost_steps = 0
		ghost_steps_changed.emit(0)
		damage_name_gauge(1)
	return ghost_steps


func reset_ghost_steps() -> void:
	ghost_steps = 0
	ghost_steps_changed.emit(0)


func trigger_fail_state() -> void:
	reset_name_gauge()
	reset_ghost_steps()
	sanity = 66.0
	sanity_changed.emit(sanity, 0.0)
	climax_stage = ""
	set_day_phase(3, "waiting_hour", 20.5)
	status_message_requested.emit("ฟิล์มม้วนย้อน — กลับสู่ Checkpoint หลังโต๊ะอาหารคืนวันที่ 3")
	fail_state_triggered.emit()
	var router := get_node_or_null("/root/SceneRouter")
	if router != null and router.has_method("transition_to_scene"):
		router.transition_to_scene("res://scenes/scene_03_nii_photo_f1.tscn", Vector2(1620.0, 1340.0), true)


func get_evidence_score() -> int:
	var pts := 0
	for ev_id in ["E1", "E2", "E3"]:
		if has_evidence(ev_id):
			pts += 1
	return pts


func get_total_score() -> int:
	return clampi(score_dinner + get_evidence_score() + score_handwriting, 0, 9)


func compute_ending() -> Dictionary:
	var has_confess := get_flag("confess")
	var has_tape := get_flag("full_tape")
	var total := get_total_score()
	ending_frame_used = true
	film_state_changed.emit()

	if has_confess and has_tape and total >= 7:
		return {
			"id": "true_ending",
			"title": "True Ending · แสงแรกบนชานชาลา",
			"score": total,
			"lines": PackedStringArray([
				"แม่ณีไขตู้เบรกเกอร์และปิดหลอดไฟสีแดงด้วยมือตัวเอง...",
				"ความทรงจำคืนสู่ดวงจิต ปริมยิ้มและกล่าวคำลาด้วยประโยคใหม่เป็นครั้งแรก",
				"รุ่งเช้า ณ ชานชาลา: ปั้นตั้งกล้องถ่ายเฟรมที่ 36 เป็นภาพสามที่ (ปั้น แม่ และนิทานภาพตรงกลาง)",
				"ป้าศรีตัดสายสิญจน์ให้ทั้งคู่ ลุงชิตยกไม้กั้นให้ขบวนเช้าผ่าน — ทั้งสองขึ้นรถไฟไปส่งนิทานที่กรุงเทพฯ ด้วยกัน",
			]),
		}
	elif has_confess and has_tape:
		return {
			"id": "quiet_dawn",
			"title": "Quiet Dawn · รุ่งสางที่ยังว่างอยู่หน้าหนึ่ง",
			"score": total,
			"lines": PackedStringArray([
				"แม่ณีปิดหลอดไฟสีแดงด้วยมือตัวเอง ปริมจากไปอย่างสงบ",
				"แต่ภาพหน้าสุดท้ายของนิทานยังเลือนราง... ปั้นนั่งลงเติมหน้านั้นด้วยมือตัวเองจนเสร็จ",
				"\"ภาพบางส่วนเลือนไป แต่พี่รู้ว่าปริมจะเล่าเรื่องนี้ยังไง\"",
				"รุ่งสาง: ป้าศรีตัดสายสิญจน์ให้ทั้งคู่ ลุงชิตยกไม้กั้นให้ขบวนเช้าผ่าน",
			]),
		}
	elif has_confess or has_tape:
		return {
			"id": "bittersweet",
			"title": "Bittersweet · ผู้เฝ้าทางสามแพร่ง",
			"score": total,
			"lines": PackedStringArray([
				"แม่ณีไม่ได้ปิดหลอดไฟสีแดง... เมื่อครบ 60 เดือน ความทรงจำของปริมสลายเหลือเพียงชื่อ",
				"ทุกคืนที่ชานชาลา เสียงของปริมยังคงวนซ้ำ \"พี่ปั้น... รอหนูก่อน...\"",
				"สายสิญจน์ที่ข้อมือปั้นยังไม่ถูกตัด ปั้นเลือกอยู่เฝ้าทางสามแพร่งและตอบเสียงนั้นด้วยประโยคใหม่ทุกคืน",
			]),
		}
	else:
		return {
			"id": "bad_ending",
			"title": "Bad Ending · รถไฟเที่ยวเช้า",
			"score": total,
			"lines": PackedStringArray([
				"พิธีไม่สมบูรณ์ แม่ณีไม่ได้ปิดหลอดไฟสีแดง",
				"ปั้นเลือกขึ้นรถไฟเที่ยวเช้ากลับกรุงเทพฯ เหมือนเมื่อ 5 ปีก่อน",
				"ผ่านกระจกรถไฟ เฟรมที่ 36 จับภาพชานชาลาที่ห่างออกไป... และแสงไฟสีแดงหลังหน้าต่างชั้น 3 ที่ยังคงสว่างอยู่",
			]),
		}


const SAVE_PATH: String = "user://violet_hour_save.json"


func has_checkpoint_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_checkpoint(scene_path: String = "res://scenes/scene_03_nii_photo_f1.tscn") -> bool:
	var item_ids: Array[String] = []
	for slot in _inventory_slots:
		var sid := str(slot.get("id", ""))
		if sid == "herb":
			for k in collected_herb_ids.keys():
				item_ids.append(str(k))
		elif sid != "film_box" and not sid.is_empty():
			item_ids.append(sid)

	var roll_statuses: Dictionary = {}
	for rid in film_rolls.keys():
		roll_statuses[rid] = str(film_rolls[rid].get("status", "uncollected"))

	var mem_ids: Array[String] = []
	for m in _book_memory_items:
		mem_ids.append(str(m.get("id", "")))

	var ev_ids: Array[String] = []
	for e in _evidence_items:
		ev_ids.append(str(e.get("id", "")))

	var hw_ids: Array[String] = []
	for h in _handwriting_items:
		hw_ids.append(str(h.get("id", "")))

	var data := {
		"scene_path": scene_path,
		"current_day": current_day,
		"day_phase": day_phase,
		"sanity": sanity,
		"name_gauge": name_gauge,
		"score_dinner": score_dinner,
		"score_handwriting": score_handwriting,
		"used_free_frames": used_free_frames,
		"story_flags": story_flags,
		"item_ids": item_ids,
		"roll_statuses": roll_statuses,
		"mem_ids": mem_ids,
		"ev_ids": ev_ids,
		"hw_ids": hw_ids,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	status_message_requested.emit("บันทึกความคืบหน้าอัตโนมัติ (Checkpoint)")
	return true


func load_checkpoint() -> String:
	if not has_checkpoint_save():
		return ""
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return ""
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return ""
	var data: Dictionary = parsed as Dictionary

	current_day = int(data.get("current_day", 3))
	day_phase = str(data.get("day_phase", "waiting_hour"))
	sanity = float(data.get("sanity", 66.0))
	name_gauge = int(data.get("name_gauge", 3))
	score_dinner = int(data.get("score_dinner", 0))
	score_handwriting = int(data.get("score_handwriting", 0))
	used_free_frames = int(data.get("used_free_frames", 0))
	if data.get("story_flags", {}) is Dictionary:
		story_flags = (data["story_flags"] as Dictionary).duplicate(true)

	_inventory_slots.clear()
	collected_herb_ids.clear()
	var roll_statuses: Dictionary = data.get("roll_statuses", {})
	for rid in roll_statuses.keys():
		if film_rolls.has(rid):
			film_rolls[rid]["status"] = str(roll_statuses[rid])
	_sync_film_box_slot(false)

	for iid in data.get("item_ids", []):
		add_item({"id": str(iid)})
	for mid in data.get("mem_ids", []):
		unlock_memory_by_id(str(mid))
	for eid in data.get("ev_ids", []):
		unlock_evidence_by_id(str(eid))
	for hid in data.get("hw_ids", []):
		add_handwriting(str(hid))

	set_day_phase(current_day, day_phase, 20.5)
	inventory_changed.emit()
	sanity_changed.emit(sanity, 0.0)
	name_gauge_changed.emit(name_gauge)
	return str(data.get("scene_path", "res://scenes/scene_03_nii_photo_f1.tscn"))
