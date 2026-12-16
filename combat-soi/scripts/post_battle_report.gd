extends Control

signal return_requested
signal retry_requested

var terminal_font: SystemFont
var return_button: Button
var retry_button: Button


func present(report: Dictionary) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	terminal_font = SystemFont.new()
	terminal_font.font_names = PackedStringArray(["monospace"])

	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.06, 0.08, 0.88)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(760, 580)
	frame.add_theme_stylebox_override("panel", _make_panel_style(Color("#182630")))
	center.add_child(frame)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	frame.add_child(content)
	var heading := _make_label("RELATÓRIO DE COMBATE", 25, true)
	heading.add_theme_color_override("font_color", Color("#83B692"))
	content.add_child(heading)

	var boss_label := _make_label("ALVO: %s" % str(report.get("boss", "CHEFE")), 17, true)
	boss_label.add_theme_color_override("font_color", Color("#D7A84B"))
	content.add_child(boss_label)

	var result_text := _result_text(report)
	var result_label := _make_label(result_text, 19, true)
	result_label.add_theme_color_override(
		"font_color", Color("#83B692") if bool(report.get("victory", false)) else Color("#D65B45")
	)
	content.add_child(result_label)

	var report_format := (
		"QUESTÕES RESPONDIDAS: %d / %d\n"
		+ "ACERTOS: %d    |    ERROS: %d\n"
		+ "PRECISÃO: %.1f%%\n"
		+ "DANO CAUSADO: %d\n"
		+ "DANO RECEBIDO: %d\n"
		+ "VITÓRIA PERFEITA: %s\n"
		+ "ROLAGEM DE DADOS: %s\n"
		+ "RESULTADO / NECESSÁRIO: %s"
	)
	var dice_result_text := (
		"%d / %d" % [int(report.get("dice_result", 0)), int(report.get("dice_required", 0))]
		if bool(report.get("dice_used", false))
		else "—"
	)
	var report_details := (
		report_format
		% [
			int(report.get("questions_answered", 0)),
			int(report.get("total_questions", 0)),
			int(report.get("correct_answers", 0)),
			int(report.get("incorrect_answers", 0)),
			float(report.get("accuracy", 0.0)),
			int(report.get("damage_dealt", 0)),
			int(report.get("damage_received", 0)),
			"SIM" if bool(report.get("perfect", false)) else "NÃO",
			"SIM" if bool(report.get("dice_used", false)) else "NÃO",
			dice_result_text
		]
	)
	var report_text := _make_label(report_details, 15)
	report_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	report_text.add_theme_color_override("font_color", Color("#D9D8CC"))
	content.add_child(report_text)

	var button_row := HBoxContainer.new()
	button_row.alignment = BoxContainer.ALIGNMENT_CENTER
	button_row.add_theme_constant_override("separation", 16)
	content.add_child(button_row)

	return_button = Button.new()
	return_button.text = (
		"INICIAR RESTAURAÇÃO" if bool(report.get("ending_available", false)) else "Voltar ao Hub"
	)
	return_button.custom_minimum_size = Vector2(250, 54)
	_style_button(return_button)
	return_button.pressed.connect(func() -> void: return_requested.emit())
	button_row.add_child(return_button)

	retry_button = Button.new()
	retry_button.text = "TENTAR NOVAMENTE"
	retry_button.custom_minimum_size = Vector2(250, 54)
	retry_button.visible = bool(report.get("can_retry", false))
	_style_button(retry_button)
	retry_button.pressed.connect(func() -> void: retry_requested.emit())
	button_row.add_child(retry_button)

	return_button.grab_focus()


func _result_text(report: Dictionary) -> String:
	if not bool(report.get("victory", false)):
		return "DERROTA // O CHEFE MANTEVE O CONTROLE"
	if bool(report.get("perfect", false)):
		return "VITÓRIA PERFEITA // SUBSISTEMA RESTAURADO"
	if bool(report.get("dice_used", false)):
		return "VITÓRIA COM D20 // SEM CONQUISTA PERFEITA"
	return "VITÓRIA // SUBSISTEMA RESTAURADO"


func _make_label(text: String, font_size: int, centered := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", terminal_font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("#D9D8CC"))
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _style_button(button: Button) -> void:
	button.add_theme_font_override("font", terminal_font)
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_stylebox_override("normal", _make_panel_style(Color("#344B59")))
	button.add_theme_stylebox_override("hover", _make_panel_style(Color("#496273")))


func _make_panel_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color("#496273")
	style.set_border_width_all(2)
	style.set_corner_radius_all(3)
	style.set_content_margin_all(18)
	return style
