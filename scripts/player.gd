class_name PlayerController
extends CharacterBody2D
## Walkable 2D side-scroller controller for Pun with continuous leg mesh skinning
## and hands tucked naturally in jacket pockets.

signal step_off_finished
signal interact_requested(target: Node)
signal held_item_updated(item_data, slot_number: int)

@export_group("Movement")
@export var walk_speed: float = 185.0
@export var fast_walk_multiplier: float = 1.5
@export_range(0.2, 1.0, 0.05) var vertical_speed_ratio: float = 0.45
@export var acceleration: float = 1850.0
@export var friction: float = 2250.0
@export var controls_enabled: bool = true
@export var auto_step_off_on_start: bool = false
@export var step_off_duration: float = 0.9

@export_group("Platform Safety Bounds")
@export var enforce_walk_bounds: bool = true
@export var walk_bounds: Rect2 = Rect2(130.0, 1018.0, 2510.0, 24.0)
## Optional piecewise vertical walk corridor points: each Vector3(world_x, min_y, max_y), sorted by x.
@export var walk_band_points: PackedVector3Array = PackedVector3Array()

@export_group("Camera Framing")
@export var camera_zoom: Vector2 = Vector2(0.7, 0.7)
@export var camera_look_ahead_x: float = 55.0
@export var camera_base_offset_y: float = -210.0
@export var camera_look_smooth: float = 3.5
@export var camera_limit_rect: Rect2i = Rect2i(0, 0, 2752, 1536)

@export_group("Stride & Animation")
@export var character_visual_scale: float = 1.0
@export var stride_cycle_pixels: float = 168.0
@export var walk_blend_in_speed: float = 9.5
@export var walk_blend_out_speed: float = 8.5
@export var torso_forward_lean_deg: float = 1.6

@export_group("NPC Prompt")
@export var prompt_offset_from_player: Vector2 = Vector2(0.0, -210.0)

@export_group("Held Item Visuals")
@export var held_item_offset: Vector2 = Vector2(175.0, -345.0)
@export var held_item_scale: Vector2 = Vector2(0.55, 0.55)
@export var held_item_angle_deg: float = -4.0

@export_group("Flashlight")
@export var flashlight_cone_texture: Texture2D
@export var flashlight_energy: float = 2.65
@export var flashlight_color: Color = Color(1.0, 0.94, 0.80, 1.0)
@export var flashlight_fade_duration: float = 0.22
@export var flashlight_cone_scale: float = 12.5

const BASE_BODY_Y: float = -770.0
const BASE_HEAD_Y: float = -578.0
const MESH_COLS: int = 4
const MESH_ROWS: int = 24

const LEG_L_HIP_TEX: Vector2 = Vector2(142.0, 49.0)
const LEG_R_HIP_TEX: Vector2 = Vector2(108.0, 49.0)

const FOOTSTEP_SOUNDS: Array[AudioStream] = [
	preload("res://assets/audio/sfx/footstep_concrete_01.wav"),
	preload("res://assets/audio/sfx/footstep_concrete_02.wav"),
	preload("res://assets/audio/sfx/footstep_concrete_03.wav"),
	preload("res://assets/audio/sfx/footstep_concrete_04.wav"),
]
const CLOTH_SOUNDS: Array[AudioStream] = [
	preload("res://assets/audio/sfx/cloth_camera_01.wav"),
	preload("res://assets/audio/sfx/cloth_camera_02.wav"),
]
const FLASHLIGHT_CLICK_SFX: AudioStream = preload("res://assets/audio/sfx/ui_prompt_tick.wav")

# Keyframe tables over normalized cycle [0.0 .. 1.0]
const STRIDE_KEYS: Array[float] = [0.0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1.0]
const THIGH_DEG: Array[float] = [-15.0, -8.0, 2.0, 13.0, 12.0, 1.0, -9.0, -16.0, -15.0]
const SHIN_DEG: Array[float] = [3.0, 10.0, 2.0, 9.0, 19.0, 26.0, 20.0, 8.0, 3.0]
const WORLD_FOOT_DEG: Array[float] = [-7.0, 0.0, 0.0, 10.0, 15.0, 8.0, 4.0, -5.0, -7.0]

