extends AnimatedSprite2D

@onready var anim: AnimatedSprite2D = self


func _update_walk_animation(vel: Vector2) -> void:
	if absf(vel.x) > 5.0:
		anim.flip_h = vel.x < 0.0

	if vel.length() > 10.0:
		if anim.animation != &"walk" or not anim.is_playing():
			anim.play(&"walk")
	else:
		if anim.animation != &"idle" or not anim.is_playing():
			anim.play(&"idle")
