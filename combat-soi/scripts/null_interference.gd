extends Label

var dismiss_tween: Tween


func display_message(message: String) -> void:
	if not is_inside_tree():
		return
	if dismiss_tween != null and dismiss_tween.is_running():
		dismiss_tween.kill()
	text = "NULL // " + message
	visible = true
	modulate.a = 0.0
	dismiss_tween = create_tween()
	dismiss_tween.tween_property(self, "modulate:a", 1.0, 0.18)
	dismiss_tween.tween_interval(2.4)
	dismiss_tween.tween_property(self, "modulate:a", 0.0, 0.3)
	dismiss_tween.tween_callback(hide)