@onready var shadow: Polygon2D = $Shadow
@onready var footstep_dust: CPUParticles2D = $FootstepDust
@onready var facing_root: Node2D = $FacingRoot
@onready var rig_root: Node2D = $FacingRoot/RigRoot
@onready var body_root: Node2D = $FacingRoot/RigRoot/BodyRoot
@onready var mesh_leg_l: Polygon2D = $FacingRoot/RigRoot/BodyRoot/MeshLegL
@onready var mesh_leg_r: Polygon2D = $FacingRoot/RigRoot/BodyRoot/MeshLegR
@onready var torso_pivot: Node2D = $FacingRoot/RigRoot/BodyRoot/TorsoPivot
@onready var head_pivot: Node2D = $FacingRoot/RigRoot/BodyRoot/TorsoPivot/HeadPivot
@onready var camera_pivot: Node2D = $FacingRoot/RigRoot/BodyRoot/TorsoPivot/CameraPivot
@onready var flashlight_hold_sprite: Sprite2D = _find_flashlight_hold_sprite()
@onready var camera_2d: Camera2D = $Camera2D
@onready var footstep_audio: AudioStreamPlayer2D = $FootstepAudio
@onready var cloth_audio: AudioStreamPlayer2D = $ClothAudio
@onready var interact_prompt: CanvasItem = get_node_or_null("InteractPrompt")
@onready var interact_prompt_label: Label = get_node_or_null("InteractPrompt/Label")

var _audio_rng := RandomNumberGenerator.new()
var _last_step_sound_idx: int = -1
var _footstep_count: int = 0

var _stride_phase: float = 0.0
var _idle_time: float = 0.0
var _walk_blend: float = 0.0
var _smooth_speed: float = 0.0
var _step_l_ready: bool = true
var _step_r_ready: bool = true
var _cam_offset_x: float = 55.0
var _spawn_grace_timer: float = 0.0
var is_moving: bool = false
var facing_right: bool = true
var is_stepping_off: bool = false
var _auto_walk_time: float = 0.0
var _auto_walk_dir: float = 1.0

var nearby_npc: Node = null
var held_item: Variant = null
var held_slot: int = 0

var _held_item_sprite: Sprite2D = null
var _flashlight_visual: CanvasItem = null
var _flashlight_tween: Tween = null
var _flashlight_active: bool = false

var _leg_l_verts: PackedVector2Array
var _leg_r_verts: PackedVector2Array
var _leg_l_size: Vector2 = Vector2.ZERO
var _leg_r_size: Vector2 = Vector2.ZERO
var _current_leg_l_pose: Vector3 = Vector3.ZERO
var _current_leg_r_pose: Vector3 = Vector3.ZERO


func _find_flashlight_hold_sprite() -> Sprite2D:
	var found := _find_node_by_name(self, "FlashlightHoldSprite")
	return found as Sprite2D if found is Sprite2D else null


func _ready() -> void:
	_audio_rng.randomize()
	add_to_group("player")
	_spawn_grace_timer = 0.45
	if rig_root != null:
		rig_root.scale = Vector2(0.172 * character_visual_scale, 0.172 * character_visual_scale)
	if shadow != null:
		shadow.scale = Vector2(character_visual_scale, character_visual_scale)
	if footstep_dust != null:
		footstep_dust.scale = Vector2(character_visual_scale, character_visual_scale)
		footstep_dust.z_index = 6
	_set_base_character_visible(true)
	_update_npc_prompt_ui()

	var spawned_from_router := false
	var router := get_node_or_null("/root/SceneRouter")
	if router != null and router.has_method("consume_spawn_for"):
		spawned_from_router = router.consume_spawn_for(self)

	_clamp_to_safe_bounds()
	_init_leg_mesh(mesh_leg_l, LEG_L_HIP_TEX, true)
	_init_leg_mesh(mesh_leg_r, LEG_R_HIP_TEX, false)
	_setup_held_item_visuals()
	_connect_game_state_held_item()

	if camera_2d != null:
		camera_2d.zoom = camera_zoom
		set_camera_limits(camera_limit_rect)
		snap_camera_to_target()
	if auto_step_off_on_start and not spawned_from_router:
		play_step_off_train()


func _setup_held_item_visuals() -> void:
	var visual_parent: Node = torso_pivot if torso_pivot != null else (body_root if body_root != null else self)

	var existing_sprite := _find_node_by_name(self, "HeldItemVisual")
	if existing_sprite is Sprite2D:
		_held_item_sprite = existing_sprite as Sprite2D
	else:
		_held_item_sprite = Sprite2D.new()
		_held_item_sprite.name = "HeldItemVisual"
		_held_item_sprite.position = held_item_offset
		_held_item_sprite.scale = held_item_scale
		_held_item_sprite.rotation_degrees = held_item_angle_deg
		_held_item_sprite.z_index = 10
		visual_parent.add_child(_held_item_sprite)

	var existing_light := _find_node_by_name(self, "FlashlightVisual")
	if existing_light is CanvasItem:
		_flashlight_visual = existing_light as CanvasItem
	else:
		var light := PointLight2D.new()
		light.name = "FlashlightVisual"
		light.position = Vector2(185.0, -215.0)
		light.rotation_degrees = 6.0
		light.color = flashlight_color
		light.energy = 0.0
		light.texture = flashlight_cone_texture if flashlight_cone_texture != null else _create_cone_light_texture()
		light.texture_scale = flashlight_cone_scale
		light.offset = Vector2(128.0, 0.0)
		light.enabled = false
		visual_parent.add_child(light)
		_flashlight_visual = light

	_apply_held_item_visual()


