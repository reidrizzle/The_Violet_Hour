extends Label

var _clock: Node

func _ready() -> void:
	_clock = get_tree().current_scene.find_child("GameClock", true, false)

func _process(_delta: float) -> void:
	if _clock == null:
		_clock = get_tree().current_scene.find_child("GameClock", true, false)
	if _clock != null and _clock.has_method("get_time_string"):
		text = _clock.get_time_string()
