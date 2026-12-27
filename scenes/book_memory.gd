extends CanvasLayer

@export var grid_columns: int = 6
@export var slot_size: Vector2 = Vector2(56, 56)
@export var h_sep: int = 8
@export var v_sep: int = 8
@export var toggle_action: StringName = &"toggle_book_memory"
@export var fallback_key: Key = KEY_K

@onready var dimmer: ColorRect = get_node_or_null("ColorRect")
@onready var inventory_root: Node = get_node_or_null("InventoryRoot")
@onready var root_panel: CanvasItem = get_node_or_null("Inventory") as CanvasItem
@onready var item_grid: GridContainer = get_node_or_null("InventoryRoot/ActiveItemGrid") as GridContainer
@onready var open_button: BaseButton = get_node_or_null("BagButton") as BaseButton
@onready var detail_panel: CanvasItem = get_node_or_null("InventoryRoot/DetailPanel") as CanvasItem
@onready var preview_icon: TextureRect = get_node_or_null("InventoryRoot/DetailPanel/ItemIcon") as TextureRect
@onready var item_name_label: Label = get_node_or_null("InventoryRoot/DetailPanel/ItemNameLabel") as Label
@onready var item_desc_label: RichTextLabel = get_node_or_null("InventoryRoot/DetailPanel/ItemDescLabel") as RichTextLabel

var _is_open_state: bool = false


func _ready() -> void:
	_resolve_nodes_fallback()
	_configure_grid()
	_apply_open_state(false)

	if open_button != null and not open_button.pressed.is_connected(toggle):
		open_button.pressed.connect(toggle)

	if preview_icon != null:
		preview_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

	_clear_details()

	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null and game_state.has_signal("book_memory_changed"):
		if not game_state.book_memory_changed.is_connected(_refresh_grid):
			game_state.book_memory_changed.connect(_refresh_grid)

	_refresh_grid()


func _configure_grid() -> void:
	if item_grid == null:
		return
	if grid_columns > 0:
		item_grid.columns = grid_columns
	item_grid.add_theme_constant_override("h_separation", h_sep)
	item_grid.add_theme_constant_override("v_separation", v_sep)


func _resolve_nodes_fallback() -> void:
	if item_grid == null and inventory_root != null:
		item_grid = _find_by_name(inventory_root, "ActiveItemGrid") as GridContainer
	if item_grid == null:
		item_grid = _find_by_name(self, "ActiveItemGrid") as GridContainer
	if item_grid == null and root_panel != null:
		item_grid = root_panel.get_node_or_null("ItemGrid") as GridContainer
	if detail_panel == null:
		detail_panel = _find_by_name(self, "DetailPanel") as CanvasItem
	if preview_icon == null:
		preview_icon = _find_by_name(self, "ItemIcon") as TextureRect
	if item_name_label == null:
		item_name_label = _find_by_name(self, "ItemNameLabel") as Label
	if item_desc_label == null:
		item_desc_label = _find_by_name(self, "ItemDescLabel") as RichTextLabel


func _find_by_name(root: Node, target_name: String) -> Node:
	if root == null:
		return null
	if root.name == target_name:
		return root
	for child in root.get_children():
		var found := _find_by_name(child, target_name)
		if found != null:
			return found
	return null


func _unhandled_input(event: InputEvent) -> void:
	var pressed := false
	if InputMap.has_action(toggle_action):
		pressed = event.is_action_pressed(toggle_action)
	elif event is InputEventKey and event.pressed and not event.echo:
		pressed = (event as InputEventKey).keycode == fallback_key

	if pressed or (event.is_action_pressed("ui_cancel") and _is_open_state):
		toggle()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	_apply_open_state(not _is_open_state)
	if _is_open_state:
		_refresh_grid()


func open() -> void:
	_apply_open_state(true)
	_refresh_grid()


func close() -> void:
	_apply_open_state(false)


func is_open() -> bool:
	return _is_open_state


func _apply_open_state(open_state: bool) -> void:
	_is_open_state = open_state
	if dimmer != null:
		dimmer.visible = open_state
	if root_panel != null:
		root_panel.visible = open_state
	if detail_panel != null:
		detail_panel.visible = open_state
	if item_grid != null:
		item_grid.visible = open_state
	if not open_state:
		_clear_details()


func _refresh_grid() -> void:
	if item_grid == null:
		return
	_configure_grid()

	for child in item_grid.get_children():
		child.queue_free()

	_clear_details()

	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state == null or not game_state.has_method("get_all_book_memories"):
		return

	var all_items: Array = game_state.get_all_book_memories()
	if all_items.is_empty():
		return

	for item_data in all_items:
		var slot_btn := _create_item_slot(item_data)
		item_grid.add_child(slot_btn)


func _create_item_slot(item_data: Dictionary) -> Button:
	var slot_btn := Button.new()
	slot_btn.custom_minimum_size = slot_size
	slot_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	slot_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slot_btn.clip_contents = true
	slot_btn.flat = true

	var tex: Texture2D = item_data.get("icon", null) as Texture2D
	if tex != null:
		var icon_rect := TextureRect.new()
		icon_rect.texture = tex
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
		slot_btn.add_child(icon_rect)
	else:
		slot_btn.text = str(item_data.get("name", "?")).left(4)

	slot_btn.pressed.connect(_select_item.bind(item_data))
	return slot_btn


func _select_item(item_data: Dictionary) -> void:
	if not _is_open_state:
		return
	if detail_panel != null:
		detail_panel.visible = true
	if preview_icon != null:
		preview_icon.visible = true
		preview_icon.texture = item_data.get("icon", null) as Texture2D
	if item_name_label != null:
		item_name_label.visible = true
		item_name_label.text = str(item_data.get("name", ""))
	if item_desc_label != null:
		item_desc_label.visible = true
		item_desc_label.text = str(item_data.get("desc", ""))


func _clear_details() -> void:
	if preview_icon != null:
		preview_icon.texture = null
		preview_icon.visible = false
	if item_name_label != null:
		item_name_label.text = ""
		item_name_label.visible = false
	if item_desc_label != null:
		item_desc_label.text = ""
		item_desc_label.visible = false