func _find_node_by_name(root: Node, target_name: String) -> Node:
	if root == null:
		return null
	if root.name == target_name:
		return root
	for child in root.get_children():
		var found := _find_node_by_name(child, target_name)
		if found != null:
			return found
	return null


func _connect_game_state_held_item() -> void:
	var game_state := get_node_or_null("/root/GameState")
	if game_state == null:
		return
	if game_state.has_signal("held_item_changed") and not game_state.held_item_changed.is_connected(_on_held_item_changed):
		game_state.held_item_changed.connect(_on_held_item_changed)
	if game_state.has_signal("flashlight_changed") and not game_state.flashlight_changed.is_connected(_on_flashlight_state_changed):
		game_state.flashlight_changed.connect(_on_flashlight_state_changed)
	if "held_item" in game_state and "held_slot" in game_state:
		_on_held_item_changed(game_state.held_item, int(game_state.held_slot))
	if "flashlight_on" in game_state and game_state.has_method("can_use_flashlight"):
		_on_flashlight_state_changed(bool(game_state.flashlight_on), bool(game_state.can_use_flashlight()))


func _on_flashlight_state_changed(is_on: bool, allowed: bool) -> void:
	var prev := _flashlight_active
	_flashlight_active = is_on and allowed
	_apply_held_item_visual()
	_tween_flashlight(_flashlight_active)
	if prev != _flashlight_active and cloth_audio != null:
		cloth_audio.stream = FLASHLIGHT_CLICK_SFX
		cloth_audio.pitch_scale = 1.32 if _flashlight_active else 1.08
		cloth_audio.volume_db = -10.0
		cloth_audio.play()


func _tween_flashlight(turn_on: bool) -> void:
	var light := _flashlight_visual as PointLight2D
	if light == null:
		return
	if _flashlight_tween != null and _flashlight_tween.is_valid():
		_flashlight_tween.kill()

	var gs := get_node_or_null("/root/GameState")
	var dur := 0.04 if (gs != null and "reduce_motion" in gs and bool(gs.reduce_motion)) else flashlight_fade_duration

	if turn_on:
		light.visible = true
		light.enabled = true
		_flashlight_tween = create_tween()
		_flashlight_tween.tween_property(light, "energy", flashlight_energy, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_flashlight_tween = create_tween()
		_flashlight_tween.tween_property(light, "energy", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_flashlight_tween.finished.connect(func() -> void:
			if not _flashlight_active and is_instance_valid(light):
				light.enabled = false
				light.visible = false
		)


func _create_cone_light_texture() -> Texture2D:
	var w: int = 256
	var h: int = 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var half_h := float(h) * 0.5
	for y in range(h):
		for x in range(w):
			var nx := float(x) / float(w - 1) # 0 at tip -> 1 at far end
			var dy := absf(float(y) - half_h) / maxf(1.0, half_h * (0.10 + 0.85 * nx))
			if dy >= 1.0:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.0))
			else:
				var radial := pow(1.0 - dy, 1.35)
				var length_fade := pow(1.0 - nx, 0.72) * smoothstep(0.0, 0.05, nx)
				var alpha := clampf(radial * length_fade, 0.0, 1.0)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	return ImageTexture.create_from_image(img)


func _on_held_item_changed(item_data, slot_number: int) -> void:
	held_item = item_data
	held_slot = slot_number
	_apply_held_item_visual()
	held_item_updated.emit(held_item, held_slot)


## ซ่อนเฉพาะท่อนบน (Torso, Head, Camera) เมื่อใช้ Punflash ท่อนบน
## เพื่อให้ขา (MeshLegL, MeshLegR) ยังคงเดินและขยับอนิเมชันได้ตามปกติ
func _set_upper_body_visible(show_upper: bool) -> void:
	var parts: Array = [
		camera_pivot,
		head_pivot,
		torso_pivot.get_node_or_null("Torso"),
	]
	for part in parts:
		if part != null:
			part.visible = show_upper


