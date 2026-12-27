extends Node

@export var game_clock: Node
@export var fade_duration: float = 1.5

@export_group("Daytime Nodes (Lively)")
@export var day_players: Array[Node] = []        # เช่น BreezeBedPlayer, BirdCallPlayer

@export_group("Nighttime / Creepy Nodes")
@export var night_players: Array[Node] = []      # เฉพาะเสียงบรรยากาศกลางคืนจริงๆ

@export_group("Train & Event SFX")
@export var train_player: Node                  # เสียงรถไฟ: ดังเฉพาะตอนมีรถมา
@export var station_bell_player: Node           # กระดิ่งซานซาลา: ดังเฉพาะตอนรถไฟมา
@export var roof_tick_player: Node
@export var train_bell_cooldown: float = 5.0
@export var interact_tick_cooldown: float = 0.25

@export_group("Random Creepy Cues (Night)")
@export var cue_player: Node
@export var night_streams: Array[AudioStream] = []
@export var min_cue_interval: float = 6.0
@export var max_cue_interval: float = 14.0

var is_night: bool = false
var _cue_timer: float = 6.0
var _bell_cooldown_timer: float = 0.0
var _tick_cooldown_timer: float = 0.0
var _tween: Tween


func _ready() -> void:
	_stop_node(train_player)
	_stop_node(station_bell_player)
	_stop_node(roof_tick_player)
	_stop_node(cue_player)

	var initial_night := false
	if game_clock != null:
		if game_clock.has_signal("time_period_changed") and not game_clock.time_period_changed.is_connected(apply_time_state):
			game_clock.time_period_changed.connect(apply_time_state)
		if game_clock.has_method("is_night_time"):
			initial_night = bool(game_clock.call("is_night_time"))

	_cue_timer = randf_range(min_cue_interval, max_cue_interval)
	apply_time_state(initial_night, true)


func _process(delta: float) -> void:
	if _bell_cooldown_timer > 0.0:
		_bell_cooldown_timer = maxf(_bell_cooldown_timer - delta, 0.0)
	if _tick_cooldown_timer > 0.0:
		_tick_cooldown_timer = maxf(_tick_cooldown_timer - delta, 0.0)

	# เสียงสุ่มกลางคืน: เล่นเฉพาะตอนกลางคืนจริงๆ
	if not is_night or cue_player == null or night_streams.is_empty():
		return
	if cue_player.get("playing") == true:
		return

	_cue_timer -= delta
	if _cue_timer <= 0.0:
		_cue_timer = randf_range(min_cue_interval, max_cue_interval)
		var stream := night_streams[randi() % night_streams.size()]
		cue_player.set("stream", stream)
		cue_player.set("pitch_scale", randf_range(0.92, 1.03))
		cue_player.call("play")


# เรียกตอนรถไฟเริ่มเข้ามาใกล้/วิ่งผ่าน
func on_train_arriving() -> void:
	trigger_train_bell()
	if train_player != null and train_player.has_method("play") and train_player.get("playing") != true:
		train_player.set("volume_db", -6.0)
		train_player.call("play")


# เรียกตอนรถไฟวิ่งพ้นไปแล้ว
func on_train_leaving() -> void:
	_stop_node(train_player)
	_stop_node(station_bell_player)


func trigger_train_bell() -> void:
	if station_bell_player == null or _bell_cooldown_timer > 0.0:
		return
	_stop_node(station_bell_player)
	if station_bell_player.has_method("play"):
		station_bell_player.call("play")
		_bell_cooldown_timer = train_bell_cooldown


func trigger_interact_tick() -> void:
	if roof_tick_player == null or _tick_cooldown_timer > 0.0:
		return
	_stop_node(roof_tick_player)
	if roof_tick_player.has_method("play"):
		roof_tick_player.call("play")
		_tick_cooldown_timer = interact_tick_cooldown


func apply_time_state(night_mode: bool, instant: bool = false) -> void:
	is_night = night_mode
	_cue_timer = randf_range(min_cue_interval * 0.5, max_cue_interval * 0.75)
	_sync_daytime_nodes(not is_night)

	# ตัดเสียงของอีกฝั่งทันทีเมื่อสลับเวลา เพื่อกันเสียงค้าง
	if is_night:
		_stop_group(day_players)
	else:
		_stop_group(night_players)
		_stop_node(cue_player)

	if _tween != null and _tween.is_valid():
		_tween.kill()
		_tween = null

	var day_db := -80.0 if is_night else -4.0
	var night_db := -4.0 if is_night else -80.0

	if instant:
		_apply_group_instant(day_players, day_db, not is_night)
		_apply_group_instant(night_players, night_db, is_night)
		return

	_tween = create_tween().set_parallel(true)
	var added_count := 0
	added_count += _tween_group(day_players, day_db, not is_night)
	added_count += _tween_group(night_players, night_db, is_night)

	if added_count == 0:
		_tween.kill()
		_tween = null
		_on_fade_finished()
		return

	_tween.finished.connect(_on_fade_finished)


func _sync_daytime_nodes(day_active: bool) -> void:
	for n in day_players:
		if n != null and n.has_method("set_daytime_active"):
			n.call("set_daytime_active", day_active)


func _on_fade_finished() -> void:
	if not is_night:
		_stop_group(night_players)
		_stop_node(cue_player)
	else:
		_stop_group(day_players)


func _apply_group_instant(nodes: Array[Node], target_db: float, should_play: bool) -> void:
	for n in nodes:
		if n == null:
			continue
		n.set("volume_db", target_db)
		if should_play:
			if n.has_method("play") and n.get("playing") != true:
				n.call("play")
		else:
			_stop_node(n)


func _tween_group(nodes: Array[Node], target_db: float, should_play: bool) -> int:
	var count := 0
	for n in nodes:
		if n == null:
			continue
		if should_play and n.has_method("play") and n.get("playing") != true:
			n.set("volume_db", -80.0)
			n.call("play")
		_tween.tween_property(n, "volume_db", target_db, fade_duration)
		count += 1
	return count


func _stop_group(nodes: Array[Node]) -> void:
	for n in nodes:
		_stop_node(n)


func _stop_node(n: Node) -> void:
	if n != null and n.has_method("stop"):
		n.call("stop")
