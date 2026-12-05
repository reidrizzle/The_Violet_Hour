extends Node2D
## First playable scene: Station platform with walkable player character.

@onready var player: PlayerController = $Stage/Player
@onready var controls_panel: PanelContainer = $HUD/ControlsMargin/ControlsPanel

var _has_walked: bool = false
var _hint_alpha: float = 1.0


func _process(delta: float) -> void:
	if player != null and player.is_moving:
		_has_walked = true

	if _has_walked and controls_panel != null and _hint_alpha > 0.45:
		_hint_alpha = maxf(0.45, _hint_alpha - delta * 0.4)
		controls_panel.modulate.a = _hint_alpha