func _set_base_character_visible(show_base: bool) -> void:
	var parts: Array = [
		mesh_leg_l,
		mesh_leg_r,
		camera_pivot,
		head_pivot,
		body_root.get_node_or_null("Pelvis"),
		torso_pivot.get_node_or_null("Torso"),
	]
	for part in parts:
		if part != null:
			part.visible = show_base


func _apply_held_item_visual() -> void:
	var has_dict := held_item is Dictionary and not (held_item as Dictionary).is_empty()
	var dict: Dictionary = held_item as Dictionary if has_dict else {}
	var item_id := str(dict.get("id", ""))
	var is_flashlight := _flashlight_active or (item_id == "flashlight")

	if not has_dict and not _flashlight_active:
		if _held_item_sprite != null:
			_held_item_sprite.texture = null
			_held_item_sprite.visible = false
		if flashlight_hold_sprite != null:
			flashlight_hold_sprite.visible = false
		_set_base_character_visible(true)
		return

	var tex: Texture2D = dict.get("icon", null) as Texture2D

	if is_flashlight:
		if flashlight_hold_sprite != null:
			flashlight_hold_sprite.visible = false
		_set_base_character_visible(true)
		var flash_tex: Texture2D = tex
		if flash_tex == null and ResourceLoader.exists("res://assets/ui/Flashlight.png"):
			flash_tex = load("res://assets/ui/Flashlight.png") as Texture2D
		if _held_item_sprite != null and flash_tex != null:
			_held_item_sprite.texture = flash_tex
			_held_item_sprite.scale = Vector2(0.20, 0.20)
			_held_item_sprite.rotation_degrees = 58.0
			_held_item_sprite.position = Vector2(135.0, -235.0)
			_held_item_sprite.visible = true
	else:
		if flashlight_hold_sprite != null:
			flashlight_hold_sprite.visible = false
		_set_base_character_visible(true)
		if _held_item_sprite != null:
			_held_item_sprite.texture = tex
			_held_item_sprite.scale = held_item_scale
			_held_item_sprite.rotation_degrees = held_item_angle_deg
			_held_item_sprite.position = held_item_offset
			_held_item_sprite.visible = tex != null


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled or is_stepping_off:
		return
	var action_name := "interact" if InputMap.has_action("interact") else "ui_accept"
	if event.is_action_pressed(action_name) and nearby_npc != null and is_instance_valid(nearby_npc):
		interact_requested.emit(nearby_npc)
		if nearby_npc.has_method("interact"):
			nearby_npc.interact()
		elif nearby_npc.has_method("start_dialogue"):
			nearby_npc.start_dialogue()
		elif nearby_npc.has_method("talk"):
			nearby_npc.talk()


func set_nearby_npc(npc: Node) -> void:
	nearby_npc = npc
	_update_npc_prompt_ui()


func clear_nearby_npc(npc: Node) -> void:
	if nearby_npc == npc:
		nearby_npc = null
		_update_npc_prompt_ui()


func _update_npc_prompt_ui() -> void:
	if interact_prompt == null:
		return
	var has_npc := nearby_npc != null and is_instance_valid(nearby_npc)
	interact_prompt.visible = has_npc and controls_enabled and not is_stepping_off
	if interact_prompt is Node2D:
		(interact_prompt as Node2D).position = prompt_offset_from_player
	if has_npc and interact_prompt_label != null:
		var action_label := "[E]"
		if "prompt_text" in nearby_npc and str(nearby_npc.prompt_text) != "":
			action_label = "[E] %s" % str(nearby_npc.prompt_text)
		interact_prompt_label.text = action_label


func _physics_process(delta: float) -> void:
	if _spawn_grace_timer > 0.0:
		_spawn_grace_timer = maxf(0.0, _spawn_grace_timer - delta)
	var input_dir := _get_move_input() if controls_enabled else Vector2.ZERO
	if _auto_walk_time > 0.0:
		input_dir = Vector2(_auto_walk_dir, 0.0)
		_auto_walk_time -= delta
		if _auto_walk_time <= 0.0:
			_finish_step_off()
	var speed_mult := fast_walk_multiplier if (_is_fast_walk_pressed() and not is_stepping_off) else 1.0
	var target_vel := Vector2(
		input_dir.x * walk_speed * speed_mult,
		input_dir.y * walk_speed * vertical_speed_ratio * speed_mult
	)

	if input_dir != Vector2.ZERO:
		velocity = velocity.move_toward(target_vel, acceleration * delta)
		var prev_facing := facing_right
		if input_dir.x < -0.05:
			facing_right = false
		elif input_dir.x > 0.05:
			facing_right = true
		if facing_right != prev_facing:
			facing_root.scale.x = 1.0 if facing_right else -1.0
			facing_root.reset_physics_interpolation()
			_play_cloth_rustle()
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)

	move_and_slide()
	_clamp_to_safe_bounds()

	if camera_2d != null:
		var target_ahead := camera_look_ahead_x if facing_right else -camera_look_ahead_x
		_cam_offset_x = lerpf(_cam_offset_x, target_ahead, minf(1.0, delta * camera_look_smooth))
		camera_2d.position = Vector2(_cam_offset_x, camera_base_offset_y)


