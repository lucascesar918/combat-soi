extends Control

const HUB_SCENE_PATH := "res://scenes/hub.tscn"

var terminal_log: Label
var ending_content: VBoxContainer
var ending_title: Label
var narrative_text: Label
var statistics_text: Label
var recognition_text: Label
var continue_button: Button
var ending_ready := false
var transition_started := false
var terminal_font: SystemFont


func _ready() -> void:
	var progression := get_node("/root/GameProgress")
	if not progression.call("can_trigger_ending"):
		push_error("A sequência final não pode começar antes de todos os chefes obrigatórios.")
		call_deferred("_return_to_hub")
		return

	terminal_font = SystemFont.new()
	terminal_font.font_names = PackedStringArray(["monospace"])
	_build_interface()
	_run_recovery_sequence()


func _build_interface() -> void:
	var background := ColorRect.new()
	background.color = Color("#101820")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 64)
	margin.add_theme_constant_override("margin_top", 42)
	margin.add_theme_constant_override("margin_right", 64)
	margin.add_theme_constant_override("margin_bottom", 42)
	add_child(margin)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(center)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(850, 560)
	frame.add_theme_stylebox_override("panel", _make_panel_style(Color("#182630")))
	center.add_child(frame)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 18)
	frame.add_child(content)
	var eyebrow := _make_label("FCTarc13  //  TERMINAL DE RECUPERAÇÃO", 14)
	eyebrow.add_theme_color_override("font_color", Color("#83B692"))
	content.add_child(eyebrow)

	terminal_log = _make_label("", 15)
	terminal_log.custom_minimum_size.y = 230
	terminal_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	terminal_log.add_theme_color_override("font_color", Color("#83B692"))
	content.add_child(terminal_log)

	ending_content = VBoxContainer.new()
	ending_content.add_theme_constant_override("separation", 12)
	ending_content.visible = false
	content.add_child(ending_content)

	ending_title = _make_label("SISTEMA RESTAURADO", 30, true)
	ending_title.add_theme_color_override("font_color", Color("#83B692"))
	ending_content.add_child(ending_title)

	narrative_text = _make_label("", 15, true)
	narrative_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ending_content.add_child(narrative_text)

	statistics_text = _make_label("", 15, true)
	statistics_text.add_theme_color_override("font_color", Color("#D9D8CC"))
	ending_content.add_child(statistics_text)

	recognition_text = _make_label("", 14, true)
	recognition_text.add_theme_color_override("font_color", Color("#D7A84B"))
	ending_content.add_child(recognition_text)

	continue_button = Button.new()
	continue_button.text = "Voltar ao Hub"
	continue_button.custom_minimum_size = Vector2(0, 52)
	continue_button.add_theme_font_override("font", terminal_font)
	continue_button.add_theme_font_size_override("font_size", 15)
	continue_button.add_theme_stylebox_override("normal", _make_panel_style(Color("#344B59")))
	continue_button.add_theme_stylebox_override("hover", _make_panel_style(Color("#496273")))
	continue_button.visible = false
	continue_button.pressed.connect(_return_to_hub)
	ending_content.add_child(continue_button)

	var scanlines := ColorRect.new()
	scanlines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scanlines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scanlines.z_index = 1
	var scanline_shader := Shader.new()
	scanline_shader.code = """
shader_type canvas_item;

void fragment() {
	float line = step(0.92, fract(UV.y * 180.0));
	COLOR = vec4(0.68, 0.82, 0.70, line * 0.035);
}
"""
	var scanline_material := ShaderMaterial.new()
	scanline_material.shader = scanline_shader
	scanlines.material = scanline_material
	add_child(scanlines)

	var transition := ColorRect.new()
	transition.color = Color("#101820")
	transition.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	transition.mouse_filter = Control.MOUSE_FILTER_IGNORE
	transition.z_index = 2
	add_child(transition)
	var fade := create_tween()
	fade.tween_property(transition, "modulate:a", 0.0, 0.45)
	fade.tween_callback(transition.queue_free)


