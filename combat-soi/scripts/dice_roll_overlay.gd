extends Control

class D20Canvas:
	extends Control

	var face_number := 20
	var fill_color := Color("#243442")
	var facet_highlight := Color("#344B59")
	var edge_color := Color("#D7A84B")
	var number_color := Color("#D9D8CC")
	var die_rotation := 0.0
	var die_scale := Vector2.ONE
	var die_offset := Vector2.ZERO
	var pulse_radius := 0.0
	var pulse_alpha := 0.0
	var spark_progress := 0.0
	var spark_color := Color("#83B692")
	var spark_active := false
	var font: Font


	func _init(ui_font: Font) -> void:
		font = ui_font
		custom_minimum_size = Vector2(210, 190)
		mouse_filter = Control.MOUSE_FILTER_IGNORE


	func _draw() -> void:
		var center := size * 0.5 + die_offset
		var radius := 62.0

		if pulse_alpha > 0.01:
			draw_arc(
				center,
				radius + pulse_radius,
				0.0,
				TAU,
				40,
				Color(spark_color.r, spark_color.g, spark_color.b, pulse_alpha),
				3.0,
				true
			)

		if spark_active and spark_progress < 1.0:
			var spark_alpha := 1.0 - spark_progress
			var c := Color(spark_color.r, spark_color.g, spark_color.b, spark_alpha)
			for i in range(8):
				var angle := (TAU / 8.0) * i + 0.25
				var dist := radius * 0.85 + spark_progress * 44.0
				var pos := center + Vector2(cos(angle), sin(angle)) * dist
				var s := lerpf(5.0, 1.5, spark_progress)
				var diamond := PackedVector2Array([
					pos + Vector2(0, -s),
					pos + Vector2(s, 0),
					pos + Vector2(0, s),
					pos + Vector2(-s, 0)
				])
				draw_colored_polygon(diamond, c)

		var outer_pts := PackedVector2Array()
		var inner_pts := PackedVector2Array()
		for i in range(6):
			var a := die_rotation - PI * 0.5 + (TAU / 6.0) * i
			outer_pts.append(center + Vector2(cos(a) * radius * die_scale.x, sin(a) * radius * die_scale.y))
		for i in range(3):
			var a := die_rotation - PI * 0.5 + (TAU / 3.0) * i
			inner_pts.append(
				center + Vector2(cos(a) * (radius * 0.54) * die_scale.x, sin(a) * (radius * 0.54) * die_scale.y)
			)

		# Shadow under die
		var shadow_pts := PackedVector2Array()
		for pt in outer_pts:
			shadow_pts.append(pt + Vector2(0, 8))
		draw_colored_polygon(shadow_pts, Color(0.04, 0.06, 0.08, 0.55))

		# Base icosahedron body
		draw_colored_polygon(outer_pts, fill_color)

		# Upper facets highlight for 3D depth
		for i in range(3):
			var o1 := outer_pts[i * 2]
			var o2 := outer_pts[(i * 2 + 1) % 6]
			var o_prev := outer_pts[(i * 2 + 5) % 6]
			var inner := inner_pts[i]
			var inner_next := inner_pts[(i + 1) % 3]
			if i == 0 or i == 2:
				draw_colored_polygon(PackedVector2Array([o_prev, o1, inner]), facet_highlight)
			if i == 0:
				draw_colored_polygon(PackedVector2Array([o1, o2, inner_next, inner]), facet_highlight.lightened(0.08))

		# Central triangle face
		draw_colored_polygon(inner_pts, fill_color.lightened(0.12))

		# Facet edge lines
		var dim_edge := Color(edge_color.r, edge_color.g, edge_color.b, 0.55)
		for i in range(3):
			var outer_corner := outer_pts[i * 2]
			var outer_mid := outer_pts[(i * 2 + 1) % 6]
			var inner_corner := inner_pts[i]
			var inner_next := inner_pts[(i + 1) % 3]
			draw_line(outer_corner, inner_corner, dim_edge, 1.5, true)
			draw_line(outer_mid, inner_corner, dim_edge, 1.5, true)
			draw_line(outer_mid, inner_next, dim_edge, 1.5, true)

		# Inner triangle border
		for i in range(3):
			draw_line(inner_pts[i], inner_pts[(i + 1) % 3], edge_color, 2.0, true)

		# Outer hexagon border
		for i in range(6):
			draw_line(outer_pts[i], outer_pts[(i + 1) % 6], edge_color, 3.0, true)

		# Centered face number
		var text := "%02d" % face_number
		var font_size := 28
		var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
		var ascent := font.get_ascent(font_size)
		var descent := font.get_descent(font_size)
		var text_pos := center + Vector2(-text_size.x * 0.5, (ascent - descent) * 0.5)
		draw_string(font, text_pos + Vector2(1, 2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("#101820"))
		draw_string(font, text_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, number_color)


var backdrop: ColorRect
var card: PanelContainer
var card_style: StyleBoxFlat
var target_badge: Label
var d20_canvas: D20Canvas
var result_label: Label
var terminal_font: SystemFont


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	z_index = 10

	terminal_font = SystemFont.new()
	terminal_font.font_names = PackedStringArray(["monospace"])

	backdrop = ColorRect.new()
	backdrop.color = Color(0.04, 0.06, 0.08, 0.84)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	card = PanelContainer.new()
	card.custom_minimum_size = Vector2(520, 390)
	card_style = _make_panel_style(Color("#182630"), Color("#D7A84B"), 2, 22)
	card.add_theme_stylebox_override("panel", card_style)
	center.add_child(card)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	card.add_child(content)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	content.add_child(header)

	var title := _make_label("ÚLTIMA CHANCE // D20", 16)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color", Color("#D9D8CC"))
	header.add_child(title)

	target_badge = _make_label("NECESSÁRIO: --", 13)
	target_badge.add_theme_color_override("font_color", Color("#D7A84B"))
	header.add_child(target_badge)

	var tray := PanelContainer.new()
	tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tray.add_theme_stylebox_override("panel", _make_panel_style(Color("#101820"), Color("#243442"), 2, 8))
	content.add_child(tray)

	var tray_center := CenterContainer.new()
	tray.add_child(tray_center)
	d20_canvas = D20Canvas.new(terminal_font)
	tray_center.add_child(d20_canvas)

	result_label = _make_label("", 15, true)
	result_label.custom_minimum_size.y = 54
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(result_label)


func play_roll(enemy_name: String, required_roll: int, dice_result: int) -> void:
	if not is_inside_tree():
		return

	visible = true
	backdrop.modulate.a = 0.0
	card.modulate.a = 0.0
	card.pivot_offset = card.custom_minimum_size * 0.5
	card.scale = Vector2(0.88, 0.88)
	card_style.border_color = Color("#D7A84B")
	target_badge.text = "META: >= %02d" % required_roll
	target_badge.add_theme_color_override("font_color", Color("#D7A84B"))

	d20_canvas.fill_color = Color("#243442")
	d20_canvas.facet_highlight = Color("#344B59")
	d20_canvas.edge_color = Color("#D7A84B")
	d20_canvas.number_color = Color("#D9D8CC")
	d20_canvas.die_rotation = 0.0
	d20_canvas.die_scale = Vector2.ONE
	d20_canvas.die_offset = Vector2.ZERO
	d20_canvas.pulse_alpha = 0.0
	d20_canvas.spark_active = false
	d20_canvas.queue_redraw()

	result_label.add_theme_color_override("font_color", Color("#D9D8CC"))
	result_label.text = (
		"%s está enfraquecido, mas ainda resiste.\n"
		+ "Rolando D20 para decidir a restauração..."
	) % enemy_name

	var enter_tween := create_tween().set_parallel()
	enter_tween.tween_property(backdrop, "modulate:a", 1.0, 0.22)
	enter_tween.tween_property(card, "modulate:a", 1.0, 0.22)
	enter_tween.tween_property(card, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await enter_tween.finished
	if not is_inside_tree():
		return

	# Decelerating tumble sequence (fast initial spin -> suspenseful slow ticks)
	var step_durations := [
		0.045, 0.05, 0.055, 0.06, 0.068, 0.075,
		0.085, 0.095, 0.11, 0.13, 0.155, 0.19, 0.24
	]
	var prev_face := -1
	var total_steps := step_durations.size()
	for i in range(total_steps):
		var t := float(i) / float(total_steps - 1)
		var candidate := ((dice_result + (i + 1) * 7 - 1) % 20) + 1
		if i == total_steps - 1 and candidate == dice_result:
			candidate = (dice_result % 20) + 1
		elif candidate == prev_face:
			candidate = (candidate % 20) + 1
		prev_face = candidate

		d20_canvas.face_number = candidate
		var spin_step := lerpf(0.65, 0.26, t)
		var hop := sin(float(i) * 1.4) * lerpf(16.0, 4.0, t)
		var sway := cos(float(i) * 1.1) * lerpf(18.0, 3.0, t)
		var squash := lerpf(0.12, 0.04, t)
		var step_tween := create_tween().set_parallel()
		step_tween.tween_property(d20_canvas, "die_rotation", d20_canvas.die_rotation + spin_step, step_durations[i])
		step_tween.tween_property(d20_canvas, "die_offset", Vector2(sway, -absf(hop)), step_durations[i] * 0.5)
		step_tween.tween_property(d20_canvas, "die_scale", Vector2(1.0 + squash, 1.0 - squash), step_durations[i] * 0.5)
		step_tween.chain().tween_property(d20_canvas, "die_offset", Vector2.ZERO, step_durations[i] * 0.5)
		step_tween.tween_property(d20_canvas, "die_scale", Vector2.ONE, step_durations[i] * 0.5)
		var redraw_tween := create_tween()
		redraw_tween.tween_method(func(_v: float) -> void: d20_canvas.queue_redraw(), 0.0, 1.0, step_durations[i])
		await step_tween.finished
		if not is_inside_tree():
			return

	# Final landing impact
	var succeeded := dice_result >= required_roll
	var crit := dice_result == 20
	var accent := Color("#D7A84B") if crit else Color("#83B692") if succeeded else Color("#D65B45")

	d20_canvas.face_number = dice_result
	d20_canvas.edge_color = accent
	d20_canvas.number_color = accent if crit else Color("#D9D8CC")
	d20_canvas.fill_color = Color("#1F382B") if succeeded else Color("#3A2024")
	d20_canvas.facet_highlight = Color("#2C4F3D") if succeeded else Color("#4E2A2F")
	d20_canvas.spark_color = accent
	d20_canvas.spark_active = succeeded
	d20_canvas.spark_progress = 0.0
	d20_canvas.pulse_radius = 0.0
	d20_canvas.pulse_alpha = 0.95
	d20_canvas.die_scale = Vector2(1.28, 1.28)
	d20_canvas.die_offset = Vector2.ZERO
	card_style.border_color = accent
	target_badge.add_theme_color_override("font_color", accent)

	var nearest_upright := roundf(d20_canvas.die_rotation / TAU) * TAU
	var land_tween := create_tween().set_parallel()
	land_tween.tween_property(d20_canvas, "die_rotation", nearest_upright, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	land_tween.tween_property(d20_canvas, "die_scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	land_tween.tween_property(d20_canvas, "pulse_radius", 54.0, 0.52).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	land_tween.tween_property(d20_canvas, "pulse_alpha", 0.0, 0.52)
	if succeeded:
		land_tween.tween_property(d20_canvas, "spark_progress", 1.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	land_tween.tween_method(func(_v: float) -> void: d20_canvas.queue_redraw(), 0.0, 1.0, 0.55)

	# Subtle card impact shake
	var base_card_pos := card.position
	var shake_tween := create_tween()
	for offset in [Vector2(5, -3), Vector2(-5, 3), Vector2(3, -1), Vector2(-2, 1), Vector2.ZERO]:
		shake_tween.tween_property(card, "position", base_card_pos + offset, 0.04)

	result_label.text = (
		"Resultado: %02d  |  Necessário: %02d\n%s"
		% [
			dice_result,
			required_roll,
			(
				"CRÍTICO! Restauração concluída com folga!"
				if crit
				else "Você supera a resistência do chefe!"
				if succeeded
				else "O chefe resistiu. A rolagem não foi suficiente."
			)
		]
	)
	result_label.add_theme_color_override("font_color", accent)

	await get_tree().create_timer(1.55).timeout
	if not is_inside_tree():
		return

	var exit_tween := create_tween().set_parallel()
	exit_tween.tween_property(backdrop, "modulate:a", 0.0, 0.2)
	exit_tween.tween_property(card, "modulate:a", 0.0, 0.2)
	await exit_tween.finished
	if not is_inside_tree():
		return
	visible = false


func _make_label(text: String, font_size: int, centered := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", terminal_font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("#D9D8CC"))
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _make_panel_style(
	bg_color: Color, border_color := Color("#496273"), border_width := 2, padding := 16
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(3)
	style.set_content_margin_all(padding)
	return style