func _process(delta: float) -> void:
	_update_rig_animation(delta)
	_update_npc_prompt_ui()


func _init_leg_mesh(poly: Polygon2D, hip_tex: Vector2, is_left: bool) -> void:
	if poly == null or poly.texture == null:
		return
	var tex_size := poly.texture.get_size()
	var uvs := PackedVector2Array()
	var verts := PackedVector2Array()
	var indices: Array = []

	for iy in range(MESH_ROWS + 1):
		var v := float(iy) / float(MESH_ROWS)
		var ty := v * tex_size.y
		for ix in range(MESH_COLS + 1):
			var u := float(ix) / float(MESH_COLS)
			var tx := u * tex_size.x
			uvs.append(Vector2(tx, ty))
			verts.append(Vector2(tx - hip_tex.x, ty - hip_tex.y))

	var stride_cols := MESH_COLS + 1
	for iy in range(MESH_ROWS):
		for ix in range(MESH_COLS):
			var i0 := iy * stride_cols + ix
			var i1 := i0 + 1
			var i2 := i0 + stride_cols + 1
			var i3 := i0 + stride_cols
			indices.append(PackedInt32Array([i0, i1, i2]))
			indices.append(PackedInt32Array([i0, i2, i3]))

	poly.uv = uvs
	poly.polygons = indices
	poly.polygon = verts

	if is_left:
		_leg_l_verts = verts
		_leg_l_size = tex_size
	else:
		_leg_r_verts = verts
		_leg_r_size = tex_size


func _get_move_input() -> Vector2:
	var dir := Vector2.ZERO
	if InputMap.has_action("move_left") and InputMap.has_action("move_right"):
		dir.x = Input.get_axis("move_left", "move_right")
	else:
		dir.x = Input.get_axis("ui_left", "ui_right")

	if InputMap.has_action("move_up") and InputMap.has_action("move_down"):
		dir.y = Input.get_axis("move_up", "move_down")
	else:
		dir.y = Input.get_axis("ui_up", "ui_down")

	if dir.length() > 1.0:
		dir = dir.normalized()
	return dir


func _is_fast_walk_pressed() -> bool:
	if InputMap.has_action("move_fast"):
		return Input.is_action_pressed("move_fast")
	return Input.is_key_pressed(KEY_SHIFT)


func _clamp_to_safe_bounds() -> void:
	if not enforce_walk_bounds:
		return
	var clamped_x := global_position.x
	var min_y := walk_bounds.position.y
	var max_y := walk_bounds.position.y + walk_bounds.size.y

	if walk_band_points.size() >= 2:
		var min_x := walk_band_points[0].x
		var max_x := walk_band_points[walk_band_points.size() - 1].x
		clamped_x = clampf(global_position.x, min_x, max_x)
		var band := _sample_walk_band_y(clamped_x)
		min_y = band.x
		max_y = band.y
	else:
		var min_x := walk_bounds.position.x
		var max_x := walk_bounds.position.x + walk_bounds.size.x
		clamped_x = clampf(global_position.x, min_x, max_x)

	var clamped_y := clampf(global_position.y, min_y, max_y)
	if not is_equal_approx(clamped_x, global_position.x):
		velocity.x = 0.0
	if not is_equal_approx(clamped_y, global_position.y):
		velocity.y = 0.0
	global_position = Vector2(clamped_x, clamped_y)


func _sample_walk_band_y(world_x: float) -> Vector2:
	var last_idx := walk_band_points.size() - 1
	if world_x <= walk_band_points[0].x:
		return Vector2(walk_band_points[0].y, walk_band_points[0].z)
	if world_x >= walk_band_points[last_idx].x:
		return Vector2(walk_band_points[last_idx].y, walk_band_points[last_idx].z)
	for i in range(last_idx):
		var a := walk_band_points[i]
		var b := walk_band_points[i + 1]
		if world_x <= b.x:
			var span := maxf(b.x - a.x, 0.001)
			var t := clampf((world_x - a.x) / span, 0.0, 1.0)
			return Vector2(lerpf(a.y, b.y, t), lerpf(a.z, b.z, t))
	return Vector2(walk_band_points[last_idx].y, walk_band_points[last_idx].z)