func _run_recovery_sequence() -> void:
	var recovery_messages := [
		"> VALIDANDO A INTEGRIDADE DOS SUBSISTEMAS...",
		"> HARDWARE E PROCESSOS: RESPOSTA ESTÁVEL.",
		"> MEMÓRIA PRINCIPAL: MAPEAMENTO RESTAURADO.",
		"> SISTEMA DE ARQUIVOS: ÍNDICES RECONSTRUÍDOS.",
		"> REMOVENDO A INTERFERÊNCIA DE NULL...",
		"> ENERGIA, CONTROLE E ACESSO: NORMALIZADOS.",
		"> FCTarc13: TODOS OS SISTEMAS FUNCIONANDO."
	]
	for message in recovery_messages:
		terminal_log.text += message + "\n"
		await get_tree().create_timer(0.62).timeout
		if not is_inside_tree():
			return
	_finish_ending()


func _finish_ending() -> void:
	var progression := get_node("/root/GameProgress")
	var statistics: Dictionary = progression.call("get_ending_statistics")
	var accuracy := float(statistics.get("accuracy", 0.0))
	terminal_log.visible = false
	ending_content.visible = true
	narrative_text.text = (
		"A instalação foi libertada da corrupção de NULL. "
		+ "Os painéis voltam a responder, os serviços retomam suas funções e "
		+ "a FCTarc13 pode operar com segurança. Você ajudou a restaurar cada subsistema."
	)
	statistics_text.text = (
		(
			"CHEFES DERROTADOS: %d / %d\n"
			+ "QUESTÕES RESPONDIDAS: %d\n"
			+ "RESPOSTAS CORRETAS: %d\n"
			+ "PRECISÃO GERAL: %.1f%%\n"
			+ "VITÓRIAS PERFEITAS: %d"
		)
		% [
			int(statistics.get("bosses_defeated", 0)),
			int(statistics.get("bosses_required", 0)),
			int(statistics.get("questions_answered", 0)),
			int(statistics.get("correct_answers", 0)),
			accuracy,
			int(statistics.get("perfect_victories", 0))
		]
	)
	var performance_message := ""
	if bool(statistics.get("all_perfect_achievements", false)):
		performance_message = "DISTINÇÃO MÁXIMA // Todas as conquistas perfeitas foram desbloqueadas. "
		performance_message += "A instalação reconhece sua precisão exemplar."
	elif accuracy >= 90.0:
		performance_message = "DESEMPENHO EXCEPCIONAL // "
		performance_message += "A equipe reconhece sua precisão e persistência."
	elif accuracy >= 60.0:
		performance_message = "RECUPERAÇÃO CONCLUÍDA // "
		performance_message += "Seu conhecimento manteve a instalação em funcionamento."
	else:
		performance_message = "SISTEMA ESTÁVEL // Cada tentativa contribuiu "
		performance_message += "para a recuperação da instalação."
	recognition_text.text = performance_message
	continue_button.visible = true
	ending_ready = true
	continue_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not ending_ready or transition_started:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			_return_to_hub()
			get_viewport().set_input_as_handled()


func _return_to_hub() -> void:
	if transition_started:
		return
	transition_started = true
	if not ResourceLoader.exists(HUB_SCENE_PATH):
		push_error("A cena do hub não existe: %s." % HUB_SCENE_PATH)
		transition_started = false
		return
	var error := get_tree().change_scene_to_file(HUB_SCENE_PATH)
	if error != OK:
		push_error("Falha ao carregar o hub (código %d)." % error)
		transition_started = false


func _make_label(text: String, font_size: int, centered := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", terminal_font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("#D9D8CC"))
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _make_panel_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color("#496273")
	style.set_border_width_all(2)
	style.set_corner_radius_all(3)
	style.set_content_margin_all(18)
	return style
