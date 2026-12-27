class_name GhostApparition
extends InspectHotspot
## Nighttime ghost/blurred shadow apparition that reveals its blurred aura through the Q camera lens
## and triggers Ask-Before-Answering encounters.

@export var ghost_speaker: String = "เสียงเรียก"
@export var ghost_line: String = "ปั้น... ช่วยด้วย..."
@export var is_actual_ghost: bool = true
@export var only_at_night: bool = true
@export var appearance_color: Color = Color(0.58, 0.36, 0.72, 0.52)

var _body_poly: Polygon2D
var _aura_poly: Polygon2D
var _lens_badge: Label
var _time_acc: float = 0.0


func _ready() -> void:
	super._ready()
	_build_visual()
	_sync_visibility()


func _build_visual() -> void:
	_aura_poly = Polygon2D.new()
	_aura_poly.polygon = PackedVector2Array([
		Vector2(-34, -230), Vector2(34, -230),
		Vector2(48, -110), Vector2(38, 0),
		Vector2(-38, 0), Vector2(-48, -110)
	])
	_aura_poly.color = Color(0.75, 0.22, 0.45, 0.28)
	_aura_poly.z_index = 4
	add_child(_aura_poly)

	_body_poly = Polygon2D.new()
	_body_poly.polygon = PackedVector2Array([
		Vector2(-18, -210), Vector2(18, -210),
		Vector2(26, -110), Vector2(22, 0),
		Vector2(-22, 0), Vector2(-26, -110)
	])
	_body_poly.color = appearance_color
	_body_poly.z_index = 5
	add_child(_body_poly)

	_lens_badge = Label.new()
	_lens_badge.text = "เงาพร่า (ไม่ใช่คนจริง)" if is_actual_ghost else "คนจริง (คมชัด)"
	_lens_badge.position = Vector2(-68, -255)
	_lens_badge.visible = false
	_lens_badge.z_index = 15
	VioletUITheme.style_label(_lens_badge, 12, VioletUITheme.COL_TEXT_WARN if is_actual_ghost else VioletUITheme.COL_TEXT_OK)
	add_child(_lens_badge)


func _process(delta: float) -> void:
	_time_acc += delta
	_sync_visibility()
	if not visible:
		return

	var gs := get_node_or_null("/root/GameState")
	var lens_up: bool = gs != null and bool(gs.camera_raised)

	if _body_poly != null:
		_body_poly.position.x = sin(_time_acc * 9.0) * (2.5 if is_actual_ghost else 0.0)
		_body_poly.position.y = sin(_time_acc * 2.2) * 4.0
	if _aura_poly != null:
		var pulse := 0.25 + 0.18 * sin(_time_acc * 6.0)
		_aura_poly.visible = is_actual_ghost and (lens_up or not only_at_night)
		_aura_poly.color.a = pulse * (1.8 if lens_up else 0.7)
		_aura_poly.scale = Vector2(1.0 + 0.08 * sin(_time_acc * 7.5), 1.0)
	if _lens_badge != null:
		_lens_badge.visible = lens_up


func _sync_visibility() -> void:
	var gs := get_node_or_null("/root/GameState")
	if only_at_night and gs != null:
		var show_now: bool = gs.is_night_time()
		visible = show_now
		active = show_now
	else:
		visible = true
		active = true


func trigger_ghost_interaction() -> void:
	var gs := get_node_or_null("/root/GameState")
	var global_ui := get_node_or_null("/root/GlobalUi")
	if gs == null:
		return

	if is_actual_ghost and not bool(gs.camera_raised):
		if int(gs.current_day) >= 3:
			if not bool(gs.clicked_shadow_warned_day3):
				gs.clicked_shadow_warned_day3 = true
				gs.status_message_requested.emit("ปั้น: \"…ลองมองผ่านเลนส์ดูก่อน [กด Q ค้าง]\" (เตือนครั้งแรก)")
			else:
				gs.damage_name_gauge(1)
				gs.status_message_requested.emit("แตะเงาพร่าโดยไม่ยกกล้อง! เสียเกจชื่อ 1 ขีด")
		else:
			gs.status_message_requested.emit("ปั้น: \"…ลองมองผ่านเลนส์ดูก่อน [กด Q ค้าง]\"")
		return

	if global_ui != null and global_ui.has_method("start_ask_encounter"):
		global_ui.start_ask_encounter({
			"speaker": ghost_speaker,
			"line": ghost_line,
			"repeat_line": ghost_line,
			"is_ghost": is_actual_ghost,
			"new_lines": ["ใครน่ะ? อ๋อ ปั้นเองเหรอ..."],
		})