func set_camera_limits(rect: Rect2i) -> void:
	camera_limit_rect = rect
	if camera_2d == null:
		return
	camera_2d.limit_left = rect.position.x
	camera_2d.limit_top = rect.position.y
	camera_2d.limit_right = rect.position.x + rect.size.x
	camera_2d.limit_bottom = rect.position.y + rect.size.y


func snap_camera_to_target() -> void:
	if camera_2d == null:
		return
	_cam_offset_x = camera_look_ahead_x if facing_right else -camera_look_ahead_x
	camera_2d.offset = Vector2.ZERO
	camera_2d.position = Vector2(_cam_offset_x, camera_base_offset_y)
	camera_2d.reset_smoothing()


func set_walk_bounds(rect: Rect2) -> void:
	walk_band_points = PackedVector3Array()
	walk_bounds = rect
	enforce_walk_bounds = true
	_clamp_to_safe_bounds()


func can_trigger_portal() -> bool:
	return controls_enabled and _spawn_grace_timer <= 0.0


func reset_spawn_grace(duration: float = 0.45) -> void:
	_spawn_grace_timer = maxf(_spawn_grace_timer, duration)


func _update_rig_animation(delta: float) -> void:
	var raw_speed := velocity.length()
	_smooth_speed = lerpf(_smooth_speed, raw_speed, minf(1.0, delta * 14.0))
	is_moving = raw_speed > 8.0

	if is_moving:
		_walk_blend = minf(1.0, _walk_blend + delta * walk_blend_in_speed)
		var effective_speed := maxf(_smooth_speed, walk_speed * 0.65)
		var prev_phase := _stride_phase
		_stride_phase = fposmod(_stride_phase + (effective_speed / maxf(stride_cycle_pixels, 1.0)) * delta, 1.0)
		_check_footstep_dust(prev_phase, _stride_phase)
	else:
		_walk_blend = maxf(0.0, _walk_blend - delta * walk_blend_out_speed)
		_idle_time += delta * 1.8

	if _walk_blend < 0.15:
		_step_l_ready = true
		_step_r_ready = true

	var w := _walk_blend
	var idle_w := 1.0 - w
	var brisk_ratio := clampf((_smooth_speed - walk_speed) / maxf(walk_speed * (fast_walk_multiplier - 1.0), 1.0), 0.0, 1.0)
	var stride_amp := 1.0 + 0.16 * brisk_ratio

	var l_pose := _sample_leg(_stride_phase) * w * stride_amp
	var r_pose := _sample_leg(fposmod(_stride_phase + 0.5, 1.0)) * w * stride_amp

	_current_leg_l_pose = l_pose
	_current_leg_r_pose = r_pose

	_deform_leg_mesh(mesh_leg_l, _leg_l_verts, _leg_l_size, LEG_L_HIP_TEX, 380.0, 645.0, l_pose)
	_deform_leg_mesh(mesh_leg_r, _leg_r_verts, _leg_r_size, LEG_R_HIP_TEX, 380.0, 630.0, r_pose)

	var p2 := _stride_phase * TAU
	var p4 := _stride_phase * TAU * 2.0
	var smooth_bob := 6.0 + 13.0 * cos(p4) + 4.0 * sin(p4)

	body_root.position.y = BASE_BODY_Y + smooth_bob * w
	body_root.rotation_degrees = (0.8 * sin(p2)) * w

	var lean := torso_forward_lean_deg + 1.0 * brisk_ratio
	torso_pivot.rotation_degrees = (lean + 0.7 * sin(p4 - 0.2)) * w + sin(_idle_time * 0.8) * 0.25 * idle_w
	head_pivot.position.y = BASE_HEAD_Y + (1.8 * sin(p4 - 0.9)) * w + sin(_idle_time - 0.5) * 1.0 * idle_w
	head_pivot.rotation_degrees = (-1.2 + 0.5 * sin(p4 - 0.8)) * w + sin(_idle_time * 0.7) * 0.3 * idle_w
	camera_pivot.rotation_degrees = (1.8 * sin(p2 - 0.5) + 0.8 * sin(p4 - 0.7)) * w + sin(_idle_time - 0.8) * 0.4 * idle_w

	var stride_spread := absf(sin(p2)) * w
	shadow.scale = Vector2((1.0 + stride_spread * 0.10) * character_visual_scale, (1.0 - stride_spread * 0.03) * character_visual_scale)

	if _held_item_sprite != null and _held_item_sprite.visible:
		var is_flash := _flashlight_active or (held_item is Dictionary and str((held_item as Dictionary).get("id", "")) == "flashlight")
		var base_pos := Vector2(135.0, -235.0) if is_flash else held_item_offset
		var base_ang := 58.0 if is_flash else held_item_angle_deg
		var hold_bob := (2.5 * sin(p4 - 0.3)) * w + sin(_idle_time * 1.2) * 0.8 * idle_w
		_held_item_sprite.position = base_pos + Vector2(0.0, hold_bob)
		_held_item_sprite.rotation_degrees = base_ang + (2.0 * sin(p2)) * w


