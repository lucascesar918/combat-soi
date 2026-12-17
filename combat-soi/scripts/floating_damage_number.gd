extends RefCounted


static func spawn(parent: Control, target: Control, amount: int, tint: Color, prefix := "") -> void:
	if (
		amount <= 0
		or not is_instance_valid(parent)
		or not is_instance_valid(target)
		or not parent.is_inside_tree()
		or not target.is_inside_tree()
	):
		return
	var label := Label.new()
	label.text = "%s%d" % [prefix, amount]
	label.custom_minimum_size = Vector2(88, 42)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 25)
	label.add_theme_color_override("font_color", tint)
	label.add_theme_color_override("font_shadow_color", Color("#101820"))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 20
	parent.add_child(label)
	var center := target.get_global_rect().get_center()
	var parent_transform := parent.get_global_transform_with_canvas().affine_inverse()
	label.position = parent_transform * center - label.custom_minimum_size * 0.5

	var float_tween := label.create_tween().set_parallel()
	(
		float_tween
		. tween_property(label, "position:y", label.position.y - 54.0, 0.9)
		. set_trans(Tween.TRANS_CUBIC)
		. set_ease(Tween.EASE_OUT)
	)
	float_tween.tween_property(label, "modulate:a", 0.0, 0.65).set_delay(0.25)
	float_tween.chain().tween_callback(label.queue_free)
