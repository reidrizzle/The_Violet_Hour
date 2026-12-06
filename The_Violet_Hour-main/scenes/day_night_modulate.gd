extends CanvasModulate

@export var clock_path: NodePath = NodePath("../GameClock")

@export_group("เวลา (ชั่วโมง 0-24)")
@export var dawn_start: float = 5.0       # ก่อนหน้านี้มืดสนิท ตี 5 เริ่มฟ้าส่าง
@export var predawn_peak: float = 5.6     # ฟ้าส่างสีน้ำเงินม่วงจาง
@export var sunrise: float = 6.3          # แสงส้มอมชมพูแรก
@export var morning: float = 7.5
@export var day_start: float = 9.0
@export var day_end: float = 15.5
@export var golden_hour: float = 17.0     # แสงทองอุ่น
@export var sunset: float = 17.8          # ส้มชมพู อาทิตย์ลับ
@export var violet_hour: float = 18.4     # โพล้เพล้ ม่วงลาเวนเดอร์
@export var dusk: float = 19.0            # ม่วงน้ำเงินเข้ม เริ่มมืด
@export var night_start: float = 19.8     # มืดสนิท

@export_group("โทนสี")
@export var night_color: Color = Color(0.07, 0.09, 0.20, 1.0)
@export var predawn_color: Color = Color(0.16, 0.18, 0.36, 1.0)
@export var sunrise_color: Color = Color(0.95, 0.72, 0.66, 1.0)
@export var morning_color: Color = Color(0.98, 0.90, 0.82, 1.0)
@export var day_color: Color = Color(1.0, 1.0, 1.0, 1.0)
@export var golden_color: Color = Color(1.0, 0.84, 0.66, 1.0)
@export var sunset_color: Color = Color(0.98, 0.70, 0.66, 1.0)   # ส้มชมพู ไม่แดงจัด
@export var violet_color: Color = Color(0.72, 0.56, 0.82, 1.0)   # ม่วงลาเวนเดอร์
@export var dusk_color: Color = Color(0.34, 0.28, 0.56, 1.0)     # ม่วงน้ำเงิน

var _clock: Node


func _ready() -> void:
	_resolve_clock()


func _process(_delta: float) -> void:
	if _clock == null or not ("game_seconds" in _clock):
		_resolve_clock()
		if _clock == null or not ("game_seconds" in _clock):
			return

	var hour: float = fposmod(float(_clock.game_seconds) / 3600.0, 24.0)
	color = _get_color_for_hour(hour)


func _resolve_clock() -> void:
	if clock_path != NodePath(""):
		_clock = get_node_or_null(clock_path)
	if _clock == null and get_tree() != null and get_tree().current_scene != null:
		_clock = get_tree().current_scene.find_child("GameClock", true, false)


func _get_color_for_hour(h: float) -> Color:
	# [ชั่วโมง, สี] เรียงจากน้อยไปมาก
	var keys: Array = [
		[0.0, night_color],
		[dawn_start, night_color],        # มืดสนิทจนถึงตี 5
		[predawn_peak, predawn_color],
		[sunrise, sunrise_color],
		[morning, morning_color],
		[day_start, day_color],
		[day_end, day_color],
		[golden_hour, golden_color],
		[sunset, sunset_color],
		[violet_hour, violet_color],
		[dusk, dusk_color],
		[night_start, night_color],
		[24.0, night_color],
	]

	for i in range(keys.size() - 1):
		var h0: float = keys[i][0]
		var h1: float = keys[i + 1][0]
		if h >= h0 and h <= h1:
			var t := clampf((h - h0) / maxf(h1 - h0, 0.001), 0.0, 1.0)
			t = smoothstep(0.0, 1.0, t)  # เปลี่ยนสีนุ่มขึ้น
			return (keys[i][1] as Color).lerp(keys[i + 1][1], t)

	return night_color