func _deform_leg_mesh(poly: Polygon2D, verts: PackedVector2Array, tex_size: Vector2,
		hip_tex: Vector2, knee_y: float, ankle_y: float, pose_deg: Vector3) -> void:
	if poly == null or verts.is_empty():
		return
	var r1 := deg_to_rad(pose_deg.x)
	var r2 := deg_to_rad(pose_deg.x + pose_deg.y)
	var r3 := deg_to_rad(pose_deg.x + pose_deg.y + pose_deg.z)

	var step_y := tex_size.y / float(MESH_ROWS)
	var stride_cols := MESH_COLS + 1

	var hip_row_f := hip_tex.y / step_y
	var spine_x := PackedFloat32Array()
	var spine_y := PackedFloat32Array()
	var row_ang := PackedFloat32Array()
	spine_x.resize(MESH_ROWS + 1)
	spine_y.resize(MESH_ROWS + 1)
	row_ang.resize(MESH_ROWS + 1)

	var hip_row := clampi(int(round(hip_row_f)), 0, MESH_ROWS)
	var anchor_rel := float(hip_row) * step_y - hip_tex.y
	var a_anchor := _eval_angle_at_y(anchor_rel, knee_y, ankle_y, r1, r2, r3)
	spine_x[hip_row] = -sin(a_anchor) * anchor_rel
	spine_y[hip_row] = cos(a_anchor) * anchor_rel
	row_ang[hip_row] = a_anchor

	for iy in range(hip_row + 1, MESH_ROWS + 1):
		var rel_prev := float(iy - 1) * step_y - hip_tex.y
		var rel_mid := rel_prev + step_y * 0.5
		var a_mid := _eval_angle_at_y(rel_mid, knee_y, ankle_y, r1, r2, r3)
		spine_x[iy] = spine_x[iy - 1] - sin(a_mid) * step_y
		spine_y[iy] = spine_y[iy - 1] + cos(a_mid) * step_y
		row_ang[iy] = _eval_angle_at_y(float(iy) * step_y - hip_tex.y, knee_y, ankle_y, r1, r2, r3)

	for iy in range(hip_row - 1, -1, -1):
		var rel_next := float(iy + 1) * step_y - hip_tex.y
		var rel_mid := rel_next - step_y * 0.5
		var a_mid := _eval_angle_at_y(rel_mid, knee_y, ankle_y, r1, r2, r3)
		spine_x[iy] = spine_x[iy + 1] + sin(a_mid) * step_y
		spine_y[iy] = spine_y[iy + 1] - cos(a_mid) * step_y
		row_ang[iy] = _eval_angle_at_y(float(iy) * step_y - hip_tex.y, knee_y, ankle_y, r1, r2, r3)

	for iy in range(MESH_ROWS + 1):
		var ang := row_ang[iy]
		var ca := cos(ang)
		var sa := sin(ang)
		var sx := spine_x[iy]
		var sy := spine_y[iy]
		var base := iy * stride_cols
		for ix in range(MESH_COLS + 1):
			var tx := (float(ix) / float(MESH_COLS)) * tex_size.x
			var dx := tx - hip_tex.x
			verts[base + ix] = Vector2(sx + dx * ca, sy + dx * sa)

	poly.polygon = verts


func _eval_angle_at_y(rel_y: float, knee_y: float, ankle_y: float, r1: float, r2: float, r3: float) -> float:
	if rel_y <= 0.0:
		return r1 * 0.25
	var w_hip := clampf(rel_y / 85.0, 0.0, 1.0)
	w_hip = w_hip * w_hip * (3.0 - 2.0 * w_hip)

	var w_knee := clampf((rel_y - (knee_y - 75.0)) / 150.0, 0.0, 1.0)
	w_knee = w_knee * w_knee * (3.0 - 2.0 * w_knee)

	var w_ankle := clampf((rel_y - (ankle_y - 45.0)) / 80.0, 0.0, 1.0)
	w_ankle = w_ankle * w_ankle * (3.0 - 2.0 * w_ankle)

	var a := r1 * (0.25 + 0.75 * w_hip)
	a += (r2 - r1) * w_knee
	a += (r3 - r2) * w_ankle
	return a


func _sample_leg(t: float) -> Vector3:
	var idx := 0
	while idx < 7 and t > STRIDE_KEYS[idx + 1]:
		idx += 1
	var span := STRIDE_KEYS[idx + 1] - STRIDE_KEYS[idx]
	var u := clampf((t - STRIDE_KEYS[idx]) / span, 0.0, 1.0)
	u = u * u * (3.0 - 2.0 * u)

	var thigh := lerpf(THIGH_DEG[idx], THIGH_DEG[idx + 1], u)
	var shin := lerpf(SHIN_DEG[idx], SHIN_DEG[idx + 1], u)
	var world_foot := lerpf(WORLD_FOOT_DEG[idx], WORLD_FOOT_DEG[idx + 1], u)
	var ankle := world_foot - (thigh + shin)
	return Vector3(thigh, shin, ankle)


func _check_footstep_dust(prev_phase: float, curr_phase: float) -> void:
	if footstep_dust == null or _walk_blend < 0.35:
		return
	var dir_sign := 1.0 if facing_right else -1.0
	if prev_phase > curr_phase:
		_step_l_ready = true
		_step_r_ready = true
	if _step_l_ready and curr_phase >= 0.04:
		_step_l_ready = false
		_emit_dust_at(10.0 * dir_sign, -dir_sign)
	elif _step_r_ready and curr_phase >= 0.54:
		_step_r_ready = false
		_emit_dust_at(10.0 * dir_sign, -dir_sign)


func _emit_dust_at(offset_x: float, puff_dir_x: float) -> void:
	footstep_dust.position = Vector2(offset_x * character_visual_scale, -2.0 * character_visual_scale)
	footstep_dust.direction = Vector2(puff_dir_x, -0.55)
	footstep_dust.restart()
	footstep_dust.emitting = true
	_play_footstep()


func _play_footstep() -> void:
	if footstep_audio == null or FOOTSTEP_SOUNDS.is_empty():
		return
	var idx := _audio_rng.randi_range(0, FOOTSTEP_SOUNDS.size() - 1)
	if idx == _last_step_sound_idx and FOOTSTEP_SOUNDS.size() > 1:
		idx = (idx + 1) % FOOTSTEP_SOUNDS.size()
	_last_step_sound_idx = idx

	var brisk_ratio := clampf((_smooth_speed - walk_speed) / maxf(walk_speed * (fast_walk_multiplier - 1.0), 1.0), 0.0, 1.0)
	footstep_audio.stream = FOOTSTEP_SOUNDS[idx]
	footstep_audio.pitch_scale = _audio_rng.randf_range(0.95, 1.05) + 0.05 * brisk_ratio
	footstep_audio.volume_db = _audio_rng.randf_range(-4.5, -2.8) + 1.8 * brisk_ratio
	footstep_audio.play()

	_footstep_count += 1
	if _footstep_count % 3 == 0:
		_play_cloth_rustle()


func _play_cloth_rustle() -> void:
	if cloth_audio == null or CLOTH_SOUNDS.is_empty() or cloth_audio.playing:
		return
	cloth_audio.stream = CLOTH_SOUNDS[_audio_rng.randi_range(0, CLOTH_SOUNDS.size() - 1)]
	cloth_audio.pitch_scale = _audio_rng.randf_range(0.94, 1.07)
	cloth_audio.volume_db = _audio_rng.randf_range(-22.5, -19.5)
	cloth_audio.play()


## ลงจากรถไฟ: ล็อกการควบคุมแล้วเดินไปข้างหน้าเองสั้น ๆ (ใช้ริกเดินเดิม)
## เรียกจากฉากอื่นได้ เช่น player.play_step_off_train() หรือ play_step_off_train(1.5)
func play_step_off_train(duration: float = -1.0) -> void:
	if is_stepping_off:
		return
	is_stepping_off = true
	_auto_walk_dir = 1.0 if facing_right else -1.0
	_auto_walk_time = step_off_duration if duration < 0.0 else duration


func _finish_step_off() -> void:
	is_stepping_off = false
	_auto_walk_time = 0.0
	step_off_finished.emit()
